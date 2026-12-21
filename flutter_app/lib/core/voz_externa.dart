/// Voz externa por ID — contrato puro, sem Flutter e sem rede.
///
/// A voz de resposta do app é a do aparelho, ajustada por tom e ritmo. Um *ID
/// de voz* só tem efeito quando existe um serviço de voz remota: aqui o serviço
/// é o **Fish Audio**, e o ID é o `reference_id` da voz escolhida. Este arquivo
/// guarda o ID padrão, valida o formato, monta o endereço e o corpo do pedido —
/// quem fala com a rede é `voz_externa_service.dart`, e quem toca o áudio é o
/// canal de voz do Android.
///
/// Sem chave configurada nada é gerado: a tela diz que falta a chave e a voz do
/// aparelho continua valendo. O ID sozinho não fala.
library;

import 'dart:convert';

/// ID de voz do Fish Audio pedido pelo usuário e adotado como padrão.
const idVozPadrao = '82d13948027e4be69892dd3d0104e681';

/// ID de voz do ULTRON no mesmo serviço (Fish Audio), chave secundária.
///
/// O ULTRON usa a mesma chave do cofre do JARVIS, mas um ID de voz próprio,
/// dado pelo dono do app. É o padrão quando o aparelho ainda não escolheu um.
const idVozPadraoUltron = '1877b947e3354efca2a87808fc6e0fd9';

/// Mesmo ID, com o nome que o roteiro usa para a persona.
const idVozUltronPadrao = idVozPadraoUltron;

/// Serviço que usa ID de voz neste formato.
const nomeServicoVoz = 'Fish Audio';

/// Nomes das duas chaves que o build pode injetar por `--dart-define` (ou, no
/// desktop/CI, pela variável de ambiente com o mesmo nome).
///
/// São duas para a cota do serviço não acabar de uma vez: quando uma falha
/// (chave recusada, limite, conexão), a outra assume na mesma frase. O valor
/// nunca é escrito no código nem em arquivo do repositório — ele só existe no
/// binário compilado, vindo do secret/variável de quem compila.
const nomeChaveVoz1 = 'FISHAUDIO_API_KEY_1';
const nomeChaveVoz2 = 'FISHAUDIO_API_KEY_2';

/// Terceira chave, reservada para ampliar a cota — e a chave extra que o
/// build pode usar para a voz do ULTRON sem gastar a cota do JARVIS.
const nomeChaveVoz3 = 'FISHAUDIO_API_KEY_3';

/// Endereço de síntese do Fish Audio.
const enderecoVozExterna = 'https://api.fish.audio/v1/tts';

/// Formato de saída: MP3 — o que o Android toca sem conversão.
const formatoVozPadrao = 'mp3';

/// Modelo de síntese pedido ao serviço, no cabeçalho `model`.
///
/// O Fish Audio usa `s2.1-pro` quando o cabeçalho falta, mas depender do
/// padrão do provedor troca o timbre da voz sem aviso na próxima mudança dele.
/// O app manda o modelo explícito para a voz soar sempre igual.
const modeloVozPadrao = 's2.1-pro';

/// Prazo padrão da voz externa antes de o aparelho falar a frase.
///
/// Seis segundos cabem numa geração normal na nuvem; três segundos derrubavam
/// a voz em rede móvel e deixavam a resposta inteira na voz do aparelho.
const prazoVozExternaPadrao = Duration(seconds: 6);

/// O ULTRON tem ID próprio; quando ele falta, o app NÃO usa o ID do JARVIS.
///
/// Trocar a persona trocando de voz só por baixo seria pior do que não ter voz:
/// o usuário ouviria o JARVIS falando com o nome do ULTRON. Sem ID próprio do
/// ULTRON, a voz dele é o timbre local grave.
const avisoSemIdUltron =
    'O ULTRON ainda não tem ID de voz próprio. Ele fala com o timbre local dele '
    'até você cadastrar um ID em Voz externa.';

/// Aceita IDs alfanuméricos de 16 a 40 caracteres, com hífen e sublinhado.
///
/// O ID do Fish Audio tem 32 caracteres hexadecimais. O app não adivinha o
/// serviço pelo formato — só recusa o que não pode ser ID.
bool idVozValido(String? id) {
  final limpo = (id ?? '').trim();
  return RegExp(r'^[A-Za-z0-9_-]{16,40}$').hasMatch(limpo);
}

