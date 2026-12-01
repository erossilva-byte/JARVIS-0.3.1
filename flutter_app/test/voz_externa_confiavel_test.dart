import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/diagnostico_voz.dart';
import 'package:jarvis_nova/core/plano_fala.dart';
import 'package:jarvis_nova/services/fala_jarvis.dart';
import 'package:jarvis_nova/services/voz_externa_service.dart';
import 'package:jarvis_nova/services/voz_jarvis.dart';

/// Cobre o que a 2.3.0 mudou na confiabilidade da voz externa:
/// nova tentativa a cada resposta, recusa do serviço sem repetir a nuvem frase
/// a frase, e o diário que a tela de diagnóstico mostra.

class _ServicoFalso extends VozExternaService {
  _ServicoFalso({this.resposta});
  ResultadoVozExterna? resposta;
  int chamadas = 0;

  @override
  Future<ResultadoVozExterna> gerar(String texto,
      {Persona persona = personaPadrao}) async {
    chamadas++;
    return resposta ?? const ResultadoVozExterna(erro: 'sem resposta no teste');
  }

  @override
  Future<bool> tocar(Uint8List audio) async => true;

  @override
  Future<bool> tocarEAguardar(Uint8List audio) async => true;
}

class _LocalFalso extends VozJarvis {
  int pedidos = 0;

  @override
  Future<bool> falar(String texto, {Persona persona = personaPadrao}) async {
    pedidos++;
    return true;
  }

  @override
  Future<bool> falarEmFila(String texto,
      {Persona persona = personaPadrao}) async {
    pedidos++;
    return true;
  }
}

final _audio =
    ResultadoVozExterna(audio: Uint8List.fromList([1, 2, 3]), status: 200);

FalaJarvis _criar(VozExternaService externa, {_LocalFalso? local}) =>
    FalaJarvis(
      local: local ?? _LocalFalso(),
      externa: externa,
      externaPronta: () => true,
      estado: () => const EstadoDaVoz(),
      microfoneAberto: () => false,
    );

void main() {
  setUp(DiarioDaVoz.limparParaTeste);

  test('o diário registra a voz e o motivo da troca', () async {
    final fala = _criar(_ServicoFalso(resposta: _audio));
    await fala.falar('Bom dia.');
    expect(DiarioDaVoz.ultimo.vozDaUltimaResposta, VozDaFala.externa);
    expect(DiarioDaVoz.ultimo.motivoDaUltimaTroca, isEmpty);

    final recusa = _criar(_ServicoFalso(
        resposta: const ResultadoVozExterna(
            erro: 'A chave foi recusada.', status: 401)));
    await recusa.falar('Bom dia.');
    expect(DiarioDaVoz.ultimo.vozDaUltimaResposta, VozDaFala.aparelho);
    expect(DiarioDaVoz.ultimo.motivoDaUltimaTroca, contains('recusada'));
  });

  test('comecarResposta libera a nuvem sem interromper a fala', () async {
    final externa = _ServicoFalso(
        resposta: const ResultadoVozExterna(erro: 'Cota acabou.', status: 402));
    final fala = _criar(externa);

    await fala.falarEmFluxo('Primeira frase.');
    expect(externa.chamadas, 1);

    // Mesma resposta: não insiste na nuvem.
    await fala.falarEmFluxo('Segunda frase.');
    expect(externa.chamadas, 1, reason: 'insistiu na nuvem na mesma resposta');

    // Resposta nova: tenta de novo, sem precisar reiniciar o app.
    externa.resposta = _audio;
    fala.comecarResposta();
    expect(await fala.falar('Resposta nova.'), isTrue);
    expect(externa.chamadas, 2);
    expect(fala.ultimaVoz, VozDaFala.externa);
  });

  test('422 é recusa definitiva da resposta, não de todas as respostas',
      () async {
    final externa = _ServicoFalso(
        resposta: const ResultadoVozExterna(
            erro: 'O Fish Audio recusou o pedido (422).', status: 422));
    final local = _LocalFalso();
    final fala = _criar(externa, local: local);

    await fala.falarEmFluxo('Primeira frase.');
    await fala.falarEmFluxo('Segunda frase.');
    expect(externa.chamadas, 1);
    expect(local.pedidos, 2);

    fala.comecarResposta();
    await fala.falarEmFluxo('Terceira frase.');
    expect(externa.chamadas, 2);
  });
}
