/// Motor de voz preferido e aviso honesto do motor (roteiro, Fase 3).
///
/// O roteiro pede: “Troca de motor no aparelho: escolher explicitamente a voz
/// pt-BR e nunca cair no motor do Google sem avisar (o ULTRON proíbe Google
/// por padrão; o JARVIS pode oferecer ‘motor preferido’ nas Ajustes).”
///
/// Quem lê os motores instalados e reinicia o sintetizador é o Android
/// (`JarvisMotorDeVoz`, `JarvisVoz`). Aqui fica a escolha — preferido manda se
/// existe; senão fica o motor em uso; no ULTRON, o Google é evitado quando há
/// outro — e os avisos que a tela precisa mostrar, sem esconder o que está
/// falando.
///
/// Dart puro: sem Flutter, sem Android e sem relógio.
library;

/// Pacote conhecido do motor de síntese do Google.
const motorDoGoogle = 'com.google.android.tts';

/// `true` quando o pacote ou o rótulo são do motor do Google.
bool motorEhGoogle(String pacote, String rotulo) {
  final p = pacote.trim().toLowerCase();
  final r = rotulo.trim().toLowerCase();
  if (p == motorDoGoogle) return true;
  if (p.contains('google') && (p.contains('tts') || p.contains('speech'))) {
    return true;
  }
  return r.contains('google') &&
      (r.contains('speech') || r.contains('tts') || r.contains('voz'));
}

/// Um motor de síntese instalado, como o Android informou.
class MotorDeVoz {
  const MotorDeVoz({
    required this.pacote,
    required this.rotulo,
    this.portugues,
  });

  final String pacote;
  final String rotulo;

  /// `true`/`false` quando o Android consultou o motor; `null` quando não sabe.
  ///
  /// O Android só consulta o motor em uso: os outros ficam sem essa informação.
  final bool? portugues;

  bool get google => motorEhGoogle(pacote, rotulo);

  /// Nome para mostrar; quando o Android não deu rótulo, usa o pacote.
  String get nome => rotulo.trim().isEmpty ? pacote.trim() : rotulo.trim();

  /// Lê um mapa do Android; pacote vazio ou ausente devolve `null`.
  static MotorDeVoz? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final pacote = (bruto['pacote'] ?? '').toString().trim();
    if (pacote.isEmpty) return null;
    final rotulo = (bruto['rotulo'] ?? '').toString().trim();
    final portugues = bruto['portugues'];
    return MotorDeVoz(
      pacote: pacote,
      rotulo: rotulo,
      portugues: portugues is bool ? portugues : null,
    );
  }

  /// Lista de mapas do Android, sem pacote repetido e sem pacote vazio.
  static List<MotorDeVoz> listaDeMapas(Object? bruto) {
    if (bruto is! List) return const [];
    final saida = <MotorDeVoz>[];
    final vistos = <String>{};
    for (final item in bruto) {
      final motor = deMapa(item);
      if (motor == null || !vistos.add(motor.pacote)) continue;
      saida.add(motor);
    }
    return saida;
  }
}

/// A escolha do motor: qual foi escolhido e por quê.
class EscolhaDeMotor {
  const EscolhaDeMotor({
    this.motor,
    this.doPreferido = false,
    this.preferidoAusente = false,
    this.evitouGoogle = false,
  });

  /// Motor escolhido; `null` quando o Android não informou nenhum instalado.
  final MotorDeVoz? motor;

  /// O motor escolhido é o que a pessoa marcou nas Ajustes.
  final bool doPreferido;

  /// A preferência está gravada, mas o motor não está instalado no aparelho.
  final bool preferidoAusente;

  /// O modo pedia para evitar o Google e havia outro motor instalado.
  final bool evitouGoogle;

  bool get temMotor => motor != null;

  bool get google => motor?.google ?? false;

  bool get temPortugues => motor?.portugues == true;

  /// O Android consultou o motor e ele não falou português do Brasil.
  bool get semPortugues => motor?.portugues == false;
}

