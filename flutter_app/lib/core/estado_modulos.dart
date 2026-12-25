/// Situação real de cada módulo do catálogo — texto puro, sem Flutter.
///
/// O catálogo listava 25 módulos e a tela de 24 deles mostrava o mesmo aviso
/// âmbar de auditoria, inclusive nos que já tinham tela pronta. Isso
/// confundia duas coisas diferentes: “não existe” e “existe e abre”. Aqui cada
/// módulo tem um estado e uma frase própria, e o motivo de ausência diz o que
/// falta de verdade — sem prometer ponte que não foi compilada.
library;

/// O que a pessoa encontra ao abrir o módulo.
enum EstadoModulo {
  /// Tem tela funcionando neste APK.
  pronto,

  /// Parte funciona e parte depende de algo declarado no detalhe.
  parcial,

  /// Não existe neste APK; o detalhe diz exatamente o que falta.
  ausente,
}

/// Tela que o módulo abre, quando abre alguma.
///
/// Fica em enum (e não em Widget) para o contrato poder ser testado sem
/// aparelho e para [pages.dart] decidir a rota.
enum TelaModulo {
  nenhuma,
  provedores,
  hermes,
  agentes,
  modelosLocais,
  casaInteligente,
  habilidades,
  palco,
  kws,
  visao,
  arquivos,
  cadesimu,
  projetoPorPrompt,
  timbre,
  vozExterna,
  gestos,
  tarefas,
  seguranca,
  android,
  segundoPlano,
  atualizacoes,
  programacao,
  avatar,
  pareamento,
  controlePc,
  backup,
}

class SituacaoModulo {
  const SituacaoModulo({
    required this.nome,
    required this.estado,
    required this.titulo,
    required this.detalhe,
    this.tela = TelaModulo.nenhuma,
    this.onde = '',
  });

  /// Nome igual ao do catálogo — é a chave da tabela.
  final String nome;
  final EstadoModulo estado;

  /// Frase curta do cartão de estado.
  final String titulo;

  /// O que funciona, o que não funciona e por quê.
  final String detalhe;

  /// Tela aberta pelo botão principal; [TelaModulo.nenhuma] quando não há.
  final TelaModulo tela;

  /// Onde a tela mora, quando ela existe fora deste módulo (gaveta, outra aba).
  final String onde;
}

/// Rótulo curto do estado, para o cartão.
String rotuloEstado(EstadoModulo estado) {
  switch (estado) {
    case EstadoModulo.pronto:
      return 'Funciona neste aparelho';
    case EstadoModulo.parcial:
      return 'Funciona em parte';
    case EstadoModulo.ausente:
      return 'Não existe neste APK';
  }
}