/// ID normalizado: sem espaço nas pontas; vazio ou inválido cai no padrão.
String normalizarIdVoz(String? id) {
  final limpo = (id ?? '').trim();
  return idVozValido(limpo) ? limpo : idVozPadrao;
}

/// Endereço do pedido de síntese. O ID vai no corpo, não na URL.
String urlVozExterna() => enderecoVozExterna;

/// Corpo do pedido: texto, voz e formato. Nada além do texto sai do aparelho.
Map<String, Object> corpoVozExterna(
  String texto, {
  String id = idVozPadrao,
}) =>
    {
      'text': texto.trim(),
      'reference_id': normalizarIdVoz(id),
      'format': formatoVozPadrao,
    };

/// Cabeçalhos do pedido de síntese. A chave vai só no `Authorization`.
Map<String, String> cabecalhosVozExterna(String chave) => {
      'Content-Type': 'application/json',
      'Accept': 'audio/mpeg',
      'model': modeloVozPadrao,
      'Authorization': 'Bearer ${chave.trim()}',
    };

/// Motivo legível de uma recusa do serviço, com o que ele respondeu.
///
/// O status sozinho não ajuda: 422 pode ser ID, modelo ou plano, e a mensagem
/// do serviço é o que diz qual dos três. O texto do corpo é cortado para caber
/// na tela.
String mensagemDoErroVozExterna(int status, String corpo) {
  final base = status == 401 || status == 403
      ? 'A chave do $nomeServicoVoz foi recusada pelo serviço de voz. '
          'Confira a credencial em vez de trocar o ID.'
      : status == 402 || status == 429
          ? 'A cota do serviço de voz acabou ou está limitada agora.'
          : status == 422
              ? 'O $nomeServicoVoz recusou o pedido (422).'
              : 'O serviço respondeu $status e não devolveu áudio.';
  final detalhe = detalheDoServico(corpo);
  return detalhe.isEmpty ? base : '$base Resposta do serviço: $detalhe';
}

/// Trecho legível do corpo de erro do serviço (JSON `message`/`reason`/`detail`
/// ou o texto cru), sem chave e sem URL.
String detalheDoServico(String corpo) {
  final limpo = corpo.trim();
  if (limpo.isEmpty) return '';
  try {
    final dados = jsonDecode(limpo);
    if (dados is Map) {
      for (final campo in const ['message', 'reason', 'detail', 'error']) {
        final valor = dados[campo];
        if (valor is String && valor.trim().isNotEmpty) {
          return _cortar(valor.trim());
        }
      }
    }
  } catch (_) {
    // Corpo que não é JSON: o texto cru já serve.
  }
  return _cortar(limpo);
}

String _cortar(String texto) {
  final limpo = texto.replaceAll(RegExp(r'\s+'), ' ');
  return limpo.length <= 180 ? limpo : '${limpo.substring(0, 177)}…';
}

/// Resumo curto para a tela.
String resumoVozExterna(String id,
    {required bool ativa, required bool temChave}) {
  final alvo = normalizarIdVoz(id);
  final estado = !temChave
      ? 'sem chave: a voz do aparelho continua valendo'
      : !ativa
          ? 'pronta, mas desligada'
          : 'ligada para as respostas';
  return 'Voz externa $nomeServicoVoz, ID $alvo — $estado.';
}

/// O que a voz externa custa e o que ela muda. Fica escrito na tela.
const limitesVozExterna = <String>[
  'O texto da resposta sai do aparelho e vai para o $nomeServicoVoz: é o '
      'contrário da voz local, que nunca sai daqui.',
  'Precisa de internet e da chave do serviço; o ID sozinho não fala nada.',
  'Cada resposta consome cota do serviço — a fatura é sua, não do app.',
  'A voz externa é tentada primeiro. Se a rede falhar, uma voz neural baixada '
      'assume no aparelho; sem ela, o app volta para a voz do celular.',
  'O ID não é segredo, mas a chave é: ela fica no cofre do aparelho e nunca '
      'volta para a tela.',
];
