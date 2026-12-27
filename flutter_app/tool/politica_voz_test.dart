import 'package:jarvis_nova/core/politica_voz.dart';

void main() {
  // 1. Avisos de nuvem escritos.
  assert(RegExp(r'texto.*sai do aparelho.*Fish Audio', caseSensitive: false)
      .hasMatch(avisoNuvemTtsVoz));
  assert(RegExp(r'áudio.*sai do aparelho', caseSensitive: false)
      .hasMatch(avisoNuvemSttVoz));
  assert(avisoDeNuvem('tts') == avisoNuvemTtsVoz);
  assert(avisoDeNuvem('fala') == avisoNuvemTtsVoz);
  assert(avisoDeNuvem('VOZ') == avisoNuvemTtsVoz);
  assert(avisoDeNuvem('stt') == avisoNuvemSttVoz);
  assert(avisoDeNuvem('transcricao') == avisoNuvemSttVoz);
  assert(avisoDeNuvem('microfone') == avisoNuvemSttVoz);
  assert(avisoDeNuvem('outro').isEmpty);
  assert(avisosDaTelaVoz.length == 2);
  assert(avisosDaTelaVoz.every((a) => a.contains('sai do aparelho')));

  const nuvem = EstadoPoliticaVoz(
    nuvemLigada: true,
    nuvemComChave: true,
    redeDisponivel: true,
  );

  // 2. Padrões: sem nuvem, voz do aparelho.
  var p = decidirPoliticaVoz(const EstadoPoliticaVoz());
  assert(p.ok && p.rota == 'aparelho' && p.voz == 'aparelho');
  assert(p.aviso.isEmpty && p.avisoNuvem.isEmpty && !p.saiDoAparelho);
  p = decidirPoliticaVoz(const EstadoPoliticaVoz(motorAparelhoPronto: false));
  assert(p.ok && p.rota == 'nenhuma' && p.aviso.contains('Nenhuma voz disponível'));

  // 3. Nuvem configurada e sem economia.
  p = decidirPoliticaVoz(nuvem);
  assert(p.ok && p.rota == 'nuvem' && p.voz == 'externa');
  assert(p.saiDoAparelho && p.avisoNuvem == avisoNuvemTtsVoz);
  assert(p.aviso.isEmpty && p.nuvemDisponivel);

  // 4. Economia mantém as regras do plano de fala.
  for (final estado in <EstadoPoliticaVoz>[
    const EstadoPoliticaVoz(nuvemLigada: true, nuvemComChave: true, redeMovel: true),
    const EstadoPoliticaVoz(
        nuvemLigada: true, nuvemComChave: true, modoEssencial: true),
    const EstadoPoliticaVoz(
        nuvemLigada: true,
        nuvemComChave: true,
        bateria: 10,
        carregando: false),
  ]) {
    p = decidirPoliticaVoz(estado);
    assert(p.rota == 'aparelho' && p.economia);
    assert(p.aviso.contains('voz externa fica'));
    assert(p.avisoNuvem.isEmpty && !p.saiDoAparelho);
  }
  p = decidirPoliticaVoz(const EstadoPoliticaVoz(
      nuvemLigada: true,
      nuvemComChave: true,
      redeMovel: true,
      vozNeuralOffline: true));
  assert(p.rota == 'neural' && p.voz == 'neural');
  assert(p.aviso.contains('Voz neural do aparelho') && !p.saiDoAparelho);
  p = decidirPoliticaVoz(const EstadoPoliticaVoz(
      nuvemLigada: true,
      nuvemComChave: true,
      bateria: 10,
      carregando: true));
  assert(p.rota == 'nuvem' && !p.economia);
  p = decidirPoliticaVoz(const EstadoPoliticaVoz(
      nuvemLigada: true,
      nuvemComChave: true,
      bateria: 21,
      carregando: false));
  assert(p.rota == 'nuvem' && !p.economia);
  p = decidirPoliticaVoz(const EstadoPoliticaVoz(
      nuvemLigada: true,
      nuvemComChave: true,
      bateria: 20,
      carregando: false));
  assert(p.rota == 'aparelho' && p.economia && p.motivoEconomia.contains('20%'));

  // 5. Sem nuvem ou sem rede: fallback honesto.
  p = decidirPoliticaVoz(const EstadoPoliticaVoz(vozNeuralOffline: true));
  assert(p.rota == 'neural' && p.aviso.isEmpty && p.avisoNuvem.isEmpty);
  p = decidirPoliticaVoz(const EstadoPoliticaVoz(
      vozNeuralOffline: true, motorAparelhoPronto: false));
  assert(p.rota == 'neural');
  p = decidirPoliticaVoz(
      const EstadoPoliticaVoz(nuvemLigada: true, nuvemComChave: false));
  assert(p.rota == 'aparelho' && !p.nuvemDisponivel && p.aviso.isEmpty);
  p = decidirPoliticaVoz(const EstadoPoliticaVoz(
      nuvemLigada: true, nuvemComChave: true, redeDisponivel: false));
  assert(p.rota == 'aparelho' && p.aviso.contains('Sem rede') && !p.saiDoAparelho);
  p = decidirPoliticaVoz(const EstadoPoliticaVoz(
      nuvemLigada: true,
      nuvemComChave: true,
      redeDisponivel: false,
      vozNeuralOffline: true));
  assert(p.rota == 'neural' && p.aviso.contains('Sem rede'));
  p = decidirPoliticaVoz(const EstadoPoliticaVoz(
      nuvemLigada: true,
      nuvemComChave: true,
      redeDisponivel: false,
      motorAparelhoPronto: false));
  assert(p.rota == 'nenhuma' && p.aviso.contains('Sem rede'));
  p = decidirPoliticaVoz(const EstadoPoliticaVoz(
      nuvemLigada: true,
      nuvemComChave: true,
      motorAparelhoPronto: false));
  assert(p.rota == 'nuvem');

  // 6. Preferências explícitas.
  p = decidirPoliticaVoz(const EstadoPoliticaVoz(
      preferencia: 'aparelho',
      nuvemLigada: true,
      nuvemComChave: true,
      redeMovel: true,
      vozNeuralOffline: true));
  assert(p.rota == 'aparelho' && !p.saiDoAparelho);
  p = decidirPoliticaVoz(const EstadoPoliticaVoz(
      preferencia: 'aparelho',
      motorAparelhoPronto: false,
      nuvemLigada: true,
      nuvemComChave: true));
  assert(p.rota == 'nenhuma' && p.aviso.contains('só o aparelho'));

  p = decidirPoliticaVoz(const EstadoPoliticaVoz(
      preferencia: 'neural',
      vozNeuralOffline: true,
      nuvemLigada: true,
      nuvemComChave: true));
  assert(p.rota == 'neural' && !p.saiDoAparelho);
  p = decidirPoliticaVoz(const EstadoPoliticaVoz(preferencia: 'neural'));
  assert(p.rota == 'aparelho' && p.aviso.contains('não está instalada'));
  p = decidirPoliticaVoz(const EstadoPoliticaVoz(
      preferencia: 'neural', motorAparelhoPronto: false));
  assert(p.rota == 'nenhuma' && p.aviso.contains('não está instalada'));

  p = decidirPoliticaVoz(const EstadoPoliticaVoz(
      preferencia: 'nuvem',
      nuvemLigada: true,
      nuvemComChave: true,
      redeMovel: true,
      vozNeuralOffline: true));
  assert(p.rota == 'nuvem' && p.aviso.contains('economia (rede móvel)'));
  assert(p.saiDoAparelho && p.avisoNuvem.isNotEmpty);
  p = decidirPoliticaVoz(const EstadoPoliticaVoz(
      preferencia: 'nuvem',
      forcarNuvem: true,
      nuvemLigada: true,
      nuvemComChave: false,
      vozNeuralOffline: true));
  assert(p.rota == 'neural' && p.aviso.contains('falta a chave'));
  assert(!p.saiDoAparelho && p.avisoNuvem.isEmpty);
  p = decidirPoliticaVoz(const EstadoPoliticaVoz(
      preferencia: 'nuvem',
      nuvemLigada: true,
      nuvemComChave: true,
      redeDisponivel: false,
      motorAparelhoPronto: false));
  assert(p.rota == 'nenhuma' && p.aviso.contains('Nenhuma voz respondeu'));
  p = decidirPoliticaVoz(const EstadoPoliticaVoz(
      forcarNuvem: true,
      nuvemLigada: true,
      nuvemComChave: true,
      redeMovel: true));
  assert(p.rota == 'nuvem' && p.economia);

  // 7. Aliases, validação e extremos.
  p = decidirPoliticaVoz(const EstadoPoliticaVoz(
      preferencia: 'externa', nuvemLigada: true, nuvemComChave: true));
  assert(p.rota == 'nuvem');
  p = decidirPoliticaVoz(
      const EstadoPoliticaVoz(preferencia: 'offline', vozNeuralOffline: true));
  assert(p.rota == 'neural');
  p = decidirPoliticaVoz(const EstadoPoliticaVoz(preferencia: 'telepatia'));
  assert(!p.ok && p.codigo == 'preferencia' && p.rota == 'nenhuma');
  assert(p.avisoNuvem.isEmpty);
  p = decidirPoliticaVoz(const EstadoPoliticaVoz(preferencia: ' NUVEM ',
      nuvemLigada: true, nuvemComChave: true));
  assert(p.rota == 'nuvem');
  p = decidirPoliticaVoz(const EstadoPoliticaVoz(
      nuvemLigada: true, nuvemComChave: true, bateria: 999));
  assert(!p.economia && p.rota == 'nuvem');
  p = decidirPoliticaVoz(const EstadoPoliticaVoz(
      nuvemLigada: true, nuvemComChave: true, bateria: -5, carregando: false));
  assert(p.economia && p.motivoEconomia.contains('0%'));

  for (final estado in <EstadoPoliticaVoz>[
    nuvem,
    const EstadoPoliticaVoz(nuvemLigada: true, nuvemComChave: true, redeMovel: true),
    const EstadoPoliticaVoz(vozNeuralOffline: true),
    const EstadoPoliticaVoz(preferencia: 'aparelho'),
    const EstadoPoliticaVoz(motorAparelhoPronto: false),
  ]) {
    p = decidirPoliticaVoz(estado);
    final coerente = p.rota == 'nuvem'
        ? p.saiDoAparelho && p.avisoNuvem == avisoNuvemTtsVoz
        : !p.saiDoAparelho && p.avisoNuvem.isEmpty;
    assert(coerente, 'aviso de nuvem fora da rota nuvem (${p.rota})');
  }

  // 8. Texto para a tela.
  p = decidirPoliticaVoz(nuvem);
  final t = textoDaPoliticaVoz(p);
  assert(t.contains('Voz escolhida: voz na nuvem') && t.contains('sai do aparelho'));
  p = decidirPoliticaVoz(const EstadoPoliticaVoz(preferencia: 'x'));
  assert(textoDaPoliticaVoz(p).contains('inválida'));

  print('ok politica_voz');
}
