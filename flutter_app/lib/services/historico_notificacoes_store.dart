import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../core/aparelho.dart';
import '../core/historico_notificacoes.dart';

/// Guarda o histórico de notificações em disco, na pasta privada do app.
///
/// Um arquivo JSON (`historico-notificacoes.json`) com as regras e os itens.
/// A gravação é atômica: escreve `.tmp` e renomeia. Arquivo ausente ou
/// ilegível devolve histórico vazio e regras padrão — o app continua, sem
/// inventar item.
///
/// Não é SQLite: o roteiro cita SQLite, mas o app não tem banco nativo e
/// adicionar um plugin assim não se verifica sem aparelho. O JSON cabe no teto
/// de 500 itens (`HistoricoNotificacoes.maximoItens`).
class HistoricoNotificacoesStore {
  HistoricoNotificacoesStore(this.arquivo, {DateTime Function()? agora})
      : _agora = agora ?? DateTime.now;

  static const String nomeArquivo = 'historico-notificacoes.json';

  final File arquivo;
  final DateTime Function() _agora;

  static Future<HistoricoNotificacoesStore> abrir() async {
    final pasta = await getApplicationSupportDirectory();
    return HistoricoNotificacoesStore(File('${pasta.path}/$nomeArquivo'));
  }

  Future<RegrasDoHistorico> carregarRegras() async {
    final dados = _lerDocumento()['regras'];
    if (dados is! Map) return RegrasDoHistorico.padrao;
    return RegrasDoHistorico.deJson(Map<String, Object?>.from(dados));
  }

  /// O histórico já reciclado pelas regras gravadas.
  Future<List<ItemHistorico>> carregar() async {
    final documento = _lerDocumento();
    final regras = await carregarRegras();
    final bruto = documento['itens'];
    final itens = <ItemHistorico>[
      if (bruto is List)
        for (final entrada in bruto)
          if (ItemHistorico.deJson(entrada) case final item?) item,
    ];
    return HistoricoNotificacoes.reciclar(itens, regras, agora: _agora());
  }

  /// Grava as regras e poda o que elas deixaram de aceitar.
  Future<bool> salvarRegras(RegrasDoHistorico regras) async {
    final atuais = await carregar();
    return _gravar(
      regras,
      HistoricoNotificacoes.reciclar(atuais, regras, agora: _agora()),
    );
  }

  /// Junta as notificações recém-lidas ao histórico e devolve a lista gravada.
  Future<List<ItemHistorico>> registrar(
      List<NotificacaoAparelho> novas) async {
    final regras = await carregarRegras();
    final atuais = await carregar();
    final juntos = HistoricoNotificacoes.registrar(
      atuais,
      novas,
      regras,
      agora: _agora(),
    );
    _gravar(regras, juntos);
    return juntos;
  }

  /// Apaga os itens e mantém as regras da pessoa.
  Future<bool> limpar() async {
    final regras = await carregarRegras();
    return _gravar(regras, const []);
  }

  /// A gravação é síncrona de propósito: o arquivo tem no máximo 500 itens e
  /// gravar direto evita uma escrita pendente quando o app fecha em seguida.
  bool _gravar(RegrasDoHistorico regras, List<ItemHistorico> itens) {
    try {
      arquivo.parent.createSync(recursive: true);
      final temporario = File('${arquivo.path}.tmp');
      temporario.writeAsStringSync(jsonEncode({
        'regras': regras.paraJson(),
        'itens': [for (final item in itens) item.paraJson()],
      }));
      temporario.renameSync(arquivo.path);
      return true;
    } catch (_) {
      return false;
    }
  }

  Map<Object?, Object?> _lerDocumento() {
    try {
      if (!arquivo.existsSync()) return const {};
      final dados = jsonDecode(arquivo.readAsStringSync());
      return dados is Map ? dados : const {};
    } catch (_) {
      return const {};
    }
  }
}
