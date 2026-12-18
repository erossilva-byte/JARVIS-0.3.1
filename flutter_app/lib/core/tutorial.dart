/// Conteúdo da aba Tutorial — texto puro, sem Flutter.
///
/// Fica fora dos widgets para o contrato poder conferir uma coisa só: que o
/// tutorial não promete chave nem permissão que o app não tem. Cada link tem o
/// `id` do provedor de verdade (`aiProviders`) e cada permissão tem o nome
/// Android que precisa existir no manifesto gerado.
library;
import 'texto_vivo.dart';

/// Onde pegar a chave de cada provedor de IA.
class LinkDeChave {
  const LinkDeChave({
    required this.id,
    required this.provedor,
    required this.uso,
    required this.url,
    this.semChave = false,
  });

  /// Mesmo `id` de `AiProvider` em `provider_service.dart`.
  final String id;
  final String provedor;
  final String uso;
  final String url;

  /// Provedor que funciona sem cadastro (Zero-Key).
  final bool semChave;
}

const linksDeChave = <LinkDeChave>[
  LinkDeChave(
    id: 'groq',
    provedor: 'Groq',
    uso: 'Principal. Resposta rápida e faixa grátis generosa; é o primeiro da '
        'fila em toda conversa.',
    url: 'https://console.groq.com/keys',
  ),
  LinkDeChave(
    id: 'openrouter',
    provedor: 'OpenRouter',
    uso: 'Reserva. Tem modelos com sufixo :free e é onde roda o DeepSeek.',
    url: 'https://openrouter.ai/keys',
  ),
  LinkDeChave(
    id: 'cerebras',
    provedor: 'Cerebras',
    uso: 'Reserva muito rápida, com faixa grátis para uso pessoal.',
    url: 'https://cloud.cerebras.ai/',
  ),
  LinkDeChave(
    id: 'mistral',
    provedor: 'Mistral',
    uso: 'Reserva com modelos leves e plano de experimentação.',
    url: 'https://console.mistral.ai/api-keys',
  ),
  LinkDeChave(
    id: 'gemini',
    provedor: 'Gemini (Google AI Studio)',
    uso: 'Reserva com visão de imagem e chave grátis no AI Studio.',
    url: 'https://aistudio.google.com/app/apikey',
  ),
  LinkDeChave(
    id: 'zerokey',
    provedor: 'Zero-Key · Pollinations',
    uso: 'Não usa chave: entra só quando você liga o Zero-Key e é o último da '
        'fila, para o app não ficar sem resposta.',
    url: 'https://pollinations.ai',
    semChave: true,
  ),
];

/// Instrução única de onde a chave é colada — repetida em cada linha seria
/// ruído.
const ondeColarAChave = 'Depois de copiar a chave, cole em IA Core › '
    'Provedores de IA, toque em “Testar conexão” e escolha o modelo. A chave '
    'fica no cofre do aparelho e nunca volta inteira para a tela.';

/// O que o app pede ao Android, por quê e o que deixa de funcionar sem isso.
class PermissaoDoApp {
  const PermissaoDoApp({
    required this.chave,
    required this.nome,
    required this.porque,
    required this.semEla,
    this.permissaoAndroid = '',
    this.recurso = '',
    this.especial = false,
  });

  /// Identificador curto para o `ValueKey` do botão.
  final String chave;
  final String nome;

  /// Para que o JARVIS usa.
  final String porque;

  /// O que não funciona quando falta.
  final String semEla;

  /// Permissão do manifesto, quando é uma permissão comum.
  final String permissaoAndroid;

  /// Recurso aceito por `AparelhoService.pedirPermissao` — quando existe, o
  /// tutorial consegue pedir na hora.
  final String recurso;

  /// Acesso especial (tela própria nos Ajustes, não é popup).
  final bool especial;
}

