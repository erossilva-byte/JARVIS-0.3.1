import 'package:shared_preferences/shared_preferences.dart';

import '../core/memoria.dart';
import '../core/memoria_busca.dart';
import '../core/memoria_conversa.dart';
import '../core/memoria_fatos.dart';
import '../core/memoria_fts.dart';
import '../core/memoria_sessao.dart';

/// Cofre local de notas: persistência em `shared_preferences`, índice FTS no
/// estilo FTS5 e busca híbrida opcional (bloco 7F da Fase 7).
///
/// - O formato novo (`jarvis.memoria.v2`) é um objeto versionado com a lista
///   de notas. Na primeira leitura de um aparelho com o formato antigo
///   (`jarvis.memoria.v1`, lista JSON), as notas são migradas sem perder campo
///   nenhum; o texto antigo fica intacto como volta atrás.
/// - A busca padrão é lexical (índice invertido + BM25 em Dart puro — o APK
///   não tem driver SQLite; o esquema SQLite+FTS5 está em
///   `core/memoria_fts.dart` para quando houver banco nativo).
/// - A busca híbrida (FTS + similaridade) é **opcional**: fica desligada por
///   padrão e é ligada em `jarvis.memoria.hibrida`.
/// - Fatos automáticos e resumo de sessão entram por `aprenderDaConversa` e
///   `guardarResumoDeSessao`; conflito de fato nunca descarta a versão antiga.
class MemoriaStore {
  MemoriaStore(this._prefs);

  /// Chave do formato antigo; mantida para leitura e migração.
  static const chave = chaveMemoriaLegada;

  /// Chave do formato novo (v2).
  static const chaveNova = chaveMemoriaV2;

  final SharedPreferences _prefs;

  static Future<MemoriaStore> abrir() async =>
      MemoriaStore(await SharedPreferences.getInstance());

  MemoriaLida _ler() => lerMemoriaArmazenada(
        v2: _prefs.getString(chaveMemoriaV2),
        v1: _prefs.getString(chaveMemoriaLegada),
      );

  List<NotaMemoria> listar() {
    final notas = List<NotaMemoria>.of(_ler().notas);
    notas.sort((a, b) => b.atualizadaEm.compareTo(a.atualizadaEm));
    return notas;
  }

  Future<void> salvar(NotaMemoria nota) async {
    final notas = List<NotaMemoria>.of(_ler().notas);
    final indice = notas.indexWhere((n) => n.id == nota.id);
    if (indice >= 0) {
      notas[indice] = nota;
    } else {
      notas.insert(0, nota);
    }
    await _gravar(notas);
  }

  Future<void> apagar(String id) async {
    final notas = List<NotaMemoria>.of(_ler().notas)
      ..removeWhere((n) => n.id == id);
    await _gravar(notas);
  }

  /// Marca uso pelas notas efetivamente enviadas à IA. Não mexe em `atualizadaEm`: usar não é
  /// editar, e inflar recência falsearia a ordenação.
  Future<void> registrarUso(Iterable<String> ids) async {
    final alvo = ids.toSet();
    if (alvo.isEmpty) return;
    final notas = _ler()
        .notas
        .map((nota) =>
            alvo.contains(nota.id) ? nota.copiarCom(usos: nota.usos + 1) : nota)
        .toList();
    await _gravar(notas);
  }

  Future<ImportacaoMemoria> importar(
      List<({String nome, String conteudo})> arquivos) async {
    final notas = List<NotaMemoria>.of(_ler().notas);
    final resultado = importarMarkdowns(arquivos, notas);
    if (resultado.adicionadas.isNotEmpty) {
      await _gravar([...resultado.adicionadas, ...notas]);
    }
    return resultado;
  }

  /// Busca lexical (FTS) no formato de sempre, com o motivo de cada acerto.
  List<ResultadoMemoria> buscar(String consulta, {int limite = 20}) =>
      buscarNotasFts(listar(), consulta, limite: limite)
          .map((r) => ResultadoMemoria(
                nota: r.nota,
                pontuacao: r.pontuacao,
                cosseno: 0,
                motivo: r.motivo,
              ))
          .toList();

  /// Busca lexical pura: termos, prefixo (`motor*`) e frase (`"motor trifásico"`).
  List<ResultadoFts> buscarFts(String consulta, {int limite = 20}) =>
      buscarNotasFts(listar(), consulta, limite: limite);

  /// A busca híbrida está ligada? Padrão: desligada.
  bool get buscaHibridaAtiva => _prefs.getBool(chaveBuscaHibrida) ?? false;

  /// Liga ou desliga a busca híbrida (opcional, preferência do aparelho).
  Future<void> definirBuscaHibrida(bool ativa) async {
    await _prefs.setBool(chaveBuscaHibrida, ativa);
  }

  /// Busca com o modo pedido (ou o da preferência). Desligada, é só FTS.
  List<ResultadoHibrido> buscarHibrida(String consulta,
          {int limite = 20, bool? hibrida}) =>
      buscarNotasHibridas(listar(), consulta,
          hibrida: hibrida ?? buscaHibridaAtiva, limite: limite);

  /// Contexto para o provedor: FTS quando a busca híbrida está desligada,
  /// híbrido quando ligada. Sem resultado relevante, vazio.
  ContextoMemoria contexto(String consulta, {int orcamento = 1800}) {
    final notas = listar();
    if (buscaHibridaAtiva) {
      return contextoHibrido(notas, consulta,
          hibrida: true, orcamento: orcamento);
    }
    return contextoRelevante(notas, consulta, orcamento: orcamento);
  }

  /// Extrai fatos da mensagem da pessoa (nunca da resposta da IA), resolve
  /// conflito preservando a versão antiga e grava o que mudou.
  Future<ResultadoDosFatos> aprenderDaConversa({
    required String pergunta,
    String resposta = '',
    DateTime? em,
  }) async {
    final fatos = extrairFatosDaMensagem(pergunta);
    if (fatos.isEmpty) return const ResultadoDosFatos();
    final notas = List<NotaMemoria>.of(_ler().notas);
    final resultado =
        aplicarFatosExtraidos(notas, fatos, agora: em ?? DateTime.now());
    if (resultado.salvas.isNotEmpty) {
      final porId = {for (final nota in notas) nota.id: nota};
      for (final nota in resultado.salvas) {
        porId[nota.id] = nota;
      }
      await _gravar(porId.values.toList());
    }
    return resultado;
  }

  /// Cria um resumo de sessão quando já há trocas suficientes desde o último,
  /// e poda os resumos antigos. Sem trocas novas bastantes, devolve `null`.
  Future<NotaMemoria?> guardarResumoDeSessao(
    List<TrocaDeConversa> trocas, {
    DateTime? agora,
  }) async {
    final notas = List<NotaMemoria>.of(_ler().notas);
    if (!precisaDeResumoSessao(trocas, notas)) return null;
    final quando = agora ?? DateTime.now();
    final novas = trocasDepoisDoResumo(trocas, notas);
    final resumo = resumoDeSessao(novas.isEmpty ? trocas : novas,
        agora: quando);
    if (resumo == null) return null;
    if (notas.any((n) => n.id == resumo.id)) return null;
    final todas = podarResumosDeSessao([...notas, resumo]);
    await _gravar(todas);
    return resumo;
  }

  Future<void> _gravar(List<NotaMemoria> notas) =>
      _prefs.setString(chaveMemoriaV2, memoriaParaJsonV2(notas));
}
