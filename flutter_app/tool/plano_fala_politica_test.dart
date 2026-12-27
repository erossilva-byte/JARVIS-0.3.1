import 'package:jarvis_nova/core/plano_fala.dart';
import 'package:jarvis_nova/core/politica_voz.dart';

void main() {
  const nuvemOk = EstadoPoliticaVoz(nuvemLigada: true, nuvemComChave: true);

  // 1. Sem texto e microfone aberto vêm antes da política.
  var plano = planejarFalaComPolitica(nuvemOk, caracteres: 0);
  assert(plano.voz == VozDaFala.nenhuma && plano.limiteCaracteres == 0);
  assert(!plano.falar && plano.aviso.contains('Não há texto'));
  plano = planejarFalaComPolitica(nuvemOk,
      caracteres: 10, microfoneAberto: true);
  assert(plano.voz == VozDaFala.nenhuma && !plano.falar);
  assert(plano.aviso.contains('microfone') && plano.avisoNuvem.isEmpty);

  // 2. Rota nuvem: voz externa, texto inteiro e aviso de nuvem.
  plano = planejarFalaComPolitica(nuvemOk, caracteres: 10);
  assert(plano.voz == VozDaFala.externa && plano.rota == 'nuvem');
  assert(plano.limiteCaracteres == limiteFalaNormal);
  assert(plano.avisoNuvem == avisoNuvemTtsVoz);
  assert(plano.falar && plano.motivo.isNotEmpty && !plano.economizou);

  // 3. Sem nuvem usa o aparelho, sem aviso de nuvem.
  plano = planejarFalaComPolitica(const EstadoPoliticaVoz(), caracteres: 10);
  assert(plano.voz == VozDaFala.aparelho && plano.rota == 'aparelho');
  assert(plano.limiteCaracteres == limiteFalaNormal);
  assert(plano.avisoNuvem.isEmpty && !plano.economizou && plano.falar);

  // 4. Economia encurta a fala local.
  plano = planejarFalaComPolitica(
      const EstadoPoliticaVoz(redeMovel: true), caracteres: 10);
  assert(plano.voz == VozDaFala.aparelho &&
      plano.limiteCaracteres == limiteFalaEconomico);
  assert(plano.economizou && plano.aviso.contains('economia'));

  plano = planejarFalaComPolitica(
      const EstadoPoliticaVoz(modoEssencial: true), caracteres: 10);
  assert(plano.voz == VozDaFala.aparelho &&
      plano.limiteCaracteres == limiteFalaEssencial &&
      plano.economizou);

  plano = planejarFalaComPolitica(
      const EstadoPoliticaVoz(bateria: 10, carregando: false), caracteres: 10);
  assert(plano.limiteCaracteres == limiteFalaEconomico && plano.economizou);
  plano = planejarFalaComPolitica(
      const EstadoPoliticaVoz(bateria: 10, carregando: true), caracteres: 10);
  assert(plano.limiteCaracteres == limiteFalaNormal);

  // 5. Voz neural baixada: sem aviso de nuvem, limites da economia valem.
  plano = planejarFalaComPolitica(
      const EstadoPoliticaVoz(vozNeuralOffline: true, redeMovel: true),
      caracteres: 10);
  assert(plano.voz == VozDaFala.neural && plano.rota == 'neural');
  assert(plano.limiteCaracteres == limiteFalaEconomico &&
      plano.avisoNuvem.isEmpty);
  plano = planejarFalaComPolitica(
      const EstadoPoliticaVoz(vozNeuralOffline: true, modoEssencial: true),
      caracteres: 10);
  assert(plano.voz == VozDaFala.neural &&
      plano.limiteCaracteres == limiteFalaEssencial &&
      plano.avisoNuvem.isEmpty);

  // 6. Preferência nuvem ou “sempre nuvem” mantém texto inteiro e aviso.
  plano = planejarFalaComPolitica(
      const EstadoPoliticaVoz(
          preferencia: 'nuvem',
          nuvemLigada: true,
          nuvemComChave: true,
          redeMovel: true),
      caracteres: 10);
  assert(plano.voz == VozDaFala.externa &&
      plano.limiteCaracteres == limiteFalaNormal);
  assert(plano.aviso.contains('sempre') &&
      plano.avisoNuvem == avisoNuvemTtsVoz &&
      !plano.economizou);

  plano = planejarFalaComPolitica(
      const EstadoPoliticaVoz(
          nuvemLigada: true,
          nuvemComChave: true,
          forcarNuvem: true,
          modoEssencial: true),
      caracteres: 10);
  assert(plano.voz == VozDaFala.externa &&
      plano.limiteCaracteres == limiteFalaNormal &&
      plano.aviso.contains('sempre') &&
      plano.avisoNuvem == avisoNuvemTtsVoz);

  // 7. Nuvem indisponível em economia cai para o aparelho e encurta.
  plano = planejarFalaComPolitica(
      const EstadoPoliticaVoz(
          preferencia: 'nuvem',
          nuvemLigada: true,
          nuvemComChave: true,
          redeDisponivel: false,
          redeMovel: true),
      caracteres: 10);
  assert(plano.voz == VozDaFala.aparelho &&
      plano.limiteCaracteres == limiteFalaEconomico &&
      plano.avisoNuvem.isEmpty &&
      plano.economizou);

  // 8. Sem voz possível: cala e explica na tela.
  plano = planejarFalaComPolitica(
      const EstadoPoliticaVoz(motorAparelhoPronto: false), caracteres: 10);
  assert(plano.voz == VozDaFala.nenhuma &&
      plano.limiteCaracteres == 0 &&
      !plano.falar &&
      plano.aviso.isNotEmpty &&
      plano.avisoNuvem.isEmpty);

  plano = planejarFalaComPolitica(
      const EstadoPoliticaVoz(
          preferencia: 'aparelho', motorAparelhoPronto: false),
      caracteres: 10);
  assert(plano.voz == VozDaFala.nenhuma && !plano.falar);
  assert(plano.avisoNuvem.isEmpty);

  plano = planejarFalaComPolitica(
      const EstadoPoliticaVoz(preferencia: 'x'), caracteres: 10);
  assert(plano.voz == VozDaFala.nenhuma &&
      !plano.falar &&
      plano.aviso.contains('desconhecida') &&
      plano.avisoNuvem.isEmpty);

  // 9. Preferência neural fica no aparelho, sem aviso de nuvem.
  plano = planejarFalaComPolitica(
      const EstadoPoliticaVoz(
          preferencia: 'neural',
          vozNeuralOffline: true,
          nuvemLigada: true,
          nuvemComChave: true),
      caracteres: 10);
  assert(plano.voz == VozDaFala.neural &&
      plano.limiteCaracteres == limiteFalaNormal &&
      plano.avisoNuvem.isEmpty);

  print('ok plano_fala_politica');
}
