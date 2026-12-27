import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/habilidades.dart';
import '../core/instalacao_habilidade_remota.dart';
import '../core/skills_catalogo.dart';
import '../core/sync_pacote.dart' show sha256Hex;

/// Baixa, verifica e registra habilidades remotas em Markdown.
class InstalacaoHabilidadeService {
  InstalacaoHabilidadeService({http.Client? cliente, SharedPreferences? prefs})
      : _cliente = cliente ?? http.Client(),
        _prefs = prefs;

  static const chaveRegistro = 'jarvis.habilidades_remotas.registro';

  final http.Client _cliente;
  final SharedPreferences? _prefs;

  Future<SharedPreferences> _instancia() async =>
      _prefs ?? await SharedPreferences.getInstance();

  Future<List<HabilidadeRemota>> carregarRegistro() async {
    try {
      final prefs = await _instancia();
      final bruto = prefs.getString(chaveRegistro);
      if (bruto == null || bruto.trim().isEmpty) return const [];
      final lista = jsonDecode(bruto);
      if (lista is! List) return const [];
      final saida = <HabilidadeRemota>[];
      for (final item in lista) {
        final h = HabilidadeRemota.deMapa(item);
        if (h != null) saida.add(h);
      }
      return saida;
    } catch (_) {
      return const [];
    }
  }

  Future<bool> salvarRegistro(List<HabilidadeRemota> lista) async {
    try {
      final prefs = await _instancia();
      final dados = lista.map((h) => h.paraMapa()).toList();
      return await prefs.setString(chaveRegistro, jsonEncode(dados));
    } catch (_) {
      return false;
    }
  }

  Future<String> _baixarConteudo(String url) async {
    final resposta = await _cliente.get(Uri.parse(url));
    if (resposta.statusCode != 200) {
      throw InstalacaoHabilidadeErro(
          'Não foi possível baixar (HTTP ${resposta.statusCode}).');
    }
    return resposta.body;
  }

  Habilidade _conteudoValido(String conteudo) {
    if (!verificarConteudoHabilidade(conteudo)) {
      throw const InstalacaoHabilidadeErro(mensagemHabilidadeRemotaInvalida);
    }
    final h = habilidadeDeConteudoRemoto(conteudo);
    if (h == null) {
      throw const InstalacaoHabilidadeErro(mensagemHabilidadeRemotaInvalida);
    }
    return h;
  }

  /// Baixa o Markdown da URL e verifica se é uma habilidade válida.
  /// Devolve a Habilidade convertida ou lança.
  Future<Habilidade> baixarEVerificar(String url) async {
    final conteudo = await _baixarConteudo(url);
    return _conteudoValido(conteudo);
  }

  /// Instala: baixa, verifica e registra.
  ///
  /// O SHA-256 do conteúdo baixado fica gravado no registro. `verificado` só é
  /// verdadeiro quando `hashEsperado` é informado e confere; sem hash de
  /// origem, a habilidade entra como **não verificada** (não dá para provar a
  /// integridade só com o conteúdo que chegou).
  Future<HabilidadeRemota> instalar(String url, {String? hashEsperado}) async {
    final conteudo = await _baixarConteudo(url);
    final habilidade = _conteudoValido(conteudo);
    final hash = sha256Hex(conteudo);
    var verificado = false;
    if (hashEsperado != null) {
      final esperado = hashEsperado.trim().toLowerCase();
      if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(esperado)) {
        throw const InstalacaoHabilidadeErro(
            'O SHA-256 esperado é inválido: use 64 caracteres hexadecimais.');
      }
      if (esperado != hash) {
        throw const InstalacaoHabilidadeErro(
            'O SHA-256 do conteúdo baixado não confere com o esperado; nada foi instalado.');
      }
      verificado = true;
    }
    final registro = await carregarRegistro();
    final remota = HabilidadeRemota(
      id: idDeUrl(url),
      url: url,
      nome: habilidade.nome,
      descricao: habilidade.descricao,
      instaladoEm: DateTime.now(),
      verificado: verificado,
      hash: hash,
    );
    final novo = registrarHabilidadeRemota(registro, remota);
    await salvarRegistro(novo);
    return remota;
  }

  /// Instala uma entrada do catálogo: baixa da URL da entrada e só registra
  /// quando o tamanho e o SHA-256 batem com os do catálogo.
  Future<HabilidadeRemota> instalarDoCatalogo(EntradaSkill entrada) async {
    final conteudo = await _baixarConteudo(entrada.url);
    final revisao = revisarHabilidadeSkill(entrada.paraMapa(), conteudo);
    if (!revisao.ok || !revisao.verificado) {
      throw InstalacaoHabilidadeErro(
          'Habilidade não instalada: ${revisao.erro.isEmpty ? 'conteúdo inválido' : revisao.erro}');
    }
    final habilidade = _conteudoValido(conteudo);
    final registro = await carregarRegistro();
    final remota = HabilidadeRemota(
      id: idDeUrl(entrada.url),
      url: entrada.url,
      nome: habilidade.nome,
      descricao: habilidade.descricao,
      instaladoEm: DateTime.now(),
      verificado: true,
      hash: revisao.hash,
    );
    final novo = registrarHabilidadeRemota(registro, remota);
    await salvarRegistro(novo);
    return remota;
  }
}

class InstalacaoHabilidadeErro implements Exception {
  const InstalacaoHabilidadeErro(this.mensagem);
  final String mensagem;
  @override
  String toString() => mensagem;
}
