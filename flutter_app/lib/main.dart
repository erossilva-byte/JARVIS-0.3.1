import 'package:material_ui/material_ui.dart';
import 'core/identidade_do_assistente.dart';
import 'core/persona.dart';
import 'home_screen.dart';
import 'services/abrir_tela.dart';
import 'services/autopilot_store.dart';
import 'services/bloqueio_gate.dart';
import 'services/hud_service.dart';
import 'services/ilha_service.dart';
import 'services/ponte_ia_fundo.dart';
import 'services/persona_store.dart';
import 'services/rotinas_ao_abrir.dart';
import 'services/ultron_cena.dart';
import 'services/voz_externa_service.dart';
import 'services/voz_neural_service.dart';
import 'tema.dart';

export 'catalog.dart';
export 'ui_common.dart'
    show jarvisKwsController, jarvisPalmaController, cyan, bg, panel, muted;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Perguntas ouvidas com o app fora da tela são respondidas pelo provedor
  // configurado, sem abrir a conversa.
  PonteIaFundo.ligar();
  // Decide uma vez se as respostas usam o Fish Audio; a conversa não consulta
  // o cofre a cada frase.
  await VozExternaConfig.carregar();
  // Voz neural baixada no aparelho: reserva offline antes do TTS do Android.
  await VozNeuralConfig.carregar();
  // Persona ativa (JARVIS ou ULTRON): escolhe o prompt, o ID de voz e o timbre
  // local. Lida uma vez; a troca na tela atualiza o mesmo ponto.
  await PersonaAtual.carregar();
  // Nível do Autopilot: decide se o toque na tela sai sem "sim". Lido uma vez;
  // a tela de Acessibilidade atualiza o mesmo ponto.
  await AutopilotConfig.carregar();
  // HUD: o Android chama de volta as ações que dependem do app (calar, ler a
  // tela, música) e a pílula volta na tela se estava ligada.
  HudControle.registrarAcoes(HudAcoes());
  await HudConfig.carregar();
  if (HudConfig.ativo) {
    try {
      await HudControle.mostrar(config: HudConfig.config);
    } catch (_) {
      // Sem a ponte Android a pílula não existe; o app abre normalmente.
    }
  }
  // Ilha dinâmica: liga de volta se estava ligada, com a personalização salva.
  await IlhaConfigStore.carregar();
  if (IlhaConfigStore.ativo) {
    try {
      await IlhaControle.mostrar(config: IlhaConfigStore.config);
    } catch (_) {
      // Sem a ponte Android a ilha não existe; o app abre normalmente.
    }
  }
  // Rotinas: o alarme toca com o app fechado; aqui os passos que venceram
  // nesse meio-tempo rodam e o próximo toque é reprogramado.
  RotinasAoAbrir.iniciar();
  runApp(const JarvisApp());
}

/// Entrada do **motor sem tela** do serviço de palavra de ativação.
///
/// Com o app encerrado, o Android derruba o motor do Flutter e não há quem
/// responda as perguntas livres. `JarvisPonteIa.kt` sobe então um motor só do
/// serviço com esta entrada: ela liga a mesma ponte de IA (mesmos provedores,
/// mesmas chaves, mesma personalidade) sem abrir tela nenhuma, e carrega a voz
/// externa para o Fish Audio também falar no segundo plano. O motor é desligado
/// depois de três minutos ocioso.
@pragma('vm:entry-point')
Future<void> mainFundo() async {
  WidgetsFlutterBinding.ensureInitialized();
  // A mesma decisão da tela: só tenta a rede com a voz ligada e a chave no cofre.
  await VozExternaConfig.carregar();
  await VozNeuralConfig.carregar();
  // O segundo plano respeita a persona ativa, inclusive na voz.
  await PersonaAtual.carregar();
  // A ilha dinâmica também sobe no motor sem tela, para aparecer com o app fechado.
  await IlhaConfigStore.carregar();
  if (IlhaConfigStore.ativo) {
    try {
      await IlhaControle.mostrar(config: IlhaConfigStore.config);
    } catch (_) {
      // Sem a ponte Android a ilha não existe; o segundo plano segue igual.
    }
  }
  // O Autopilot do segundo plano é o mesmo da tela, lido na mesma preferência.
  await AutopilotConfig.carregar();
  PonteIaFundo.ligar();
}

class JarvisApp extends StatelessWidget {
  const JarvisApp({super.key});

  /// O tema muda com a persona sem reiniciar: a raiz escuta a troca.
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Persona>(
        valueListenable: PersonaAtual.mudancas,
        builder: (_, persona, __) {
          return MaterialApp(
              debugShowCheckedModeBanner: false,
              // Navegador único: uma tela pedida por voz abre por cima de
              // qualquer outra, inclusive quando o pedido chega do serviço de
              // segundo plano.
              navigatorKey: AbrirTela.navegador,
              // Os glitches do ULTRON aparecem em qualquer tela do app.
              navigatorObservers: [ultronGlitch.observador],
              builder: (context, child) => UltronGlitchGlobal(
                  child: child ?? const SizedBox.shrink()),
              title: nomeCompletoDoAssistente(persona),
              theme: temaDoApp(persona),
              home: const BloqueioGate(child: LegacyHomeScreen()));
        },
      );
}
