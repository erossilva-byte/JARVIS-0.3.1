/* J.A.R.V.I.S. Nova — comandos compostos (Fase D).
 *
 * Divide uma fala em várias ações ("abre a visão e lê a tela" -> 2 comandos)
 * e devolve a lista de comandos independentes. Referência: AnaaySampat/jarvis.
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.ComandosCompostos = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  // Conectores que separam ações independentes.
  var SEPARADORES = /\s+(?:e|depois|ent[aã]o|,|;|\be\b)\s+/i;

  // Mapa simples de verbos para comandos conhecidos.
  var VERBOS = [
    { re: /\b(abr|abre|abrir)\b.*\b(vis[aã]o|camera|c[aâ]mera)\b/i, cmd: 'abrir-visao' },
    { re: /\b(abr|abre|abrir)\b.*\b(arquivos?)\b/i, cmd: 'abrir-arquivos' },
    { re: /\b(ler?|leia|lê)\s+(a\s+)?tela\b/i, cmd: 'ler-tela' },
    { re: /\b(tocar?|toque|play)\s+(m[uú]sica)?/i, cmd: 'tocar-musica' },
    { re: /\b(pausar?|pause)\b/i, cmd: 'pausar-musica' },
    { re: /\b(pr[oó]ximo|next)\b/i, cmd: 'proxima-musica' },
    { re: /\b(anterior|previous)\b/i, cmd: 'musica-anterior' }
  ];

  function normalizar(t) { return String(t || '').trim().toLowerCase(); }

  function classificar(trecho) {
    var s = normalizar(trecho);
    if (!s) return null;
    for (var i = 0; i < VERBOS.length; i++) {
      if (VERBOS[i].re.test(s)) return { comando: VERBOS[i].cmd, texto: s };
    }
    return { comando: 'desconhecido', texto: s };
  }

  function dividir(texto) {
    var s = String(texto || '').trim();
    if (!s) return [];
    // Divide por conectores, mas mantém trechos não vazios.
    var partes = s.split(SEPARADORES).map(function (p) { return p.trim(); }).filter(Boolean);
    if (partes.length <= 1) partes = [s];
    return partes.map(classificar).filter(Boolean);
  }

  function ehComposto(texto) {
    return dividir(texto).length > 1;
  }

  return {
    SEPARADORES: SEPARADORES,
    dividir: dividir,
    classificar: classificar,
    ehComposto: ehComposto
  };
});
