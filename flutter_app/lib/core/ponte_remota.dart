/// Ponte remota assinada — Fase 7 do roteiro.
///
/// A última linha da tabela pede a **ponte LAN/Tailscale com HMAC**. O JARVIS
/// já tem pareamento celular↔PC na rede local, com HTTPS, prova HMAC no
/// pareamento e token por pedido. O que faltava:
///
/// 1. **aceitar o endereço de túnel** — o Tailscale usa a faixa 100.64.0.0/10
///    (CGNAT) e nomes `*.ts.net`; os dois eram recusados como “fora da LAN”;
/// 2. **assinar cada comando** — o token ia no cabeçalho, mas o corpo podia ser
///    trocado por quem estivesse no caminho. Agora o comando leva
///    `assinatura = HMAC-SHA256(chave da ponte, mensagem canônica)`, com a
///    chave derivada do token e a mensagem definida aqui.
///
/// Protocolo `jarvis/3` acrescenta o recurso `ponte`. O comando vindo do túnel
/// só é aceito com assinatura; vindo da LAN, o protocolo 2 continua valendo
/// como antes, para o PC antigo não parar de funcionar.
///
/// O que este arquivo **não** faz: não abre túnel, não instala Tailscale e não
/// configura o PC. Ele decide o que aceitar e como assinar; a rede é do
/// aparelho, e o PC ainda precisa falar o protocolo 3 para a ponte valer.
///
/// Dart puro, testável sem emulador.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'comando_remoto.dart';
import 'pareamento.dart';

/// Protocolo com assinatura por comando.
const protocoloDaPonte = 'jarvis/3';

/// Recurso anunciado quando o celular aceita a ponte assinada.
const recursoPonte = 'ponte';

/// Por onde o pedido chegou.
enum CaminhoDaPonte {
  /// Wi-Fi/LAN de confiança: o comportamento antigo continua.
  redeLocal,

  /// Túnel (Tailscale): só entra com a opção ligada e com comando assinado.
  tunel,
}

/// Classifica o host; `null` quando não é endereço aceito em nenhum caminho.
///
/// Aceita o que `enderecoDaRedeLocal` já aceitava, mais a faixa CGNAT do
/// Tailscale (100.64.0.0/10) e os nomes MagicDNS `*.ts.net`.
CaminhoDaPonte? classificacaoDoHost(String host) {
  final h = host.trim().toLowerCase().replaceAll('[', '').replaceAll(']', '');
  if (h.isEmpty) return null;
  if (enderecoDaRedeLocal(h)) return CaminhoDaPonte.redeLocal;

  final ipv4 =
      RegExp(r'^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$').firstMatch(h);
  if (ipv4 != null) {
    final partes = [
      for (var i = 1; i <= 4; i++) int.tryParse(ipv4.group(i)!) ?? 999,
    ];
    if (partes.any((p) => p > 255)) return null;
    if (partes[0] == 100 && partes[1] >= 64 && partes[1] <= 127) {
      return CaminhoDaPonte.tunel;
    }
    return null;
  }

  if (h.endsWith('.ts.net')) {
    final nome = h.substring(0, h.length - '.ts.net'.length);
    if (RegExp(r'^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9-]+)*$')
        .hasMatch(nome)) {
      return CaminhoDaPonte.tunel;
    }
  }
  return null;
}

/// É endereço da faixa de túnel?
bool enderecoDeTunel(String host) =>
    classificacaoDoHost(host) == CaminhoDaPonte.tunel;

/// O host pode falar com o celular neste caminho?
bool enderecoAceitoNaPonte(String host, {required bool permitirTunel}) {
  final caminho = classificacaoDoHost(host);
  if (caminho == null) return false;
  return caminho == CaminhoDaPonte.redeLocal ||
      (caminho == CaminhoDaPonte.tunel && permitirTunel);
}

/// Chave da ponte derivada do token do pareamento.
///
/// O token nunca vira chave direto: passa por HMAC com um rótulo fixo. Assim a
/// chave de assinatura não é o mesmo segredo que autentica o pedido.
String chaveDaPonte(String token) {
  final chave = Hmac(sha256, utf8.encode(token.trim()));
  return chave.convert(utf8.encode('jarvis/ponte/3')).toString();
}

/// Mensagem canônica assinada. Campos separados por `\n`, na ordem fixa.
///
/// O PC precisa montar exatamente esta string. `id` em minúsculas, `acao` sem
/// espaço nas pontas, `tela` vazia quando a ação não leva argumento.
String mensagemAssinada({
  required String id,
  required String emitidoEm,
  required String acao,
  String tela = '',
}) =>
    '$protocoloDaPonte\n${id.trim().toLowerCase()}\n${emitidoEm.trim()}\n'
    '${acao.trim()}\n${tela.trim()}';

/// Assinatura hexadecimal do comando.
String assinarComando({
  required String chave,
  required String id,
  required String emitidoEm,
  required String acao,
  String tela = '',
}) {
  final mensagem = mensagemAssinada(
      id: id, emitidoEm: emitidoEm, acao: acao, tela: tela);
  return Hmac(sha256, utf8.encode(chave)).convert(utf8.encode(mensagem)).toString();
}

/// Confere a assinatura de um comando cru, sem olhar prazo ou ação.
///
/// Devolve `false` para campo faltando, assinatura com tamanho errado ou valor
/// diferente. A comparação é em tempo constante.
bool assinaturaConfere(Object? dados, {required String chave}) {
  if (dados is! Map) return false;
  final assinatura = (dados['assinatura'] ?? '').toString().trim().toLowerCase();
  if (assinatura.length != 64) return false;
  final argumentos = dados['argumentos'] is Map
      ? Map<String, Object?>.from(dados['argumentos'] as Map)
      : const <String, Object?>{};
  final esperada = assinarComando(
    chave: chave,
    id: (dados['id'] ?? '').toString(),
    emitidoEm: (dados['emitidoEm'] ?? '').toString(),
    acao: (dados['acao'] ?? '').toString(),
    tela: (argumentos['tela'] ?? '').toString(),
  );
  return iguaisEmTempoConstante(esperada, assinatura);
}

/// Bloco de negociação da ponte, para `/jarvis/info` e para o pareamento.
Map<String, Object?> negociacaoDaPonte({required bool comando}) => {
      'protocolo': protocoloDaPonte,
      'recursos': [
        recursoStatus,
        if (comando) recursoComando,
        recursoPonte,
      ],
    };

/// Valida o comando exigindo assinatura quando o caminho é o túnel.
///
/// Na LAN, sem exigência, o comportamento é exatamente o de antes. No túnel,
/// assinatura ausente ou errada recusa com 401 antes de olhar o resto.
ValidacaoDeComando validarComandoNaPonte(
  Object? dados, {
  required DateTime agora,
  required Set<String> idsUsados,
  required String? chaveDaPonte,
  required bool exigirAssinatura,
}) {
  if (exigirAssinatura) {
    if (chaveDaPonte == null || chaveDaPonte.trim().isEmpty) {
      return ValidacaoDeComando.recusado(
        'Este celular não tem token para conferir a assinatura.',
        codigoHttp: 401,
      );
    }
    if (!assinaturaConfere(dados, chave: chaveDaPonte)) {
      return ValidacaoDeComando.recusado(
        'Assinatura ausente ou inválida: comando recusado.',
        codigoHttp: 401,
      );
    }
  }
  return validarComando(
    dados,
    agora: agora,
    idsUsados: idsUsados,
    protocoloEsperado: exigirAssinatura ? protocoloDaPonte : protocoloAtual,
  );
}
