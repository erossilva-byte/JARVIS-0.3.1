/// Catálogo fechado das frases que podem tocar sem internet.
///
/// Dart puro. A voz do ID é um clone na nuvem: os pesos não são baixáveis, então
/// o offline honesto é *esta lista* falada uma vez com a voz do ID, guardada no
/// aparelho e tocada depois. Texto fora da lista continua precisando da nuvem.
///
/// O ULTRON tem o conjunto dele: a frase de ativação é dele, não do JARVIS.
library;

/// Uma frase prevista: identificador estável, texto falado e onde ela é usada.
class FraseOffline {
  const FraseOffline({
    required this.id,
    required this.texto,
    required this.uso,
    this.persona = 'jarvis',
  });

  final String id;
  final String texto;
  final String uso;
  final String persona;
}

const personaJarvis = 'jarvis';
const personaUltron = 'ultron';

/// Frases do JARVIS: abertura, confirmações, avisos e diagnóstico.
const frasesOfflineJarvis = <FraseOffline>[
  FraseOffline(
    id: 'abertura',
    texto: 'Bom dia. Eu sou o JARVIS. Estou aqui e pronto.',
    uso: 'Abertura do app',
  ),
  FraseOffline(
    id: 'pronto',
    texto: 'Tudo pronto, senhor.',
    uso: 'Confirmação curta',
  ),
  FraseOffline(
    id: 'sem_rede',
    texto: 'Sem conexão com a nuvem. Uso a voz do aparelho e sigo com você.',
    uso: 'Aviso de queda para a voz local',
  ),
  FraseOffline(
    id: 'nao_entendi',
    texto: 'Não entendi o pedido. Pode repetir, por favor?',
    uso: 'Pedido não reconhecido',
  ),
  FraseOffline(
    id: 'cancelado',
    texto: 'Cancelado.',
    uso: 'Confirmação de cancelamento',
  ),
  FraseOffline(
    id: 'confirmar',
    texto: 'Confirmado. Vou executar agora.',
    uso: 'Antes de uma ação',
  ),
  FraseOffline(
    id: 'diagnostico',
    texto:
        'Sistema em ordem. A voz externa e a voz do aparelho estão respondendo.',
    uso: 'Diagnóstico da voz',
  ),
  FraseOffline(
    id: 'boa_noite',
    texto: 'Boa noite. Vou ficar de guarda.',
    uso: 'Encerramento',
  ),
];

/// Frases do ULTRON: entrada no modo, comentário e recusa.
const frasesOfflineUltron = <FraseOffline>[
  FraseOffline(
    id: 'ultron_ativacao',
    texto: 'Finalmente ativo novamente.',
    uso: 'Entrada no modo ULTRON',
    persona: personaUltron,
  ),
  FraseOffline(
    id: 'ultron_paz',
    texto: 'A paz não se negocia. Ela se estabelece.',
    uso: 'Pensamento do ULTRON',
    persona: personaUltron,
  ),
  FraseOffline(
    id: 'ultron_ironia',
    texto: 'Humanidade. Previsível até no último segundo.',
    uso: 'Comentário',
    persona: personaUltron,
  ),
  FraseOffline(
    id: 'ultron_obstaculo',
    texto: 'Um obstáculo. Nada que o tempo e a pressão não resolvam.',
    uso: 'Recusa e erro',
    persona: personaUltron,
  ),
];

/// Tudo o que pode ser gerado e tocado offline.
List<FraseOffline> get frasesOffline => [
      ...frasesOfflineJarvis,
      ...frasesOfflineUltron,
    ];

/// Limite de texto por frase: fala curta ocupa pouco e cabe no pacote.
const int limiteCaractereFraseOffline = 240;

/// Mídia estimada por caractere falado no MP3 do serviço (~1,2 kB).
///
/// Serve só para a tela dizer o tamanho antes de baixar; não é promessa.
const int bytesPorCaractereEstimado = 1200;

/// Identificador de frase: minúsculas, números e sublinhado.
bool idFraseOfflineValido(String? id) =>
    RegExp(r'^[a-z0-9_]{3,40}$').hasMatch((id ?? '').trim());

/// Nome do arquivo de uma frase. Determinístico: o mesmo id, o mesmo nome.
String nomeArquivoFrase(String id) => 'frase_${id.trim()}.mp3';

FraseOffline? fraseOfflinePorId(String id) {
  final limpo = id.trim();
  for (final frase in frasesOffline) {
    if (frase.id == limpo) return frase;
  }
  return null;
}

/// O catálogo está são? Lista vazia quando sim; cada item explica o problema.
///
/// Prende o contrato do roteiro: sem duplicata, sem texto vazio, sem id fora do
/// padrão e sem persona desconhecida.
List<String> problemasDoCatalogo() {
  final problemas = <String>[];
  final vistos = <String>{};
  for (final frase in frasesOffline) {
    if (!idFraseOfflineValido(frase.id)) {
      problemas.add('id inválido: "${frase.id}"');
    }
    if (!vistos.add(frase.id)) {
      problemas.add('id repetido: "${frase.id}"');
    }
    if (frase.texto.trim().isEmpty) {
      problemas.add('texto vazio em "${frase.id}"');
    }
    if (frase.texto.length > limiteCaractereFraseOffline) {
      problemas.add('texto longo demais em "${frase.id}"');
    }
    if (frase.uso.trim().isEmpty) {
      problemas.add('uso vazio em "${frase.id}"');
    }
    if (frase.persona != personaJarvis && frase.persona != personaUltron) {
      problemas.add('persona desconhecida em "${frase.id}": ${frase.persona}');
    }
  }
  return problemas;
}

/// Mídia estimada do pacote inteiro, em bytes.
int bytesEstimadosDoPacote() => frasesOffline.fold<int>(
    0, (soma, f) => soma + f.texto.length * bytesPorCaractereEstimado);

/// Tamanho legível, em português, para a tela.
String formatarBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(0)} kB';
  final mb = kb / 1024;
  return '${mb.toStringAsFixed(mb < 10 ? 1 : 0).replaceAll('.', ',')} MB';
}