MotorDeVoz? _porPacote(List<MotorDeVoz> lista, String pacote) {
  final alvo = pacote.trim();
  if (alvo.isEmpty) return null;
  for (final motor in lista) {
    if (motor.pacote == alvo) return motor;
  }
  return null;
}

MotorDeVoz? _primeiroForaDoGoogle(List<MotorDeVoz> lista) {
  for (final motor in lista) {
    if (!motor.google) return motor;
  }
  return null;
}

/// Escolhe o motor de síntese a usar.
///
/// Ordem: preferido (se instalado) → motor em uso (se instalado) → primeiro
/// que não é do Google → primeiro instalado. Com [evitarGoogle] (modo ULTRON),
/// se o escolhido for do Google e houver outro instalado, usa o outro e marca
/// [EscolhaDeMotor.evitouGoogle]; se só houver Google, ele fica e o aviso diz
/// isso.
EscolhaDeMotor escolherMotor({
  required List<MotorDeVoz> instalados,
  String preferido = '',
  String atual = '',
  bool evitarGoogle = false,
}) {
  final validos = <MotorDeVoz>[];
  final vistos = <String>{};
  for (final motor in instalados) {
    if (motor.pacote.trim().isEmpty) continue;
    if (!vistos.add(motor.pacote)) continue;
    validos.add(motor);
  }
  final pedido = _porPacote(validos, preferido);
  final ausente = preferido.trim().isNotEmpty && pedido == null;
  if (validos.isEmpty) {
    return EscolhaDeMotor(preferidoAusente: ausente);
  }
  var escolhido = pedido ??
      _porPacote(validos, atual) ??
      _primeiroForaDoGoogle(validos) ??
      validos.first;
  var evitou = false;
  if (evitarGoogle && escolhido.google) {
    final outro = _primeiroForaDoGoogle(validos);
    if (outro != null) {
      escolhido = outro;
      evitou = true;
    }
  }
  return EscolhaDeMotor(
    motor: escolhido,
    doPreferido: pedido != null && escolhido.pacote == pedido.pacote,
    preferidoAusente: ausente,
    evitouGoogle: evitou,
  );
}

/// Aviso honesto sobre o motor escolhido; vazio quando não há o que avisar.
///
/// [ultron] liga o aviso do modo ULTRON, que evita o motor do Google por
/// padrão. Quem escolheu o Google de propósito nas Ajustes não recebe aviso.
String avisoDoMotor(EscolhaDeMotor escolha, {bool ultron = false}) {
  final motor = escolha.motor;
  if (motor == null) {
    return escolha.preferidoAusente
        ? 'O motor preferido não está instalado e o Android não informou '
            'nenhum motor de voz.'
        : 'O Android não informou nenhum motor de voz instalado.';
  }
  final partes = <String>[];
  if (escolha.preferidoAusente) {
    partes.add('O motor preferido não está instalado neste aparelho; '
        'usei ${motor.nome}.');
  }
  // No ULTRON o Google é avisado mesmo quando foi o preferido: o modo o
  // evita por padrão, e se só ele existe a tela precisa dizer isso.
  if (escolha.google && (ultron || !escolha.doPreferido)) {
    partes.add(ultron
        ? 'Não há outro motor de voz instalado: o ULTRON vai falar pelo '
            'motor do Google, que ele evita por padrão.'
        : 'O JARVIS está falando pelo motor do Google; escolha outro motor ' 'nas Ajustes se preferir.');
  }
  if (escolha.semPortugues) {
    partes.add('O motor ${motor.nome} não tem voz em português do Brasil; '
        'a síntese usa o idioma padrão do aparelho.');
  }
  return partes.join(' ');
}

/// Frase curta para a tela: qual motor está escolhido.
String resumoDoMotor(EscolhaDeMotor escolha) {
  final motor = escolha.motor;
  if (motor == null) return 'Nenhum motor de voz instalado foi informado.';
  if (escolha.temPortugues) {
    return 'Motor de voz: ${motor.nome} (com voz em português do Brasil).';
  }
  return 'Motor de voz: ${motor.nome} (motor do aparelho).';
}
