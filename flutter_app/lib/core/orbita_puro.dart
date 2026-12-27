// ignore_for_file: non_constant_identifier_names

const Map<String, Map<String, dynamic>> PALETAS_ORBITA = {
  'idle': {'prim': 0x06b6d4, 'sec': 0x0284c7, 'nucleo': 0x22d3ee, 'giro': 0.30, 'ruido': 0.10, 'anel': 0.34, 'pulso': 1.0},
  'listening': {'prim': 0x2563eb, 'sec': 0x06b6d4, 'nucleo': 0x60a5fa, 'giro': 0.80, 'ruido': 0.42, 'anel': 0.62, 'pulso': 1.5},
  'thinking': {'prim': 0xd97706, 'sec': 0x7c3aed, 'nucleo': 0xfbbf24, 'giro': 2.00, 'ruido': 0.74, 'anel': 1.10, 'pulso': 1.9},
  'speaking': {'prim': 0x059669, 'sec': 0x06b6d4, 'nucleo': 0x34d399, 'giro': 1.05, 'ruido': 0.52, 'anel': 0.80, 'pulso': 1.6},
  'processing': {'prim': 0xb45309, 'sec': 0x6d28d9, 'nucleo': 0xfcd34d, 'giro': 2.20, 'ruido': 0.78, 'anel': 1.15, 'pulso': 2.0},
  'error': {'prim': 0xb91c1c, 'sec': 0x7f1d1d, 'nucleo': 0xfca5a5, 'giro': 0.45, 'ruido': 0.55, 'anel': 0.55, 'pulso': 1.2},
};

// aliases pt-BR (mesmo objeto)
Map<String, Map<String, dynamic>> get paletasOrbitaComAliases {
  final m = <String, Map<String, dynamic>>{};
  PALETAS_ORBITA.forEach((k, v) => m[k] = v);
  m['erro'] = PALETAS_ORBITA['error']!;
  m['ouvindo'] = PALETAS_ORBITA['listening']!;
  m['falando'] = PALETAS_ORBITA['speaking']!;
  m['pensando'] = PALETAS_ORBITA['thinking']!;
  return m;
}

Map<String, dynamic>? paletaOrbita(String? nome) {
  final m = paletasOrbitaComAliases;
  return m[nome];
}

bool detectarMovimentoReduzido({bool Function()? matchMedia}) {
  if (matchMedia == null) return false;
  try {
    return matchMedia();
  } catch (_) {
    return false;
  }
}
