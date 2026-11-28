import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/ativacao_sensibilidade.dart';
import 'package:jarvis_nova/core/calibracao_ativacao.dart';
import 'package:jarvis_nova/core/estado_voz.dart';
import 'package:jarvis_nova/core/hotword_portugues.dart';
import 'package:jarvis_nova/core/plano_fala.dart';

void main() {
  group('plano de fala', () {
    test('motor pronto fala pelo aparelho, sem economizar', () {
      final plano = planejarFala(const EstadoDaVoz(), caracteres: 120);
      expect(plano.voz, VozDaFala.aparelho);
      expect(plano.limiteCaracteres, limiteFalaNormal);
      expect(plano.aviso, isEmpty);
    });

    test('sem motor e sem voz externa explica em vez de ficar mudo', () {
      final plano = planejarFala(
          const EstadoDaVoz(motorPronto: false, motorErro: 'Motor não iniciou.'),
          caracteres: 40);
      expect(plano.falar, isFalse);
      expect(plano.aviso, contains('Motor não iniciou.'));
      expect(plano.aviso.toLowerCase(), contains('português'));
    });

    test('microfone aberto segura a fala (anti-eco)', () {
      final plano = planejarFala(const EstadoDaVoz(), caracteres: 40,
          microfoneAberto: true);
      expect(plano.falar, isFalse);
      expect(plano.aviso, contains('microfone'));
    });

    test('economia: rede móvel desliga a voz externa e encurta a fala', () {
      final plano = planejarFala(
          const EstadoDaVoz(externaPronta: true, redeMovel: true),
          caracteres: 900);
      expect(plano.voz, VozDaFala.aparelho);
      expect(plano.limiteCaracteres, limiteFalaEconomico);
      expect(plano.aviso, contains('rede móvel'));
    });

    test('bateria baixa carregando não é economia', () {
      final carregando = planejarFala(
          const EstadoDaVoz(externaPronta: true, bateria: 10, carregando: true),
          caracteres: 100);
      expect(carregando.voz, VozDaFala.externa);
      final solta = planejarFala(
          const EstadoDaVoz(externaPronta: true, bateria: 10, carregando: false),
          caracteres: 100);
      expect(solta.voz, VozDaFala.aparelho);
      expect(solta.aviso, contains('bateria'));
    });

    test('modo essencial é o mais curto de todos', () {
      final plano = planejarFala(
          const EstadoDaVoz(externaPronta: true, modoEssencial: true),
          caracteres: 900);
      expect(plano.limiteCaracteres, limiteFalaEssencial);
    });
  });

  group('recorte da fala', () {
    test('texto curto passa inteiro', () {
      final recorte = recortarParaFala('Tudo certo.', 100);
      expect(recorte.texto, 'Tudo certo.');
      expect(recorte.cortou, isFalse);
    });

    test('corta numa pausa e avisa com reticências', () {
      const texto = 'Primeira frase inteira. Segunda frase que já não cabe no '
          'limite escolhido para falar.';
      final recorte = recortarParaFala(texto, 40);
      expect(recorte.cortou, isTrue);
      // A pausa de frase é respeitada: corta no ponto, não no meio da palavra.
      expect(recorte.texto, 'Primeira frase inteira.');
      final semPausa = recortarParaFala('palavra palavra palavra palavra', 12);
      expect(semPausa.cortou, isTrue);
      expect(semPausa.texto.endsWith('…'), isTrue);
    });

    test('chave de cache é estável e diferente por texto', () {
      expect(chaveCacheFala('bom dia'), chaveCacheFala('bom dia'));
      expect(chaveCacheFala('bom dia'), isNot(chaveCacheFala('boa noite')));
      expect(chaveCacheFala('bom dia').length, 8);
    });
  });

  group('economia e rede', () {
    test('reconhece rede móvel e ignora Wi-Fi', () {
      expect(EstadoVoz.ehRedeMovel('4G'), isTrue);
      expect(EstadoVoz.ehRedeMovel('Rede móvel'), isTrue);
      expect(EstadoVoz.ehRedeMovel('LTE'), isTrue);
      expect(EstadoVoz.ehRedeMovel('Wi-Fi'), isFalse);
      expect(EstadoVoz.ehRedeMovel(''), isFalse);
    });
  });

  group('calibração da ativação', () {
    test('três acertos mantêm a sensibilidade', () {
      final calibracao = CalibracaoAtivacao(sensibilidade: 75);
      for (var i = 0; i < 3; i++) {
        expect(calibracao.registrar(detectado: true), isTrue);
      }
      expect(calibracao.concluida, isTrue);
      expect(calibracao.sugerida, 75);
      expect(calibracao.mudaAlgo, isFalse);
    });

    test('nenhum acerto sobe dois degraus, com explicação', () {
      final calibracao = CalibracaoAtivacao(sensibilidade: 75);
      for (var i = 0; i < 3; i++) {
        calibracao.registrar(detectado: false);
      }
      expect(calibracao.sugerida, 85);
      expect(calibracao.explicacao, contains('85'));
    });

    test('no teto sem acerto, a explicação aponta microfone e pronúncia', () {
      final calibracao = CalibracaoAtivacao(
          sensibilidade: AtivacaoSensibilidade.maxima);
      for (var i = 0; i < 3; i++) {
        calibracao.registrar(detectado: false);
      }
      expect(calibracao.explicacao, contains('microfone'));
      expect(calibracao.mudaAlgo, isFalse);
    });

    test('não conta tentativa depois de concluída', () {
      final calibracao = CalibracaoAtivacao(sensibilidade: 75);
      for (var i = 0; i < 3; i++) {
        calibracao.registrar(detectado: true);
      }
      expect(calibracao.registrar(detectado: false), isFalse);
      expect(calibracao.acertos, 3);
    });
  });

  group('palavra de ativação em português', () {
    test('nome amigável entende a frase com acento', () {
      expect(HotwordPortugues.nomeAmigavel('▁O LA ▁JA R VI S'), 'Olá Jarvis');
      expect(HotwordPortugues.nomeAmigavel('Olá Jarvis'), 'Olá Jarvis');
      expect(HotwordPortugues.nomeAmigavel('Alô Jarvis'), 'Alô Jarvis');
      expect(HotwordPortugues.nomeAmigavel('▁E I ▁JA R VI S'), 'Ei Jarvis');
    });

    test('sem acento não estraga o nome que já casava', () {
      expect(HotwordPortugues.semAcento('Olá'), 'Ola');
      expect(HotwordPortugues.nomeAmigavel('Jarvis'), 'Jarvis');
    });

    test('texto que não é da tabela volta como veio, sem invenção', () {
      expect(HotwordPortugues.nomeAmigavel('xyz'), 'xyz');
    });
  });
}
