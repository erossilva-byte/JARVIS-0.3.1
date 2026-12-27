import 'package:jarvis_nova/core/digest_memoria.dart';
import 'package:jarvis_nova/core/memoria.dart';
import 'package:jarvis_nova/core/memoria_conversa.dart';

void main() {
  // 1. Extração de fatos.
  assert(extrairFatosMemoria('Eu gosto de café sem açúcar').join() ==
      'gosto de café sem açúcar');
  assert(extrairFatosMemoria('prefiro trabalhar de manhã').join() ==
      'prefiro trabalhar de manhã');
  assert(extrairFatosMemoria('moro em Recife').single == 'moro em Recife');
  assert(extrairFatosMemoria('trabalho como eletricista').single ==
      'trabalho como eletricista');
  assert(extrairFatosMemoria('meu nome é Ana').single == 'nome é Ana');
  assert(extrairFatosMemoria('estudo engenharia elétrica').single ==
      'estudo engenharia elétrica');
  assert(extrairFatosMemoria('tenho um cachorro chamado Rex').single ==
      'tenho um cachorro chamado Rex');
  assert(extrairFatosMemoria('Jarvis, eu prefiro chá').single == 'prefiro chá');
  assert(extrairFatosMemoria('eu gosto de pizza?').isEmpty);
  assert(extrairFatosMemoria('abra o app').isEmpty);
  assert(extrairFatosMemoria('ele gosta de futebol').isEmpty);
  assert(extrairFatosMemoria('minha senha é 1234').isEmpty);
  assert(extrairFatosMemoria('gosto de token').isEmpty);
  assert(extrairFatosMemoria('   ').isEmpty);
  assert(extrairFatosMemoria('oi').isEmpty);

  // 2. Janela do dia, ordenação e dedupe.
  final ontem = DateTime(2026, 12, 26, 22);
  final agora = DateTime(2026, 12, 27, 23, 40);
  final trocas = <TrocaDeConversa>[
    TrocaDeConversa(em: ontem, pergunta: 'Eu gosto de café', resposta: 'ok'),
    TrocaDeConversa(
        em: DateTime(2026, 12, 27, 9), pergunta: 'Eu moro em Recife', resposta: 'ok'),
    TrocaDeConversa(
        em: DateTime(2026, 12, 27, 10),
        pergunta: 'O que é um capacitor?',
        resposta: 'ok'),
    TrocaDeConversa(
        em: DateTime(2026, 12, 27, 11),
        pergunta: 'Eu prefiro chá gelado',
        resposta: 'ok'),
    TrocaDeConversa(
        em: DateTime(2026, 12, 27, 12),
        pergunta: 'Eu prefiro cha gelado',
        resposta: 'ok'),
    TrocaDeConversa(
        em: agora.add(const Duration(minutes: 1)),
        pergunta: 'Eu estudo física',
        resposta: 'ok'),
    TrocaDeConversa(
        em: DateTime(2026, 12, 27, 13), pergunta: '   ', resposta: 'ok'),
  ];
  final d = montarDigestDoDia(trocas, agora: agora);
  assert(d.ok && d.dia == '2026-12-27');
  assert(!d.fatos.any((f) => f.texto.contains('café')));
  assert(d.fatos.map((f) => f.chave).join('|') ==
      'moro em recife|prefiro cha gelado');
  assert(d.fatos.where((f) => f.chave.contains('cha gelado')).length == 1);
  assert(d.analisadas == 4 && d.ignoradas == 2);
  assert(!d.fatos.any((f) => f.chave.contains('fisica')));
  assert(d.fatos.every((f) =>
      RegExp(r'^dg-[0-9a-f]{8}$').hasMatch(f.id) &&
      f.chave.isNotEmpty &&
      f.origem == 'conversa'));
  assert(d.resumo.contains('2 fato(s) para revisar'));
  assert(d.resumo.contains('Nada foi gravado'));
  final texto = textoDoDigest(d);
  assert(texto.contains('1. moro em Recife'));
  assert(texto.contains('2. prefiro chá gelado'));

  // 3. Janela explícita e limite.
  final dOntem = montarDigestDoDia(trocas, agora: agora, inicio: ontem);
  assert(dOntem.fatos.any((f) => f.texto.contains('café')));
  final muitas = <TrocaDeConversa>[];
  for (var i = 0; i < 8; i++) {
    muitas.add(TrocaDeConversa(
      em: DateTime(2026, 12, 27, 0, 1 + i),
      pergunta: 'eu gosto de sabor${String.fromCharCode(97 + i)}',
      resposta: 'ok',
    ));
  }
  final dLim = montarDigestDoDia(muitas, agora: agora);
  assert(dLim.fatos.length == maxFatosDigest && maxFatosDigest == 5);
  assert(montarDigestDoDia(muitas, agora: agora, limite: 2).fatos.length == 2);
  assert(montarDigestDoDia(muitas, agora: agora, limite: 9).fatos.length == 5);
  assert(montarDigestDoDia(muitas, agora: agora, limite: 0).fatos.length == 5);
  assert(dLim.fatos.first.texto == 'gosto de sabora');
  assert(dLim.fatos[4].texto == 'gosto de sabore');

  // 4. Sem fatos e erros.
  final vazio = montarDigestDoDia(
    [TrocaDeConversa(em: agora.subtract(const Duration(minutes: 5)), pergunta: 'Oi, tudo bem?', resposta: 'ok')],
    agora: agora,
  );
  assert(vazio.ok && vazio.fatos.isEmpty);
  assert(vazio.resumo.contains('nenhum fato novo'));
  assert(textoDoDigest(vazio).isEmpty);
  final comFuturo = montarDigestDoDia(
    [TrocaDeConversa(em: agora.add(const Duration(hours: 1)), pergunta: 'eu gosto de praia', resposta: 'ok')],
    agora: agora,
  );
  assert(comFuturo.fatos.isEmpty);
  final inicioDepois = montarDigestDoDia(
    const [],
    agora: agora,
    inicio: agora.add(const Duration(minutes: 1)),
  );
  assert(!inicioDepois.ok && inicioDepois.codigo == 'opcoes');

  // 5. Aceitar e recusar fatos do digest (puro, sem gravar no cofre).
  final base = montarDigestDoDia(trocas, agora: agora);
  final antesBase = base.fatos.map((f) => '${f.id}|${f.texto}|${f.chave}').join(';');
  final alvoAceitar = base.fatos[0];
  final alvoPref = base.fatos[1];

  final aceito = aceitarFatoDoDigest(base, alvoAceitar.id, agora: agora);
  assert(aceito.ok && aceito.acao == 'aceitar' && aceito.codigo.isEmpty && aceito.erro.isEmpty);
  assert(aceito.fato != null && aceito.fato!.id == alvoAceitar.id && aceito.fato!.texto == alvoAceitar.texto);
  final nota = aceito.nota!;
  assert(RegExp(r'^mem-[0-9a-f]{8}$').hasMatch(nota.id), nota.id);
  assert(nota.texto == 'moro em Recife' && nota.titulo == 'moro em Recife');
  assert(nota.tema == 'contextos' && nota.tags.join(',') == 'digest,contextos');
  assert(nota.importancia == 1 && nota.criadaEm == agora && nota.atualizadaEm == agora);
  assert(aceito.motivo.contains('pronto para gravar no cofre') && aceito.motivo.contains('nada foi gravado aqui'));
  assert(base.fatos.length == 2 && base.fatos.map((f) => '${f.id}|${f.texto}|${f.chave}').join(';') == antesBase);
  assert(aceito.fatosRestantes.length == 1 && aceito.fatosRestantes[0].id == alvoPref.id);
  assert(aceito.digestRestante != null && aceito.digestRestante!.fatos.length == 1);
  assert(aceito.digestRestante!.resumo.contains('1 fato(s) para revisar'));
  assert(textoDoDigest(aceito.digestRestante!).contains('prefiro chá gelado') &&
      !textoDoDigest(aceito.digestRestante!).contains('moro em Recife'));

  final aceitoPref = aceitarFatoDoDigest(base, alvoPref.id, agora: agora);
  assert(aceitoPref.ok && aceitoPref.nota!.tema == 'preferencias' && aceitoPref.nota!.tags.join(',') == 'digest,preferencias');
  final aceitoIndice = aceitarFatoDoDigest(base, 1, agora: agora);
  assert(aceitoIndice.ok && aceitoIndice.fato!.id == alvoPref.id && aceitoIndice.nota!.texto == 'prefiro chá gelado');
  final idRepetido = aceitarFatoDoDigest(base, alvoAceitar.id, agora: agora).nota!.id;
  assert(idRepetido == nota.id);

  final recusado = recusarFatoDoDigest(base, alvoAceitar.id);
  assert(recusado.ok && recusado.acao == 'recusar' && recusado.nota == null);
  assert(recusado.motivo.contains('não será guardado na memória'));
  assert(recusado.fatosRestantes.length == 1 && recusado.digestRestante!.fatos[0].id == alvoPref.id);
  assert(base.fatos.length == 2 && base.fatos.map((f) => '${f.id}|${f.texto}|${f.chave}').join(';') == antesBase);
  final recusadoIndice = recusarFatoDoDigest(base, 0);
  assert(recusadoIndice.ok && recusadoIndice.fato!.id == alvoAceitar.id);

  final seq1 = aceitarFatoDoDigest(base, alvoAceitar.id, agora: agora);
  final seq2 = aceitarFatoDoDigest(seq1.digestRestante, alvoPref.id, agora: agora);
  assert(seq2.ok && seq2.fatosRestantes.isEmpty && seq2.digestRestante!.resumo.contains('nenhum fato novo'));
  assert(aceitarFatoDoDigest(seq2.digestRestante, alvoAceitar.id).codigo == 'nao-encontrado');
  assert(textoDoDigest(seq2.digestRestante!).isEmpty);

  final aliasGuardar = decidirFatoDoDigest(base, 'guardar', alvoAceitar.id, agora: agora);
  assert(aliasGuardar.ok && aliasGuardar.acao == 'aceitar');
  final aliasIgnorar = decidirFatoDoDigest(base, 'ignorar', alvoAceitar.id);
  assert(aliasIgnorar.ok && aliasIgnorar.acao == 'recusar');
  final acaoRuim = decidirFatoDoDigest(base, 'talvez', alvoAceitar.id);
  assert(!acaoRuim.ok && acaoRuim.codigo == 'acao' && acaoRuim.erro.contains('Decisão inválida'));
  final acaoVazia = decidirFatoDoDigest(base, '', alvoAceitar.id);
  assert(!acaoVazia.ok && acaoVazia.codigo == 'acao');

  final digestNulo = aceitarFatoDoDigest(null, 0);
  assert(!digestNulo.ok && digestNulo.codigo == 'digest' && digestNulo.nota == null && digestNulo.digestRestante == null);
  assert(recusarFatoDoDigest(null, 0).codigo == 'digest');
  final digestFalso = DigestMemoria(ok: false, codigo: 'x', erro: 'x', dia: '');
  assert(aceitarFatoDoDigest(digestFalso, 0).codigo == 'digest');
  assert(aceitarFatoDoDigest(base, null).codigo == 'nao-encontrado');
  assert(aceitarFatoDoDigest(base, 'dg-inexistente').codigo == 'nao-encontrado');
  assert(aceitarFatoDoDigest(base, -1).codigo == 'nao-encontrado');
  assert(aceitarFatoDoDigest(base, 99).codigo == 'nao-encontrado');
  assert(aceitarFatoDoDigest(base, ' ${alvoAceitar.id} ', agora: agora).ok);

  final forjadoSensivel = DigestMemoria(
    ok: true, codigo: '', erro: '', dia: '2026-12-27',
    fatos: [FatoDigest(id: 'dg-00000001', texto: 'minha senha é 1234', chave: 'minha senha e 1234', em: DateTime(2026, 12, 27))],
  );
  final sensivel = aceitarFatoDoDigest(forjadoSensivel, 'dg-00000001');
  assert(!sensivel.ok && sensivel.codigo == 'sensivel' && sensivel.nota == null);
  assert(recusarFatoDoDigest(forjadoSensivel, 'dg-00000001').ok);
  final forjadoCurto = DigestMemoria(
    ok: true, codigo: '', erro: '', dia: '2026-12-27',
    fatos: [FatoDigest(id: 'dg-00000002', texto: '  ', chave: '', em: DateTime(2026, 12, 27))],
  );
  assert(aceitarFatoDoDigest(forjadoCurto, 0).codigo == 'fato' && recusarFatoDoDigest(forjadoCurto, 0).ok);
  final forjadoLongo = DigestMemoria(
    ok: true, codigo: '', erro: '', dia: '2026-12-27',
    fatos: [FatoDigest(id: 'dg-00000003', texto: 'gosto de ${'a' * 200}', chave: '', em: DateTime(2026, 12, 27))],
  );
  final notaLonga = aceitarFatoDoDigest(forjadoLongo, 0, agora: agora);
  assert(notaLonga.ok && notaLonga.nota!.titulo.length == 80);
  assert(RegExp(r'^mem-[0-9a-f]{8}$').hasMatch(notaLonga.nota!.id));

  final imp3 = aceitarFatoDoDigest(base, alvoAceitar.id, agora: agora, importancia: 3);
  assert(imp3.nota!.importancia == 3);
  assert(aceitarFatoDoDigest(base, alvoAceitar.id, agora: agora, importancia: 9).nota!.importancia == 3);
  assert(aceitarFatoDoDigest(base, alvoAceitar.id, agora: agora, importancia: -2).nota!.importancia == 0);
  assert(temaDoFato('gosto de café') == 'preferencias' && temaDoFato('prefiro chá') == 'preferencias');
  assert(temaDoFato('tenho um projeto novo') == 'projetos' && temaDoFato('minha empresa') == 'projetos');
  assert(temaDoFato('minha rotina de manhã') == 'rotinas');
  assert(temaDoFato('moro em Recife') == 'contextos' && temaDoFato(null) == 'contextos');
  assert(temasNotaDigest.join(',') == 'contextos,preferencias,projetos,rotinas');
  assert(temasNotaDigest.every((t) => temasMemoria.containsKey(t)));

  print('ok digest_memoria');
}