List<PermissaoDoApp> get permissoesDoApp => <PermissaoDoApp>[
  PermissaoDoApp(
    chave: 'microfone',
    nome: 'Microfone',
    porque: 'Ouvir a palavra de ativação e o comando que vem depois dela.',
    semEla: comPersona('Sem ela o JARVIS não escuta nem responde por voz.'),
    permissaoAndroid: 'android.permission.RECORD_AUDIO',
    recurso: 'microfone',
  ),
  PermissaoDoApp(
    chave: 'contatos',
    nome: 'Contatos',
    porque: 'Achar o número de quem você chama pelo nome e exportar a agenda '
        'quando você pedir.',
    semEla: 'Sem ela não busca contato, não liga nem manda mensagem pelo nome.',
    permissaoAndroid: 'android.permission.READ_CONTACTS',
    recurso: 'contatos',
  ),
  PermissaoDoApp(
    chave: 'camera',
    nome: 'Câmera',
    porque: 'Ler documento, apontar para uma peça ou para uma tela.',
    semEla: 'Sem ela a visão e o OCR pela câmera não abrem.',
    permissaoAndroid: 'android.permission.CAMERA',
  ),
  PermissaoDoApp(
    chave: 'fotos',
    nome: 'Fotos e vídeos',
    porque: 'Analisar uma imagem ou um vídeo que você escolher.',
    semEla: comPersona('Sem ela o JARVIS só enxerga o que vier da câmera.'),
    permissaoAndroid: 'android.permission.READ_MEDIA_IMAGES',
  ),
  PermissaoDoApp(
    chave: 'localizacao',
    nome: 'Localização',
    porque: 'Clima da sua cidade e rota a partir de onde você está.',
    semEla: 'Sem ela o clima e a rota ficam sem ponto de partida.',
    permissaoAndroid: 'android.permission.ACCESS_FINE_LOCATION',
    recurso: 'localizacao',
  ),
  PermissaoDoApp(
    chave: 'avisos',
    nome: 'Notificações do app',
    porque: 'Mostrar o aviso do serviço de voz em primeiro plano.',
    semEla: 'Sem ela o Android pode encerrar a escuta em segundo plano.',
    permissaoAndroid: 'android.permission.POST_NOTIFICATIONS',
  ),
  PermissaoDoApp(
    chave: 'barra',
    nome: 'Acesso às notificações',
    porque: 'Ler e responder mensagens direto na barra, sem abrir o app.',
    semEla: 'Sem esse acesso não existe leitura de mensagens nem resposta '
        'rápida.',
    especial: true,
  ),
  PermissaoDoApp(
    chave: 'acessibilidade',
    nome: 'Acessibilidade',
    porque: 'Tocar em “enviar” quando o app de mensagens não oferece resposta '
        'pela notificação.',
    semEla: comPersona('Sem ela o JARVIS deixa o texto pronto e pede um toque seu.'),
    especial: true,
  ),
  PermissaoDoApp(
    chave: 'alarme',
    nome: 'Alarme',
    porque: 'Criar o alarme de verdade no relógio do aparelho.',
    semEla: 'Sem ela o alarme não é criado — o pedido é recusado pelo Android.',
    permissaoAndroid: 'com.android.alarm.permission.SET_ALARM',
  ),
  PermissaoDoApp(
    chave: 'instalar',
    nome: 'Instalar atualização',
    porque: 'Aceitar o APK novo quando você manda atualizar.',
    semEla: 'Sem ela a atualização baixa, mas o instalador não abre.',
    permissaoAndroid: 'android.permission.REQUEST_INSTALL_PACKAGES',
  ),
  PermissaoDoApp(
    chave: 'sobrepor',
    nome: 'Sobrepor outros apps',
    porque: 'Manter o núcleo flutuante por cima do que você estiver usando.',
    semEla: comPersona('Sem ela o núcleo flutuante não aparece fora do JARVIS.'),
    permissaoAndroid: 'android.permission.SYSTEM_ALERT_WINDOW',
  ),
  PermissaoDoApp(
    chave: 'biometria',
    nome: 'Biometria',
    porque: 'Destravar o app com a digital ou o rosto, em vez do PIN.',
    semEla: 'Sem ela o bloqueio continua funcionando só com PIN.',
    permissaoAndroid: 'android.permission.USE_BIOMETRIC',
  ),
];

/// O que o app **não** pede, de propósito. Sem isso o tutorial viraria uma
/// lista de permissões que não existem e a pessoa ficaria procurando um popup
/// que nunca aparece.
List<String> get limitesDeAcao => <String>[
  comPersona('Ligar: o JARVIS abre o discador com o número pronto. O toque em ligar é ' 'seu — o app não pede permissão de telefone.'),
  comPersona('SMS: a mensagem fica pronta no app escolhido. Nada é enviado por SMS pelo ' 'JARVIS e o app não pede permissão de SMS.'),
  'Mensagem em outros apps: primeiro pela resposta da notificação, depois pela '
      'acessibilidade e, se nenhum dos dois existir, o texto fica pronto para '
      'você tocar em enviar.',
  'Nada de senha, banco ou pagamento por voz: essas ações ficam fora do app.',
];

/// Uma linha de exemplo para a pessoa saber como falar — o tutorial precisa
/// mostrar o que pedir, não só listar telas.
const exemplosDeFala = <String>[
  '“Jarvis, mande mensagem para o Ricardo falando que chego às 19h.”',
  '“Jarvis, trace a rota para a rua Augusta 900.”',
  '“Jarvis, pause a música.” / “próxima faixa” / “toque Legião Urbana”.',
  '“Jarvis, ligue para a Ana.”',
  '“Jarvis, que horas são?” / “crie um alarme para 6h30”.',
  '“Jarvis, o que é um contator?” / “monte uma partida direta com selo”.',
];
