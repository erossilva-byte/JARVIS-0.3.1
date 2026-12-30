/* J.A.R.V.I.S. Nova — comandos compostos (Fase D).
 *
 * Divide uma fala em várias ações ("abre a visão e lê a tela" -> 2 comandos)
 * e devolve a lista de comandos independentes. Referência: AnaaySampat/jarvis.
 *
 * Só comandos com frase canônica em FRASES_LOCAIS são executados em sequência
 * pelo app (via comandoRapido). Comando sem frase local devolve null e nunca é
 * executado às cegas.
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.ComandosCompostos = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  // Conectores que separam ações independentes (vírgula, ponto e vírgula, "e", "depois", "então").
  var SEPARADORES = /\s*(?:,|;)\s*|\s+(?:e|depois|ent[aã]o)\s+/i;

  // O texto é comparado sem acento e em minúsculas; a frase devolvida ao app
  // continua com a grafia canônica de FRASES_LOCAIS.
  var VERBOS = [
    { re: /^(?:desfazer|desfaz|desfaca)(?:\s+(?:isso|essa|esta|a ultima (?:acao|coisa|comando)|ultima (?:acao|coisa)|o ultimo comando|ultimo comando))?$|^(?:voltar|volte) atras$/, cmd: 'desfazer' },

    { re: /^(?:ler|leia|le|descreva|descrever)\s+(?:a\s+)?tela$/, cmd: 'ler-tela' },
    { re: /^(?:ler|leia|anunciar|anuncie)\s+(?:as\s+)?(?:notificacoes|mensagens recebidas)$/, cmd: 'ler-notificacoes' },

    { re: /\b(?:abre|abra|abrir|abr)\b.*\b(?:visao|camera)\b/, cmd: 'abrir-visao' },
    { re: /\b(?:abre|abra|abrir|abr)\b.*\barquivos?\b/, cmd: 'abrir-arquivos' },

    { re: /^(?:toca|toque|tocar|play)\b.*$/, cmd: 'tocar-musica' },
    { re: /^(?:continuar|continua|continue|retomar|retoma|retomar|reproduzir|reproduza|voltar a tocar)\s+(?:a\s+|o\s+)?(?:musica|video|reproducao|som|player)$/, cmd: 'continuar-musica' },
    { re: /^(?:pausar|pausa|pause|parar|para|pare)\s+(?:a\s+|o\s+)?(?:musica|video|reproducao|som|player)$/, cmd: 'pausar-musica' },
    { re: /^(?:(?:proxima|proximo|avancar|avance|pular|pule|next)\s+(?:a\s+|o\s+)?(?:musica|faixa|video|som)|(?:proxima|proximo|next))$/, cmd: 'proxima-musica' },
    { re: /^(?:(?:voltar|volta|retornar|retorna)\s+(?:a\s+|o\s+)?(?:musica|faixa|video|som)|(?:musica|faixa|video|som)\s+(?:anterior|previous)|(?:anterior|previous))$/, cmd: 'musica-anterior' },

    { re: /^(?:aumentar|aumente|aumenta|subir|suba)\s+(?:o\s+)?volume$/, cmd: 'volume-aumentar' },
    { re: /^(?:diminuir|diminua|baixar|baixe)\s+(?:o\s+)?volume$/, cmd: 'volume-diminuir' },
    { re: /^(?:silenciar|silencie|mutar|mute)\s+(?:o\s+)?volume$/, cmd: 'silenciar' },

    { re: /^(?:acender|acenda|ligar|liga|ativar|ative)\s+(?:a\s+|o\s+)?lanterna(?:\s+do\s+celular)?$/, cmd: 'ligar-lanterna' },
    { re: /^(?:desligar|desligue|apagar|apague|desativar|desative)\s+(?:a\s+|o\s+)?lanterna(?:\s+do\s+celular)?$/, cmd: 'desligar-lanterna' },

    { re: /^(?:abrir|abra|abre|mostrar|mostre|exibir|exiba|descer|puxar)\s+(?:o\s+|as\s+)?(?:painel\s+de\s+notificacoes?|notificacoes|notificacao)$/, cmd: 'abrir-painel-notificacoes' },
    { re: /^(?:abrir|abra|abre|mostrar|mostre|exibir|exiba|descer|puxar)\s+(?:as\s+)?(?:configuracoes rapidas?|ajustes rapidos?|quick settings)$/, cmd: 'abrir-config-rapidas' },
    { re: /^(?:abrir|abra|abre|mostrar|mostre|exibir|exiba|descer|puxar)\s+(?:o\s+)?painel(?:\s+rapido)?$/, cmd: 'abrir-painel' },

    { re: /^(?:(?:pressione|aperte|toque em|clique em)\s+voltar|(?:volte|voltar)\s+(?:para\s+)?(?:a\s+)?tela)$/, cmd: 'voltar-tela' },
    { re: /^ir para a tela inicial$/, cmd: 'tela-inicial' },

    { re: /^(?:que horas (?:sao|e)|horas sao|que hora e|hora certa|as horas)$/, cmd: 'hora' },
    { re: /^(?:que dia e hoje|data de hoje|qual (?:e )?a data|dia da semana)$/, cmd: 'data-hoje' },
    { re: /^(?:(?:qual|verificar|consultar)\s+(?:o\s+)?estado\s+(?:do\s+)?(?:dispositivo|celular|aparelho)|como (?:esta|ta) a bateria)$/, cmd: 'estado-dispositivo' },
    { re: /^(?:(?:listar|mostrar|consultar|ver)\s+(?:as\s+)?(?:minhas\s+)?tarefas|minhas tarefas|tarefas pendentes)$/, cmd: 'listar-tarefas' },

    { re: /^(?:modo academia|academia|(?:abrir|abre|abra|entrar em|entra em|ir para|vai para) (?:o )?modo academia)$/, cmd: 'abrir-academia' },
    { re: /^(?:ativar|ligar|entrar no|ative)\s+modo offline$/, cmd: 'modo-offline' },
    { re: /^(?:desativar|desligar|sair do|desative)\s+modo offline$/, cmd: 'modo-online' }
  ];

  // Frase canônica aceita pelo comandoRapido do app (app.js).
  // Só entram comandos que o app realmente executa e que não precisam de argumento
  // (nome de app, contato, texto de busca). O resto devolve null.
  var FRASES_LOCAIS = {
    'desfazer': 'desfazer',
    'ler-tela': 'leia a tela',
    'ler-notificacoes': 'ler as notificações',
    'continuar-musica': 'continuar a música',
    'pausar-musica': 'pausar a música',
    'proxima-musica': 'próxima música',
    'musica-anterior': 'música anterior',
    'volume-aumentar': 'aumentar o volume',
    'volume-diminuir': 'diminuir o volume',
    'silenciar': 'silenciar o volume',
    'ligar-lanterna': 'acender a lanterna',
    'desligar-lanterna': 'desligar a lanterna',
    'abrir-painel-notificacoes': 'abrir o painel de notificações',
    'abrir-config-rapidas': 'abrir configurações rápidas',
    'abrir-painel': 'abrir o painel',
    'voltar-tela': 'pressione voltar',
    'tela-inicial': 'ir para a tela inicial',
    'hora': 'que horas são',
    'data-hoje': 'que dia é hoje',
    'estado-dispositivo': 'qual o estado do dispositivo',
    'listar-tarefas': 'listar minhas tarefas',
    'abrir-academia': 'modo academia',
    'modo-offline': 'ativar modo offline',
    'modo-online': 'desativar modo offline'
  };

  function fraseLocal(comando) {
    return Object.prototype.hasOwnProperty.call(FRASES_LOCAIS, comando) ? FRASES_LOCAIS[comando] : null;
  }

  function normalizar(t) { return String(t || '').trim().toLowerCase(); }

  function semAcento(t) {
    var s = normalizar(t);
    return s.normalize ? s.normalize('NFD').replace(/[\u0300-\u036f]/g, '') : s;
  }

  function classificar(trecho) {
    var texto = normalizar(trecho);
    var s = semAcento(trecho).replace(/^[\s,;.!?]+|[\s,;.!?]+$/g, '').replace(/\s+/g, ' ');
    if (!s) return null;
    for (var i = 0; i < VERBOS.length; i++) {
      if (VERBOS[i].re.test(s)) return { comando: VERBOS[i].cmd, texto: texto };
    }
    return { comando: 'desconhecido', texto: texto };
  }

  function dividir(texto) {
    var s = String(texto || '').trim();
    if (!s) return [];
    var partes = s.split(SEPARADORES).map(function (p) { return p.trim(); }).filter(Boolean);
    if (partes.length <= 1) partes = [s];
    return partes.map(classificar).filter(Boolean);
  }

  function ehComposto(texto) {
    return dividir(texto).length > 1;
  }

  return {
    SEPARADORES: SEPARADORES,
    VERBOS: VERBOS,
    FRASES_LOCAIS: FRASES_LOCAIS,
    fraseLocal: fraseLocal,
    dividir: dividir,
    classificar: classificar,
    ehComposto: ehComposto
  };
});
