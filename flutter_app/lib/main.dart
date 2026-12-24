import 'package:material_ui/material_ui.dart';
import 'core/persona.dart';
import 'home_screen.dart';
import 'services/abrir_tela.dart';
import 'services/bloqueio_gate.dart';
import 'services/discreicao_store.dart';
import 'services/persona_service.dart';
import 'services/ponte_ia_fundo.dart';
import 'services/modo_tatico_store.dart';
import 'services/pilula_service.dart';
import 'services/briefing_ao_abrir.dart';
import 'services/planos_ao_abrir.dart';
import 'services/rotinas_ao_abrir.dart';
import 'services/acoes_da_pilula_service.dart';
import 'services/voz_externa_service.dart';
import 'ui_common.dart';

export 'catalog.dart';
export 'ui_common.dart' show jarvisKwsController, cyan, bg, panel, muted;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Perguntas ouvidas com o app fora da tela são respondidas pelo provedor
  // configurado, sem abrir a conversa.
  PonteIaFundo.ligar();
  // Decide uma vez se as respostas usam o Fish Audio; a conversa não consulta
  // o cofre a cada frase.
  await VozExternaConfig.carregar();
  // Persona escolhida por último: JARVIS ou ULTRON, sem apagar a conversa.
  await PersonaService.carregarAtiva();
  // Discrição antes da primeira fala e da pílula: voz muda e pílula cinza.
  await DiscreicaoStore().carregar();
  // Modo tático antes de qualquer tela pedida por voz.
  await ModoTaticoStore().carregar();
  // Pílula do topo: botões, gestos e o toque de modo, num ouvinte só.
  AcoesDaPilulaService.ligar();
  // Pílula do topo: sobe com a persona em vigor e se atualiza sozinha.
  await PilulaService.iniciarPadrao();
  // Rotinas: o alarme toca com o app fechado; aqui os passos que venceram
  // nesse meio-tempo rodam e o próximo toque é reprogramado.
  RotinasAoAbrir.iniciar();
  // Briefing (Fase 5): coleta e-mail, agenda, tarefas, notícias e clima ao
  // abrir, respeita horário/silêncio/discrição e não segura a abertura.
  BriefingAoAbrir.iniciar();
  // Bloco 7C: planos persistentes em curso continuam do passo pendente ao
  // abrir; espera de permissão fica parada; aviso só em resultado, bloqueio ou
  // decisão.
  PlanosAoAbrir.iniciar();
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
  // A persona também vale para a fala do segundo plano.
  await PersonaService.carregarAtiva();
  // Sem esta leitura o motor sem tela falaria com o modo discrição ligado.
  await DiscreicaoStore().carregar();
  PonteIaFundo.ligar();
}

class JarvisApp extends StatelessWidget {
  const JarvisApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
      debugShowCheckedModeBanner: false,
      // Navegador único: uma tela pedida por voz abre por cima de qualquer
      // outra, inclusive quando o pedido chega do serviço de segundo plano.
      navigatorKey: AbrirTela.navegador,
      // Título do app segue a persona em vigor (Fase 5.3).
      title: PersonaAtiva.textos.nomeApp,
      theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: bg,
          colorScheme: ColorScheme.fromSeed(
              seedColor: cyan, brightness: Brightness.dark),
          useMaterial3: true),
      home: const BloqueioGate(child: LegacyHomeScreen()));
}
