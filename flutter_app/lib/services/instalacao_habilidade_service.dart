import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/habilidades.dart';
import '../core/instalacao_habilidade_remota.dart';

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

  /// Baixa o Markdown da URL e verifica se é uma habilidade válida.
  /// Devolve a Habilidade convertida ou lança.
  Future<Habilidade> baixarEVerificar(String url) async {
    final resposta = await _cliente.get(Uri.parse(url));
    if (resposta.statusCode != 200) {
      throw InstalacaoHabilidadeErro(
          'Não foi possível baixar (HTTP ${resposta.statusCode}).');
    }
    final conteudo = resposta.body;
    if (!verificarConteudoHabilidade(conteudo)) {
      throw InstalacaoHabilidadeErro(mensagemHabilidadeRemotaInvalida);
    }
    final h = habilidadeDeConteudoRemoto(conteudo);
    if (h == null) {
      throw InstalacaoHabilidadeErro(mensagemHabilidadeRemotaInvalida);
    }
    return h;
  }

  /// Instala: baixa, verifica e registra.
  Future<HabilidadeRemota> instalar(String url) async {
    final habilidade = await baixarEVerificar(url);
    final registro = await carregarRegistro();
    final remota = HabilidadeRemota(
      id: idDeUrl(url),
      url: url,
      nome: habilidade.nome,
      descricao: habilidade.descricao,
      instaladoEm: DateTime.now(),
      verificado: true,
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