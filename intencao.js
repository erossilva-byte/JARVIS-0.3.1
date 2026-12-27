/* J.A.R.V.I.S. Nova — Classificação de intenção do usuário (pedido × pergunta × comentário).

 * Módulo puro e UMD. Lê apenas texto e devolve o tipo de intenção, sem tocar em DOM,
 * rede ou microfone. O aplicativo e o núcleo Hermes usam o resultado para decidir:
 *   - pedido: executar a ação e confirmar o resultado;
 *   - pergunta: responder com informação;
 *   - comentário: responder socialmente, sem ação;
 *   - ambíguo: pedir esclarecimento.
 *
 * Uso:
 *   const r = IntencaoJarvis.classificar('Jarvis, quero que mande mensagem para Diego');
 *   // r.tipo === 'pedido'
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.IntencaoJarvis = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  function norm(t) {
    return String(t == null ? '' : t).normalize('NFD').replace(/[\u0300-\u036f]/g, '')
      .toLowerCase().replace(/[^a-z0-9? ]+/g, ' ').replace(/\s+/g, ' ').trim();
  }

  // Verbos de ação no imperativo/infinitivo que indicam pedido.
  var VERBOS_PEDIDO = [
    'abre','abrir','manda','mandar','envia','enviar','cria','criar','gere','gerar','monta','montar',
    'toca','tocar','pausa','pausar','liga','ligar','desliga','desligar','mostra','mostrar','lista','listar',
    'le','ler','escreve','escrever','salva','salvar','anota','anotar','lembra','lembrar','executa','executar',
    'roda','rodar','faz','fazer','faça','desfaz','desfazer','cancela','cancelar','remove','remover',
    'apaga','apagar','busca','buscar','pesquisa','pesquisar','calcula','calcular','explica','explicar',
    'resume','resumir','traduz','traduzir','converte','converter','agenda','agendar','marca','marcar',
    'define','definir','configura','configurar','ativa','ativar','desativa','desativar','chama','chamar',
    'discar','telefona','telefonar','mensagem','mensagear','avisa','avisar','notifica','notificar',
    'aumenta','aumentar','diminui','diminuir','silencia','silenciar','volume','volume aumentar',
    'proxima','próxima','anterior','voltar','retornar','repete','repetir','para','parar','continua','continuar',
    'abrir','fechar','feche','comeca','começar','inicia','iniciar','iniciar','pare','parar'
  ];

  // Padrões de pedido (frases inteiras ou trechos).
  var RX_PEDIDO = [
    /\b(quero que|preciso que|gostaria que|pode .{0,40}(?:pra mim|para mim|por favor)|me (?:manda|envia|mostra|diz|fala|cria|abre|toca|liga|desliga|salva|anota|lembra|busca|pesquisa|explica|resume|traduz|calcula|agenda|marca|define|configura|ativa|desativa|avisa|notifica|chama|discar|telefona))\b/,
    /\b(mande|envie|crie|gere|monte|abra|toque|pause|ligue|desligue|mostre|liste|leia|escreva|salve|anote|lembre|execute|rode|faça|faca|desfaça|cancele|remova|apague|busque|pesquise|calcule|explique|resuma|traduza|converta|agende|marque|defina|configure|ative|desative|chame|disque|telefone|avise|notifique|aumente|diminua|silencie|volte|retorne|repita|pare|continue|comece|inicie|feche)\b/,
    /\b(por favor|pf)\b/,
    /\b(quero|preciso|gostaria)\s+(?:que\s+)?(?:voce|você|tu|o jarvis)?\s*(?:manda|envia|cria|abre|toca|liga|desliga|mostra|lista|le|escreve|salva|anota|lembra|executa|roda|faz|desfaz|cancela|remove|apaga|busca|pesquisa|calcula|explica|resume|traduz|converte|agenda|marca|define|configura|ativa|desativa|avisa|notifica|chama|discar|telefona|aumenta|diminui|silencia|volta|retorna|repete|para|continua|comeca|inicia|fecha)\b/
  ];

  // Padrões de pergunta.
  var RX_PERGUNTA = [
    /\?$/,
    /\b(o que|que (?:e|é)|como|quando|onde|por que|por quê|porque|qual|quais|quem|quantos?|quanta?s?|pode|consegue|sabe|tem|esta|está|é possível|será|haverá|existe|funciona|você (?:pode|consegue|sabe|tem|esta|está))\b/,
    /\b(você (?:é|esta|está|tem|sabe|pode|consegue))\b/
  ];

  // Padrões de comentário (social, opinião, afirmação).
  var RX_COMENTARIO = [
    /\b(obrigado|obrigada|valeu|thanks|thank you|legal|ótimo|otimo|bom|boa|interessante|que|acho|penso|talvez|não sei|sei lá|sei la|hmm|ok|beleza|certo|entendi|entendido|sim|não|nao|claro|certeza|exato|exatamente|verdade|mesmo|também|tambem|tambem)\b/,
    /^(?:que|como|bom|boa|legal|ótimo|otimo|interessante|nossa|nossa!|uau|wow|ok|beleza|certo|hmm|sim|não|nao)\b/,
    /\b(acho que|penso que|me parece|parece que|talvez|provavelmente|certamente)\b/
  ];

  // Palavras que, sozinhas, não indicam nada.
  var PALAVRAS_VAZIAS = ['jarvis','nova','por','favor','pf','oi','ola','opa','e','ai','eae','salve'];

  function contarMatches(rxList, texto) {
    var n = 0;
    rxList.forEach(function (r) { if (r.test(texto)) n++; });
    return n;
  }

  function temVerboPedido(texto) {
    var palavras = texto.split(' ');
    for (var i = 0; i < palavras.length; i++) {
      if (VERBOS_PEDIDO.indexOf(palavras[i]) >= 0) return true;
    }
    return false;
  }

  function classificar(texto) {
    var n = norm(texto);
    if (!n) return { tipo: 'ambiguo', confianca: 0, motivo: 'texto vazio', verbos: [], temInterrogacao: false };

    // Remove a palavra de ativação para não influenciar.
    var limpo = n.replace(/\b(jarvis|nova)\b/g, '').replace(/\s+/g, ' ').trim();
    if (!limpo) return { tipo: 'ambiguo', confianca: 0, motivo: 'só a palavra de ativação', verbos: [], temInterrogacao: false };

    var temInterrogacao = /\?/.test(texto) || /\?$/.test(limpo);

    var scorePedido = 0;
    var scorePergunta = 0;
    var scoreComentario = 0;

    // Interrogação forte.
    if (temInterrogacao) scorePergunta += 2;

    // Verbos de pedido.
    if (temVerboPedido(limpo)) scorePedido += 2;

    // Padrões de pedido.
    scorePedido += contarMatches(RX_PEDIDO, limpo) * 2;

    // Padrões de pergunta.
    scorePergunta += contarMatches(RX_PERGUNTA, limpo);

    // Padrões de comentário.
    scoreComentario += contarMatches(RX_COMENTARIO, limpo);

    // "quero que", "preciso que" são pedido forte.
    if (/\b(quero que|preciso que|gostaria que|me (?:manda|envia|mostra|diz|fala|cria|abre|toca))\b/.test(limpo)) scorePedido += 3;

    // Perguntas com "pode" + verbo de ação: ambíguo (pedido indireto).
    if (/\bpode\b/.test(limpo) && temVerboPedido(limpo)) {
      scorePedido += 1;
      scorePergunta += 1;
    }

    // Comentários curtos com exclamação.
    if (/[!]/.test(texto) && limpo.split(' ').length <= 4) scoreComentario += 1;

    // Texto muito curto (1-2 palavras) sem verbo: ambíguo.
    var palavras = limpo.split(' ').filter(function (w) { return PALAVRAS_VAZIAS.indexOf(w) < 0; });
    if (palavras.length <= 1) {
      // pode ser saudação ou comentário
      scoreComentario += 1;
    }

    // Decisão.
    var max = Math.max(scorePedido, scorePergunta, scoreComentario);
    var tipo = 'ambiguo';
    var motivo = '';

    if (max === 0) {
      tipo = 'ambiguo';
      motivo = 'sem sinal claro';
    } else if (scorePedido === max && scorePedido > scorePergunta && scorePedido > scoreComentario) {
      tipo = 'pedido';
      motivo = 'verbo de ação ou padrão de pedido';
    } else if (scorePergunta === max && scorePergunta > scorePedido && scorePergunta > scoreComentario) {
      tipo = 'pergunta';
      motivo = 'interrogação ou padrão de pergunta';
    } else if (scoreComentario === max && scoreComentario > scorePedido && scoreComentario > scorePergunta) {
      tipo = 'comentario';
      motivo = 'padrão de comentário social';
    } else {
      // Empate ou sinais mistos.
      if (scorePedido >= scorePergunta && scorePedido >= scoreComentario && temVerboPedido(limpo)) {
        tipo = 'pedido';
        motivo = 'verbo de ação presente, mesmo com sinais mistos';
      } else if (temInterrogacao) {
        tipo = 'pergunta';
        motivo = 'interrogação presente, mesmo com sinais mistos';
      } else {
        tipo = 'ambiguo';
        motivo = 'sinais mistos, sem decisão clara';
      }
    }

    // Confiança: baseada na margem entre o maior e o segundo maior.
    var segundo = [scorePedido, scorePergunta, scoreComentario].sort(function (a,b){return b-a;})[1] || 0;
    var margem = max - segundo;
    var confianca = max === 0 ? 0 : Math.min(1, (max + margem) / 6);

    // Verbos de pedido encontrados.
    var verbos = palavras.filter(function (w) { return VERBOS_PEDIDO.indexOf(w) >= 0; });

    return {
      tipo: tipo,
      confianca: Math.round(confianca * 100) / 100,
      motivo: motivo,
      verbos: verbos,
      temInterrogacao: temInterrogacao,
      scores: { pedido: scorePedido, pergunta: scorePergunta, comentario: scoreComentario }
    };
  }

  function ehPedido(texto) { return classificar(texto).tipo === 'pedido'; }
  function ehPergunta(texto) { return classificar(texto).tipo === 'pergunta'; }
  function ehComentario(texto) { return classificar(texto).tipo === 'comentario'; }

  // Extrai o trecho de ação de um pedido (remove a palavra de ativação e conectores).
  function extrairAcao(texto) {
    var n = norm(texto);
    var limpo = n.replace(/\b(jarvis|nova)\b/g, '').replace(/\s+/g, ' ').trim();
    // remove "por favor", "pf"
    limpo = limpo.replace(/\b(por favor|pf)\b/g, '').replace(/\s+/g, ' ').trim();
    // remove "quero que", "preciso que", "gostaria que"
    limpo = limpo.replace(/\b(quero que|preciso que|gostaria que)\b/g, '').replace(/\s+/g, ' ').trim();
    // remove "me " inicial
    limpo = limpo.replace(/^me\s+/, '').trim();
    return limpo;
  }

  return {
    norm: norm,
    classificar: classificar,
    ehPedido: ehPedido,
    ehPergunta: ehPergunta,
    ehComentario: ehComentario,
    extrairAcao: extrairAcao,
    VERBOS_PEDIDO: VERBOS_PEDIDO
  };
});