/// A tabela dos 26 módulos do catálogo, na mesma ordem de `catalog.dart`.
const situacoesModulos = <SituacaoModulo>[
  SituacaoModulo(
    nome: 'Hermes Agent',
    estado: EstadoModulo.pronto,
    titulo: 'Plano local e execução pelo provedor',
    detalhe:
        'O Hermes escolhe o agente do domínio, decompõe o pedido em passos '
        'e mostra o plano antes de executar. A execução usa o provedor de IA que '
        'você configurou; sem chave, o plano aparece e a tela diz que falta a '
        'chave, em vez de fingir que respondeu.',
    tela: TelaModulo.hermes,
  ),
  SituacaoModulo(
    nome: 'Provedores de IA',
    estado: EstadoModulo.pronto,
    titulo: 'Chaves no cofre do aparelho',
    detalhe: 'Cadastro, teste e remoção de chave, com escolha de modelo por '
        'provedor. A chave fica no armazenamento seguro e nunca volta para a '
        'tela.',
    tela: TelaModulo.provedores,
  ),
  SituacaoModulo(
    nome: 'Modelos locais',
    estado: EstadoModulo.pronto,
    titulo: 'Importação e execução offline de GGUF',
    detalhe:
        'Importa ou baixa modelos GGUF e roda a inferência no aparelho com '
        'llama.cpp (quando o suporte nativo estiver disponível). A tela lista, '
        'importa, baixa e apaga modelos. Modelos grandes exigem memória e '
        'podem não rodar em aparelhos fracos.',
    tela: TelaModulo.modelosLocais,
  ),
  SituacaoModulo(
    nome: 'Agentes especializados',
    estado: EstadoModulo.pronto,
    titulo: '12 agentes com roteamento por domínio',
    detalhe: 'Cada pedido cai no agente do domínio — eletrônica, engenharia, '
        'arquivos, memória, visão, dispositivo e os demais. A tela lista os '
        'domínios e mostra para onde o texto que você digitar vai.',
    tela: TelaModulo.agentes,
  ),
  SituacaoModulo(
    nome: 'Memória semântica',
    estado: EstadoModulo.pronto,
    titulo: 'Notas e busca no aparelho',
    detalhe: 'A memória grava notas locais e a busca recupera por assunto. A '
        'tela fica na gaveta, em Memória.',
    onde: 'Gaveta → Memória',
  ),
  SituacaoModulo(
    nome: 'Obsidian',
    estado: EstadoModulo.parcial,
    titulo: 'Cofre lido e gravado; sincronização tem tela própria',
    detalhe:
        'Ler e gravar o cofre do Obsidian funciona pela pasta escolhida. A '
        'sincronização automática, os conflitos e os backups de conflito ficam '
        'na gaveta, em Memória → Sincronização e Conflitos.',
    onde: 'Gaveta → Memória → Sincronização',
  ),
  SituacaoModulo(
    nome: 'Habilidades em Markdown',
    estado: EstadoModulo.pronto,
    titulo: 'Skills/*.md carregadas do aparelho',
    detalhe:
        'Os procedimentos em Markdown são lidos da pasta do app e entram no '
        'pedido quando casam com a pergunta.',
    tela: TelaModulo.habilidades,
  ),
  SituacaoModulo(
    nome: 'Modo palco',
    estado: EstadoModulo.parcial,
    titulo: 'Imagem, capa de vídeo e notícia na tela',
    detalhe: 'Pesquisa em três fontes públicas sem chave — Wikimedia '
        'Commons (imagens), Google Notícias (RSS) e Dailymotion (vídeos) — e '
        'mostra o resultado no palco. A imagem e a capa do vídeo aparecem '
        'inteiras; o vídeo e a matéria abrem no navegador, porque este APK não '
        'tem player nem leitor embutido. Sem internet, a tela diz o motivo em '
        'vez de inventar resultado.',
    tela: TelaModulo.palco,
  ),
  SituacaoModulo(
    nome: 'Voz e KWS',
    estado: EstadoModulo.pronto,
    titulo: 'Fala, timbre e palavra de ativação',
    detalhe: 'A voz fala no aparelho, o timbre tem quatro perfis, a palavra '
        'de ativação aceita frases em português e existe a voz externa por ID. O '
        'detector acústico continua sendo um modelo inglês: isso está escrito na '
        'tela.',
    tela: TelaModulo.kws,
  ),
  SituacaoModulo(
    nome: 'Visão e OCR',
    estado: EstadoModulo.pronto,
    titulo: 'Câmera, imagem e texto na tela',
    detalhe: 'A câmera e a imagem escolhida são analisadas com o seu '
        'consentimento; o OCR roda sobre o quadro enviado.',
    tela: TelaModulo.visao,
  ),
  SituacaoModulo(
    nome: 'Arquivos',
    estado: EstadoModulo.pronto,
    titulo: 'Pasta isolada do app',
    detalhe: 'Criar, ler e converter arquivos de texto dentro da pasta do app. '
        'Nada é executado: arquivo é dado, não programa.',
    tela: TelaModulo.arquivos,
  ),
  SituacaoModulo(
    nome: 'Programação (sem execução)',
    estado: EstadoModulo.parcial,
    titulo: 'Assistência de código; execução local e remota',
    detalhe:
        'Criar, analisar, modificar e explicar código, com área de código e '
        'prompt de pedido pronto. A execução pode ser local (Python, Node, GCC, '
        'Bash, Perl, quando instalados no aparelho) ou remota (serviço '
        'público). Não há sandbox completo nem terminal neste APK, e a resposta '
        'do provedor de IA não é verificada localmente.',
    tela: TelaModulo.programacao,
  ),
  SituacaoModulo(
    nome: 'CADeSIMU e elétrica',
    estado: EstadoModulo.pronto,
    titulo: 'Importar, simular e criar por prompt',
    detalhe: 'O importador lê o .cad em somente leitura, o simulador calcula '
        'tensão e corrente dos esquemas montados e o projetista monta um circuito '
        'a partir do seu texto. O .cad nativo do CADeSIMU continua não sendo '
        'gerado: é formato proprietário.',
    tela: TelaModulo.cadesimu,
  ),
  SituacaoModulo(
    nome: 'Avatar 3D',
    estado: EstadoModulo.parcial,
    titulo: 'Busto 3D desenhado no aparelho',
    detalhe: 'A tela gira um busto em 3D por projeção própria, com luz, olhos, '
        'boca e reator que mudam por estado. A boca também reage à amplitude '
        'do microfone em tempo real. Não há modelo importado nem motor 3D de '
        'terceiros.',
    tela: TelaModulo.avatar,
  ),
  SituacaoModulo(
    nome: 'Perfis de timbre',
    estado: EstadoModulo.pronto,
    titulo: 'Grave, natural, ágil e rápida',
    detalhe:
        'Quatro perfis de tom e ritmo da voz do aparelho, gravados e valendo '
        'também com o app fechado.',
    tela: TelaModulo.timbre,
  ),
  SituacaoModulo(
    nome: 'Gestos e modo noturno',
    estado: EstadoModulo.pronto,
    titulo: 'Virar para calar e voz baixa',
    detalhe:
        'Virar o celular cala a fala e o modo noturno baixa o volume da voz '
        'sem silenciar o assistente.',
    tela: TelaModulo.gestos,
  ),
  SituacaoModulo(
    nome: 'Pessoas e contexto',
    estado: EstadoModulo.pronto,
    titulo: 'Fichas de pessoas no aparelho',
    detalhe: 'Fichas com nome, tratamento e contexto, guardadas localmente e '
        'usadas na conversa. A tela fica na gaveta, em Pessoas.',
    onde: 'Gaveta → Pessoas',
  ),
  SituacaoModulo(
    nome: 'Tarefas e rotinas',
    estado: EstadoModulo.pronto,
    titulo: 'Tarefas que sobrevivem ao fechamento',
    detalhe: 'Tarefas com prazo, lembrete na agenda do aparelho e rotinas '
        'guardadas no aparelho.',
    tela: TelaModulo.tarefas,
  ),
  SituacaoModulo(
    nome: 'Segurança e privacidade',
    estado: EstadoModulo.pronto,
    titulo: 'Bloqueio, PIN e biometria',
    detalhe:
        'Tela de bloqueio com PIN, biometria do aparelho e modos que exigem '
        'mais de um fator. O PIN não é guardado em texto puro.',
    tela: TelaModulo.seguranca,
  ),
  SituacaoModulo(
    nome: 'Android e dispositivos',
    estado: EstadoModulo.pronto,
    titulo: 'Comandos, aparelho e acessibilidade',
    detalhe: 'Comandos do Android, central do aparelho, leitura de tela por '
        'acessibilidade, música, mensagem, ligação e núcleo flutuante por voz, e '
        'voz com o app fechado.',
    tela: TelaModulo.android,
  ),
  SituacaoModulo(
    nome: 'Pareamento Windows',
    estado: EstadoModulo.pronto,
    titulo: 'Canal HTTPS, código de 6 dígitos e descoberta na rede',
    detalhe: 'O celular abre um canal só na rede local com certificado próprio '
        '(HTTPS) e mostra um código de 6 dígitos; o PC prova que sabe o código, '
        'confere a impressão do certificado e recebe um token para ler o status '
        'e uma credencial de controle, que pode ser revogada. Enquanto o '
        'pareamento está aberto, o celular se anuncia na rede e o PC preenche o '
        'endereço sozinho. As duas telas mostram o mesmo código curto de canal. '
        'Não há autoridade certificadora: a confiança é o pareamento e a '
        'conferência do código.',
    tela: TelaModulo.pareamento,
  ),
  SituacaoModulo(
    nome: 'Controle do Windows',
    estado: EstadoModulo.pronto,
    titulo: 'Ações da lista fechada, com confirmação no PC',
    detalhe: 'O celular pede mídia, volume, abrir um dos programas conhecidos, '
        'bloquear a tela, dormir ou desligar — só isso. Cada pedido vale uma vez '
        'e vence em 60 s; dormir e desligar só acontecem depois que alguém aceita '
        'na tela do computador. Sem pareamento a tela explica o que falta, em vez '
        'de fingir que controla o PC.',
    tela: TelaModulo.controlePc,
  ),
  SituacaoModulo(
    nome: 'ESP32 e Home Assistant',
    estado: EstadoModulo.pronto,
    titulo: 'Cliente HTTP e MQTT para Home Assistant e ESP32',
    detalhe: 'Configuração por URL e token do Home Assistant, com ligar, '
        'desligar, status, listagem e descoberta automática por voz. ESP32 '
        'direto por HTTP simples e MQTT para descoberta e comandos.',
    tela: TelaModulo.casaInteligente,
  ),
  SituacaoModulo(
    nome: 'Backup e restauração',
    estado: EstadoModulo.pronto,
    titulo: 'Arquivo cifrado com preferências, pessoas, tarefas e cofre',
    detalhe:
        'Exporta preferências, fichas de pessoas, tarefas, rotinas, automações '
        'e as chaves de IA num arquivo único, cifrado com a senha que você '
        'digitar (AES-256-GCM). A restauração confere o SHA-256 de cada seção '
        'antes de escrever e relê o aparelho depois, e guarda uma cópia do '
        'estado anterior. Conversas, memória, histórico e bloqueio ficam fora '
        'do arquivo de propósito.',
    tela: TelaModulo.backup,
  ),
  SituacaoModulo(
    nome: 'Atualizações',
    estado: EstadoModulo.pronto,
    titulo: 'Versão, integridade e download',
    detalhe:
        'Confere a versão instalada, o hash do pacote e conduz a atualização '
        'pelo APK assinado.',
    tela: TelaModulo.atualizacoes,
  ),
  SituacaoModulo(
    nome: 'Personalização',
    estado: EstadoModulo.pronto,
    titulo: 'Tratamento, humor e voz',
    detalhe:
        'Tratamento, humor e preferências de fala. A tela fica na gaveta, em '
        'Personalidade.',
    onde: 'Gaveta → Personalidade',
  ),
];

/// Situação do módulo pelo nome; módulo desconhecido não promete nada.
SituacaoModulo situacaoDe(String nome) {
  for (final situacao in situacoesModulos) {
    if (situacao.nome == nome) return situacao;
  }
  return SituacaoModulo(
    nome: nome,
    estado: EstadoModulo.ausente,
    titulo: 'Módulo fora da tabela de estado',
    detalhe: 'Este módulo não tem situação declarada. Nada aqui afirma que ele '
        'esteja conectado ou operacional.',
  );
}

/// Quantos módulos existem em cada estado — usado na central e nos testes.
Map<EstadoModulo, int> contagemPorEstado([Iterable<String>? nomes]) {
  final conta = {for (final e in EstadoModulo.values) e: 0};
  final alvos = nomes ?? situacoesModulos.map((s) => s.nome);
  for (final nome in alvos) {
    final estado = situacaoDe(nome).estado;
    conta[estado] = conta[estado]! + 1;
  }
  return conta;
}
