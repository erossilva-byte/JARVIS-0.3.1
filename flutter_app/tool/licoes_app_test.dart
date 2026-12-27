import 'dart:convert';

import 'package:jarvis_nova/core/licoes_app.dart';

void main() {
  final agora = DateTime(2026, 12, 27, 12);
  final passos = <Object?>[
    {'tipo': 'clicar', 'alvo': 'Chat', 'confirmacao': 'Mensagens'},
    {'tipo': 'clicar', 'alvo': 'Mãe', 'confirmacao': 'Conversa'},
    {'tipo': 'tocar', 'alvo': 'Campo de mensagem', 'confirmacao': 'Digite uma mensagem'},
  ];

  // 1. Pacote e apps sensíveis.
  assert(pacoteAppValido('com.whatsapp') && pacoteAppValido('br.com.app_2'));
  assert(!pacoteAppValido('whatsapp') && !pacoteAppValido('') && !pacoteAppValido('com..app'));
  assert(appSensivelApp('com.nu.production'));
  assert(appSensivelApp('com.itau.android'));
  assert(appSensivelApp('com.x8bit.bitwarden'));
  assert(appSensivelApp('com.google.android.apps.authenticator2'));
  assert(appSensivelApp('com.exemplo.banco'));
  assert(appSensivelApp('org.pix.app'));
  assert(!appSensivelApp('com.whatsapp') && !appSensivelApp('com.spotify.music'));

  // 2. Registro exige prova.
  var r = registrarLicaoApp(
    const [],
    pacote: 'com.whatsapp',
    objetivo: 'Enviar mensagem para mãe',
    passos: passos,
    provado: false,
    agora: agora,
  );
  assert(!r.ok && r.codigo == 'nao-provado' && r.licoes.isEmpty && r.licao == null);
  r = registrarLicaoApp(
    const [],
    pacote: 'com.whatsapp',
    objetivo: 'Enviar mensagem para mãe',
    passos: passos,
    provado: true,
    agora: agora,
  );
  assert(r.ok && r.licoes.length == 1 && r.licao!.vezes == 1);
  assert(r.licao!.pacote == 'com.whatsapp');
  assert(r.licao!.passos.length == 3);
  assert(r.licao!.passos[0].tipo == 'clicar' &&
      r.licao!.passos[0].confirmacao == 'Mensagens');
  assert(r.licao!.criadaEm == agora && r.licao!.ultimaEm == agora);
  assert(RegExp(r'^licao-[0-9a-f]{8}$').hasMatch(r.licao!.id));

  // 3. Validações e segredos.
  Map<String, Object?> base([Map<String, Object?> extra = const {}]) =>
      <String, Object?>{
        'pacote': 'com.whatsapp',
        'objetivo': 'Enviar mensagem para mãe',
        'passos': passos,
        'provado': true,
        'agora': agora,
        ...extra,
      };
  ResultadoLicaoApp chamar(Map<String, Object?> d, [int maximo = maxLicoesApp]) =>
      registrarLicaoApp(
        const [],
        pacote: d['pacote'],
        objetivo: d['objetivo'],
        passos: d['passos'],
        provado: d['provado'] == true,
        agora: d['agora'] is DateTime ? d['agora'] as DateTime : null,
        maximo: maximo,
      );
  assert(chamar(base({'pacote': 'com.nu.production'})).codigo == 'app-sensivel');
  assert(chamar(base({'pacote': 'nubank'})).codigo == 'pacote');
  assert(chamar(base({'pacote': 'com.exemplo.senha'})).codigo == 'app-sensivel');
  assert(!chamar(base({'objetivo': ''})).ok);
  assert(!chamar(base({'objetivo': 'Ir'})).ok);
  assert(chamar(base({'objetivo': 'x' * 201})).codigo == 'limite');
  assert(chamar(base({'objetivo': 'Digitar senha do banco'})).codigo == 'sensivel');
  assert(chamar(base({'passos': <Object?>[]})).codigo == 'passos');
  assert(chamar(base({
    'passos': List<Object?>.generate(13, (_) => {'alvo': 'x'})
  })).codigo == 'limite');
  assert(chamar(base({
    'passos': [
      {'alvo': 'Chat', 'texto': 'segredo'}
    ]
  })).codigo == 'campo');
  assert(!chamar(base({
    'passos': [
      {'tipo': 'digitar', 'alvo': 'Chat'}
    ]
  })).ok);
  assert(!chamar(base({
    'passos': [
      {'alvo': ''}
    ]
  })).ok);
  assert(chamar(base({
    'passos': [
      {'alvo': 'Campo de senha'}
    ]
  })).codigo == 'sensivel');
  assert(chamar(base({
    'passos': [
      {'alvo': 'Chat', 'confirmacao': 'Digite o CVV'}
    ]
  })).codigo == 'sensivel');
  assert(chamar(base({
    'passos': [
      {'alvo': 'Chat', 'confirmacao': 'x' * 81}
    ]
  })).codigo == 'limite');
  assert(chamar(base({
    'passos': [
      {'alvo': 'Chat', 'extra': 1}
    ]
  })).codigo == 'campo');
  final simples = chamar(base({
    'passos': [
      {'alvo': 'Chat'}
    ]
  }));
  assert(simples.ok);
  assert(simples.licao!.passos[0].tipo == 'clicar' &&
      simples.licao!.passos[0].confirmacao == '');

  // 4. Reforço, dedupe e teto.
  final li = r.licoes;
  final reforco = registrarLicaoApp(
    li,
    pacote: 'com.whatsapp',
    objetivo: 'ENVIAR MENSAGEM PARA MAE',
    passos: [
      {'tipo': 'clicar', 'alvo': 'Chat', 'confirmacao': 'Mensagens'}
    ],
    provado: true,
    agora: agora.add(const Duration(seconds: 1)),
  );
  assert(reforco.ok && reforco.licoes.length == 1);
  assert(reforco.licao!.vezes == 2);
  assert(reforco.licao!.criadaEm == agora);
  assert(reforco.licao!.ultimaEm == agora.add(const Duration(seconds: 1)));
  assert(reforco.licao!.passos.length == 1);
  assert(li.single.vezes == 1, 'lista original não pode mudar');

  final outra = registrarLicaoApp(
    li,
    pacote: 'com.whatsapp',
    objetivo: 'Enviar foto para irmão',
    passos: [
      {'tipo': 'tocar', 'alvo': 'Foto'}
    ],
    provado: true,
    agora: agora.add(const Duration(seconds: 2)),
  );
  assert(outra.licoes.length == 2);
  final outroApp = registrarLicaoApp(
    outra.licoes,
    pacote: 'com.instagram.android',
    objetivo: 'Enviar mensagem para mãe',
    passos: [
      {'alvo': 'Chat'}
    ],
    provado: true,
    agora: agora.add(const Duration(seconds: 3)),
  );
  assert(outroApp.licoes.length == 3);
  final teto = registrarLicaoApp(
    li,
    pacote: 'com.whatsapp',
    objetivo: 'Outra coisa diferente',
    passos: [
      {'alvo': 'Chat'}
    ],
    provado: true,
    agora: agora.add(const Duration(seconds: 5)),
    maximo: 1,
  );
  assert(teto.licoes.length == 1 && teto.licoes.single.objetivo.contains('Outra coisa'));

  // 5. Busca e plano de toque.
  var achada = buscarLicaoApp(outra.licoes, 'com.whatsapp', 'enviar mensagem para mae');
  assert(achada != null && achada.pacote == 'com.whatsapp');
  assert(achada?.objetivo == 'Enviar mensagem para mãe');
  achada = buscarLicaoApp(outra.licoes, 'com.whatsapp', 'mandar mensagem para mae');
  assert(achada != null && achada.pacote == 'com.whatsapp');
  assert(buscarLicaoApp(outra.licoes, 'com.whatsapp', 'Ligar para o dentista') == null);
  assert(buscarLicaoApp(outra.licoes, 'com.spotify.music', 'Enviar mensagem para mãe') == null);
  assert(buscarLicaoApp(outra.licoes, 'com.nu.production', 'Enviar mensagem para mãe') == null);
  assert(buscarLicaoApp(outra.licoes, 'com.whatsapp', '  ') == null);

  final plano = planoTocarApp(outra.licoes, 'com.whatsapp', 'Enviar mensagem para mãe');
  assert(plano.ok && plano.licao != null && plano.passos.length == 3);
  assert(plano.passos.first.alvo == 'Chat');
  assert(plano.conferirNaTela && !plano.executarAutomaticamente);
  assert(plano.aviso.contains('Confira o texto/estado na tela'));
  final planoVazio = planoTocarApp(outra.licoes, 'com.whatsapp', 'Objetivo nunca provado');
  assert(planoVazio.ok && planoVazio.licao == null && planoVazio.passos.isEmpty);
  assert(planoVazio.aviso.contains('Nenhuma lição provada'));

  // 6. Remoção e listagem.
  final semUma = removerLicaoApp(outra.licoes, 'com.whatsapp', 'Enviar mensagem para mãe');
  assert(semUma.length == outra.licoes.length - 1);
  assert(semUma.every((l) => l.objetivo != 'Enviar mensagem para mãe'));
  assert(outra.licoes.length == 2);
  assert(removerLicaoApp(outra.licoes, 'x', 'y').length == outra.licoes.length);
  final listaApp = listarLicoesDoApp(outra.licoes, 'com.whatsapp');
  assert(listaApp.length == 2);
  assert(!listaApp[0].ultimaEm.isBefore(listaApp[1].ultimaEm));
  assert(listarLicoesDoApp(outra.licoes, 'com.nu.production').isEmpty);

  // 7. Lição forjada de app de banco não é sugerida.
  final forjada = [
    LicaoApp(
      id: 'licao-x',
      pacote: 'com.nu.production',
      objetivo: 'Enviar mensagem para mãe',
      chave: 'enviar mensagem para mae',
      passos: const [PassoLicaoApp(alvo: 'Chat')],
      vezes: 1,
      criadaEm: agora,
      ultimaEm: agora,
    )
  ];
  assert(buscarLicaoApp(forjada, 'com.nu.production', 'Enviar mensagem para mãe') == null);
  assert(planoTocarApp(forjada, 'com.nu.production', 'Enviar mensagem para mãe').licao == null);

  // 8. Serialização, leitura tolerante e mesclagem entre aparelhos.
  bool mesmaLicao(LicaoApp a, LicaoApp b) {
    if (a.id != b.id ||
        a.pacote != b.pacote ||
        a.objetivo != b.objetivo ||
        a.chave != b.chave ||
        a.vezes != b.vezes ||
        a.criadaEm.millisecondsSinceEpoch != b.criadaEm.millisecondsSinceEpoch ||
        a.ultimaEm.millisecondsSinceEpoch != b.ultimaEm.millisecondsSinceEpoch ||
        a.passos.length != b.passos.length) {
      return false;
    }
    for (var i = 0; i < a.passos.length; i++) {
      final pa = a.passos[i];
      final pb = b.passos[i];
      if (pa.tipo != pb.tipo || pa.alvo != pb.alvo || pa.confirmacao != pb.confirmacao) {
        return false;
      }
    }
    return true;
  }

  final baseLicao = registrarLicaoApp(const [],
          pacote: 'com.whatsapp',
          objetivo: 'Enviar mensagem para mãe',
          passos: passos,
          provado: true,
          agora: agora)
      .licao!;
  final insta = registrarLicaoApp(const [],
          pacote: 'com.instagram.android',
          objetivo: 'Enviar mensagem para mãe',
          passos: passos,
          provado: true,
          agora: agora.add(const Duration(seconds: 3)))
      .licao!;

  final json = serializarLicoesApp([baseLicao]);
  final jsonLista = jsonDecode(json) as List;
  assert(jsonLista.length == 1 && jsonLista.first['id'] == baseLicao.id);
  final lido = carregarLicoesApp(json);
  assert(lido.ok && lido.licoes.length == 1 && mesmaLicao(lido.licoes.first, baseLicao));
  assert(lido.ignoradas == 0 && lido.duplicadas == 0);
  final resultadoRegistro = registrarLicaoApp(const [],
      pacote: 'com.whatsapp',
      objetivo: 'Enviar mensagem para mãe',
      passos: passos,
      provado: true,
      agora: agora);
  assert((jsonDecode(serializarLicoesApp(resultadoRegistro)) as List).length == 1);
  assert(serializarLicoesApp(baseLicao) == '[]' &&
      serializarLicoesApp(null) == '[]' &&
      serializarLicoesApp('x') == '[]');

  assert(carregarLicoesApp(null).ok &&
      carregarLicoesApp(null).licoes.isEmpty &&
      carregarLicoesApp('').ok &&
      carregarLicoesApp('   ').licoes.isEmpty &&
      carregarLicoesApp(lido).ok &&
      carregarLicoesApp(lido.licoes).ok);
  final jsonRuim = carregarLicoesApp('{');
  assert(!jsonRuim.ok &&
      jsonRuim.codigo == 'json' &&
      jsonRuim.erro.contains('JSON') &&
      jsonRuim.licoes.isEmpty);
  final formatoRuim = carregarLicoesApp('{"a":1}');
  assert(!formatoRuim.ok &&
      formatoRuim.codigo == 'formato' &&
      formatoRuim.licoes.isEmpty);

  final baseMapa = baseLicao.paraMapa();
  final bloqueadaMapa = <String, Object?>{...baseMapa, 'pacote': 'com.nu.production'};
  final secretaMapa = <String, Object?>{
    ...baseMapa,
    'passos': [
      {'tipo': 'clicar', 'alvo': 'Campo de senha', 'confirmacao': 'ok'}
    ]
  };
  final semPassosMapa = <String, Object?>{...baseMapa, 'passos': <Object?>[]};
  final suja = <Object?>[baseMapa, null, 42, bloqueadaMapa, secretaMapa, semPassosMapa];
  final limpa = carregarLicoesApp(suja);
  assert(limpa.ok && limpa.licoes.length == 1 && limpa.licoes.first.pacote == 'com.whatsapp');
  assert(limpa.ignoradas == 5 && limpa.duplicadas == 0);
  final jsonLimpo = serializarLicoesApp(suja);
  assert((jsonDecode(jsonLimpo) as List).length == 1 &&
      !jsonLimpo.contains('senha') &&
      !jsonLimpo.contains('nu.production'));

  final ms = agora.millisecondsSinceEpoch;
  final antigaMapa = <String, Object?>{
    ...baseMapa,
    'vezes': 1,
    'criadaEm': ms - 5000,
    'ultimaEm': ms,
    'passos': [
      {'tipo': 'clicar', 'alvo': 'Antigo', 'confirmacao': 'ok'}
    ]
  };
  final novaMapa = <String, Object?>{
    ...baseMapa,
    'vezes': 3,
    'criadaEm': ms + 1000,
    'ultimaEm': ms + 2000,
    'passos': [
      {'tipo': 'clicar', 'alvo': 'Novo', 'confirmacao': 'Novo'}
    ]
  };
  final ded = carregarLicoesApp([antigaMapa, novaMapa]);
  assert(ded.ok && ded.licoes.length == 1 && ded.duplicadas == 1);
  assert(ded.licoes.first.vezes == 3 &&
      ded.licoes.first.criadaEm.millisecondsSinceEpoch == ms - 5000 &&
      ded.licoes.first.ultimaEm.millisecondsSinceEpoch == ms + 2000 &&
      ded.licoes.first.passos.first.alvo == 'Novo');
  final dedInvertida = carregarLicoesApp([novaMapa, antigaMapa]);
  assert(mesmaLicao(dedInvertida.licoes.first, ded.licoes.first));

  final estranhaMapa = <String, Object?>{
    ...baseMapa,
    'id': 'licao-forjado',
    'vezes': 50000,
    'criadaEm': null,
    'ultimaEm': null
  };
  final cEstranha = carregarLicoesApp([estranhaMapa]);
  assert(cEstranha.ok &&
      cEstranha.licoes.first.vezes == 9999 &&
      cEstranha.licoes.first.id == baseLicao.id &&
      cEstranha.licoes.first.criadaEm.millisecondsSinceEpoch == 0 &&
      cEstranha.licoes.first.ultimaEm.millisecondsSinceEpoch == 0);
  final cNegativa = carregarLicoesApp([<String, Object?>{...baseMapa, 'vezes': -3}]);
  final cTexto = carregarLicoesApp([<String, Object?>{...baseMapa, 'vezes': 'abc'}]);
  assert(cNegativa.licoes.first.vezes == 1 && cTexto.licoes.first.vezes == 1);
  final iso = DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toIso8601String();
  final cIso = carregarLicoesApp([<String, Object?>{...baseMapa, 'criadaEm': iso, 'ultimaEm': iso}]);
  assert(cIso.ok &&
      cIso.licoes.first.criadaEm.millisecondsSinceEpoch == ms &&
      cIso.licoes.first.ultimaEm.millisecondsSinceEpoch == ms);

  final jsonGrande =
      serializarLicoesApp([baseLicao, insta, ded.licoes.first], maximo: 1);
  final jsonGrandeLista = jsonDecode(jsonGrande) as List;
  assert(jsonGrandeLista.length == 1 &&
      jsonGrandeLista.first['objetivo'] == 'Enviar mensagem para mãe');

  // Mesclagem entre dois aparelhos.
  final antigaA = <String, Object?>{
    ...baseMapa,
    'vezes': 4,
    'criadaEm': ms - 1000,
    'ultimaEm': ms,
    'passos': [
      {'tipo': 'clicar', 'alvo': 'A', 'confirmacao': 'ok'}
    ]
  };
  final antigaB = <String, Object?>{
    ...baseMapa,
    'vezes': 2,
    'criadaEm': ms - 3000,
    'ultimaEm': ms - 2000,
    'passos': [
      {'tipo': 'clicar', 'alvo': 'B', 'confirmacao': 'ok'}
    ]
  };
  final antesA = jsonEncode([antigaA]);
  final antesB = jsonEncode([antigaB]);
  final mA = mesclarLicoesApp([antigaA], [antigaB]);
  assert(mA.ok && mA.licoes.length == 1 && mA.duplicadas == 1 && mA.ignoradas == 0);
  assert(mA.licoes.first.passos.first.alvo == 'A' &&
      mA.licoes.first.vezes == 4 &&
      mA.licoes.first.criadaEm.millisecondsSinceEpoch == ms - 3000 &&
      mA.licoes.first.ultimaEm.millisecondsSinceEpoch == ms);
  assert(jsonEncode([antigaA]) == antesA && jsonEncode([antigaB]) == antesB);

  final novaB = <String, Object?>{
    ...baseMapa,
    'vezes': 2,
    'criadaEm': ms + 500,
    'ultimaEm': ms + 3000,
    'passos': [
      {'tipo': 'clicar', 'alvo': 'B nova', 'confirmacao': 'ok'}
    ]
  };
  final mB = mesclarLicoesApp([antigaA], [novaB]);
  assert(mB.ok &&
      mB.licoes.length == 1 &&
      mB.licoes.first.passos.first.alvo == 'B nova' &&
      mB.licoes.first.vezes == 4 &&
      mB.licoes.first.criadaEm.millisecondsSinceEpoch == ms - 1000 &&
      mB.licoes.first.ultimaEm.millisecondsSinceEpoch == ms + 3000);

  final outroObj = registrarLicaoApp(const [],
          pacote: 'com.whatsapp',
          objetivo: 'Enviar foto',
          passos: passos,
          provado: true,
          agora: agora.add(const Duration(seconds: 5)))
      .licao!;
  final mDiff = mesclarLicoesApp([antigaA], [insta, outroObj]);
  assert(mDiff.ok && mDiff.licoes.length == 3 && mDiff.duplicadas == 0 && mDiff.ignoradas == 0);
  final mSuja = mesclarLicoesApp([baseMapa, bloqueadaMapa, secretaMapa], const []);
  assert(mSuja.ok && mSuja.licoes.length == 1 && mSuja.ignoradas == 2 && mSuja.duplicadas == 0);
  final mTeto = mesclarLicoesApp([baseLicao], [outroObj], maximo: 1);
  assert(mTeto.ok && mTeto.licoes.length == 1 && mTeto.licoes.first.objetivo == 'Enviar foto');
  final mRuim = mesclarLicoesApp(null, const []);
  assert(!mRuim.ok && mRuim.codigo == 'licoes' && mRuim.licoes.isEmpty);

  final carregadoJson = carregarLicoesApp(serializarLicoesApp([baseLicao, insta]));
  assert(carregadoJson.ok && carregadoJson.licoes.length == 2);
  final recarregado = carregarLicoesApp(serializarLicoesApp(carregadoJson.licoes));
  assert(recarregado.ok &&
      recarregado.licoes.length == 2 &&
      mesmaLicao(recarregado.licoes[0], carregadoJson.licoes[0]) &&
      mesmaLicao(recarregado.licoes[1], carregadoJson.licoes[1]));

  print('ok licoes_app');
}
