'use strict';
/* Lições por app: só grava com prova, bloqueia app sensível, não guarda segredo,
 * busca por objetivo e plano de toque nunca automático. */
const L = require('../licoes_app.js');
const P = require('../pilot.js');

let falhas = 0, total = 0;
function ok(nome, cond, det) {
  total++;
  if (cond) console.log('OK: ' + nome);
  else { falhas++; console.log('FALHA: ' + nome + (det !== undefined ? ' -> ' + JSON.stringify(det) : '')); }
}

const AGORA = new Date(2026, 11, 27, 12, 0, 0).getTime();
const PASSOS = [
  { tipo: 'clicar', alvo: 'Chat', confirmacao: 'Mensagens' },
  { tipo: 'clicar', alvo: 'Mãe', confirmacao: 'Conversa' },
  { tipo: 'tocar', alvo: 'Campo de mensagem', confirmacao: 'Digite uma mensagem' }
];
function dados(extra) {
  return Object.assign({ pacote: 'com.whatsapp', objetivo: 'Enviar mensagem para mãe', passos: PASSOS, provado: true, agora: AGORA }, extra || {});
}

/* 1. Pacote e apps sensíveis. */
ok('pacote Android válido é aceito', L.validarPacote('com.whatsapp') === true && L.validarPacote('br.com.app_2') === true);
ok('pacote inválido é recusado', L.validarPacote('whatsapp') === false && L.validarPacote('') === false && L.validarPacote('com..app') === false && L.validarPacote(null) === false);
ok('bloqueia Nubank pelo pacote', L.appSensivel('com.nu.production') === true);
ok('bloqueia Itaú pelo prefixo', L.appSensivel('com.itau.android') === true);
ok('bloqueia Bitwarden/autenticador', L.appSensivel('com.x8bit.bitwarden') === true && L.appSensivel('com.google.android.apps.authenticator2') === true);
ok('bloqueia pelo nome no pacote', L.appSensivel('com.exemplo.banco') === true && L.appSensivel('org.pix.app') === true);
ok('não bloqueia app comum', L.appSensivel('com.whatsapp') === false && L.appSensivel('com.spotify.music') === false);
ok('mesma regra do Pilot para pacote de banco', P.motivoBloqueio({ tipo: 'abrir_app', pacote: 'com.nu.production' }) !== '' && L.appSensivel('com.nu.production') === true);

/* 2. Registro exige prova. */
let r = L.registrarLicao([], dados({ provado: false }));
ok('sem prova recusa com nao-provado', r.ok === false && r.codigo === 'nao-provado' && r.licoes.length === 0 && r.licao === null, r);
ok('sem prova não altera lições existentes', (() => {
  const base = [Object.assign({}, r.licoes[0] || {})];
  const antes = JSON.stringify(base);
  const x = L.registrarLicao(base, dados({ provado: undefined }));
  return x.ok === false && JSON.stringify(x.licoes) === antes;
})());
r = L.registrarLicao([], dados({ provado: true }));
ok('com prova grava a lição', r.ok === true && r.licoes.length === 1 && r.licao.vezes === 1 && r.licao.pacote === 'com.whatsapp', r);
ok('lição tem passos normalizados e datas', r.licao.passos.length === 3 && r.licao.passos[0].tipo === 'clicar' && r.licao.passos[0].confirmacao === 'Mensagens' && r.licao.criadaEm === AGORA && r.licao.ultimaEm === AGORA, r.licao);
ok('id é determinístico e prefixado', /^licao-[0-9a-f]{8}$/.test(r.licao.id), r.licao.id);

/* 3. Validações e segredos. */
r = L.registrarLicao([], dados({ pacote: 'com.nu.production' }));
ok('recusa app de banco', r.ok === false && r.codigo === 'app-sensivel', r);
r = L.registrarLicao([], dados({ pacote: 'nubank' }));
ok('recusa pacote sem formato válido', r.ok === false && r.codigo === 'pacote', r);
r = L.registrarLicao([], dados({ pacote: 'com.exemplo.senha' }));
ok('recusa pacote com palavra de senha', r.ok === false && r.codigo === 'app-sensivel', r);
r = L.registrarLicao([], dados({ objetivo: '' }));
ok('objetivo vazio é recusado', r.ok === false, r);
r = L.registrarLicao([], dados({ objetivo: 'Ir' }));
ok('objetivo curto demais é recusado', r.ok === false, r);
r = L.registrarLicao([], dados({ objetivo: 'x'.repeat(201) }));
ok('objetivo longo é recusado', r.ok === false && r.codigo === 'limite', r);
r = L.registrarLicao([], dados({ objetivo: 'Digitar senha do banco' }));
ok('objetivo com dado secreto é recusado', r.ok === false && r.codigo === 'sensivel', r);
r = L.registrarLicao([], dados({ passos: [] }));
ok('lição sem passos é recusada', r.ok === false && r.codigo === 'passos', r);
r = L.registrarLicao([], dados({ passos: Array.from({ length: 13 }, () => ({ alvo: 'x' })) }));
ok('mais de 12 passos é recusado', r.ok === false && r.codigo === 'limite', r);
r = L.registrarLicao([], dados({ passos: [{ alvo: 'Chat', texto: 'segredo' }] }));
ok('campo desconhecido no passo (texto) é recusado', r.ok === false && r.codigo === 'campo', r);
r = L.registrarLicao([], dados({ passos: [{ tipo: 'digitar', alvo: 'Chat' }] }));
ok('tipo de passo desconhecido é recusado', r.ok === false, r);
r = L.registrarLicao([], dados({ passos: [{ alvo: '' }] }));
ok('passo sem alvo é recusado', r.ok === false, r);
r = L.registrarLicao([], dados({ passos: [{ alvo: 'Campo de senha' }] }));
ok('passo com senha no alvo é recusado', r.ok === false && r.codigo === 'sensivel', r);
r = L.registrarLicao([], dados({ passos: [{ alvo: 'Chat', confirmacao: 'Digite o CVV' }] }));
ok('passo com segredo na confirmação é recusado', r.ok === false && r.codigo === 'sensivel', r);
r = L.registrarLicao([], dados({ passos: [{ alvo: 'Chat', confirmacao: 'x'.repeat(81) }] }));
ok('confirmação longa é recusada', r.ok === false && r.codigo === 'limite', r);
r = L.registrarLicao([], dados({ passos: [{ alvo: 'Chat', extra: 1 }] }));
ok('passo com campo extra é recusado', r.ok === false && r.codigo === 'campo', r);
r = L.registrarLicao([], dados({ passos: [{ alvo: 'Chat' }] }));
ok('passo sem tipo usa clicar e confirmação vazia', r.ok === true && r.licao.passos[0].tipo === 'clicar' && r.licao.passos[0].confirmacao === '', r.licao);
r = L.registrarLicao([], dados({ agora: 'ontem' }));
ok('agora inválido é recusado', r.ok === false && r.codigo === 'opcoes', r);
r = L.registrarLicao('x', dados());
ok('lista de lições inválida é recusada', r.ok === false && r.codigo === 'licoes', r);

/* 4. Reforço, dedupe e teto. */
const base = r = L.registrarLicao([], dados()).licoes;
const original = JSON.stringify(base);
const reforco = L.registrarLicao(base, dados({
  objetivo: 'ENVIAR MENSAGEM PARA MAE', agora: AGORA + 1000,
  passos: [{ tipo: 'clicar', alvo: 'Chat', confirmacao: 'Mensagens' }]
}));
ok('mesmo objetivo (sem acento/caixa) reforça a lição', reforco.ok === true && reforco.licoes.length === 1, reforco.licoes);
ok('reforço incrementa vezes, troca passos e guarda criadaEm', reforco.licao.vezes === 2 && reforco.licao.criadaEm === AGORA && reforco.licao.ultimaEm === AGORA + 1000 && reforco.licao.passos.length === 1, reforco.licao);
ok('lista original não é modificada', JSON.stringify(base) === original);
const outra = L.registrarLicao(base, dados({ objetivo: 'Enviar foto para irmão', agora: AGORA + 2000 }));
ok('outro objetivo vira outra lição', outra.ok === true && outra.licoes.length === 2, outra.licoes.length);
const outroApp = L.registrarLicao(outra.licoes, dados({ pacote: 'com.instagram.android', agora: AGORA + 3000 }));
ok('mesmo objetivo em outro app vira outra lição', outroApp.ok === true && outroApp.licoes.length === 3);
const teto = L.registrarLicao(base, dados({ objetivo: 'Outra coisa diferente', agora: AGORA + 5000 }), { maximo: 1 });
ok('teto mantém a mais recente', teto.ok === true && teto.licoes.length === 1 && /Outra coisa/.test(teto.licoes[0].objetivo), teto.licoes);

/* 5. Busca e plano de toque. */
let achada = L.buscarLicao(outra.licoes, 'com.whatsapp', 'enviar mensagem para mae');
ok('busca encontra pelo mesmo objetivo sem acento', achada && achada.pacote === 'com.whatsapp' && achada.objetivo === 'Enviar mensagem para mãe', achada);
achada = L.buscarLicao(outra.licoes, 'com.whatsapp', 'mandar mensagem para mae');
ok('busca aceita objetivo muito parecido (>=60% de palavras)', achada && achada.pacote === 'com.whatsapp', achada);
ok('busca não ecolhe objetivo diferente', L.buscarLicao(outra.licoes, 'com.whatsapp', 'Ligar para o dentista') === null);
ok('busca é por app', L.buscarLicao(outra.licoes, 'com.spotify.music', 'Enviar mensagem para mãe') === null);
ok('busca em app sensível devolve nulo', L.buscarLicao(outra.licoes, 'com.nu.production', 'Enviar mensagem para mãe') === null);
ok('busca tolera lista inválida', L.buscarLicao(null, 'com.whatsapp', 'x') === null);
ok('busca com objetivo vazio devolve nulo', L.buscarLicao(outra.licoes, 'com.whatsapp', '  ') === null);

const plano = L.planoTocar(outra.licoes, 'com.whatsapp', 'Enviar mensagem para mãe');
ok('plano devolve a lição e os passos', plano.ok === true && plano.licao && plano.passos.length === 3 && plano.passos[0].alvo === 'Chat', plano);
ok('plano exige conferir na tela e nunca executa sozinho', plano.conferirNaTela === true && plano.executarAutomaticamente === false && /Confira o texto\/estado na tela/.test(plano.aviso), plano);
const planoVazio = L.planoTocar(outra.licoes, 'com.whatsapp', 'Objetivo que nunca foi provado');
ok('sem lição o plano fica vazio e honesto', planoVazio.ok === true && planoVazio.licao === null && planoVazio.passos.length === 0 && /Nenhuma lição provada/.test(planoVazio.aviso), planoVazio);

/* 6. Remoção e listagem. */
const semUma = L.removerLicao(outra.licoes, 'com.whatsapp', 'Enviar mensagem para mãe');
ok('remover tira a lição indicada', semUma.length === outra.licoes.length - 1 && !semUma.some((l) => l.pacote === 'com.whatsapp' && /foto/i.test(l.objetivo) === false), semUma.map((l) => l.objetivo));
ok('remover não modifica a lista original', outra.licoes.length === 2);
ok('remover com dados inválidos devolve cópia', L.removerLicao(outra.licoes, 'x', 'y').length === outra.licoes.length);
const listaApp = L.listarDoApp(outra.licoes, 'com.whatsapp');
ok('listar filtra pelo app e ordena pela mais recente', listaApp.length === 2 && listaApp[0].ultimaEm >= listaApp[1].ultimaEm, listaApp);
ok('listar app sensível devolve vazio', L.listarDoApp(outra.licoes, 'com.nu.production').length === 0);
ok('listar tolera lista inválida', L.listarDoApp(null, 'com.whatsapp').length === 0);

/* 7. Lição antiga de app de banco não é sugerida mesmo se estiver na lista. */
const forjada = [Object.assign({}, L.registrarLicao([], dados()).licoes[0], { pacote: 'com.nu.production' })];
ok('leitura bloqueia app sensível mesmo com lição forjada na lista', L.buscarLicao(forjada, 'com.nu.production', 'Enviar mensagem para mãe') === null && L.planoTocar(forjada, 'com.nu.production', 'Enviar mensagem para mãe').licao === null);


/* 8. Serialização, leitura tolerante e mesclagem entre aparelhos. */
{
  const valida = L.registrarLicao([], dados()).licoes[0];
  const insta = outroApp.licoes.find(function (l) { return l.pacote === 'com.instagram.android'; });
  const json = L.serializarLicoes([valida]);
  ok('serializa lição válida em JSON', Array.isArray(JSON.parse(json)) && JSON.parse(json).length === 1 && JSON.parse(json)[0].id === valida.id, json);
  const lido = L.carregarLicoes(json);
  ok('carrega de volta igual, sem ignoradas', lido.ok === true && lido.licoes.length === 1 && JSON.stringify(lido.licoes[0]) === JSON.stringify(valida) && lido.ignoradas === 0 && lido.duplicadas === 0, lido);
  ok('serializa resultado de registro', JSON.parse(L.serializarLicoes(L.registrarLicao([], dados()))).length === 1);
  ok('serializa lição solta ou nula como lista vazia', L.serializarLicoes(valida) === '[]' && L.serializarLicoes(null) === '[]' && L.serializarLicoes('x') === '[]');

  ok('carrega nulo, vazio e resultado do carregamento', L.carregarLicoes(null).ok === true && L.carregarLicoes(null).licoes.length === 0 && L.carregarLicoes('').ok === true && L.carregarLicoes('   ').licoes.length === 0 && L.carregarLicoes(lido).ok === true && L.carregarLicoes(lido.licoes).ok === true);
  const jsonRuim = L.carregarLicoes('{');
  ok('JSON inválido falha sem lançar', jsonRuim.ok === false && jsonRuim.codigo === 'json' && /JSON/.test(jsonRuim.erro) && jsonRuim.licoes.length === 0, jsonRuim);
  const formatoRuim = L.carregarLicoes('{"a":1}');
  ok('formato inválido falha sem lançar', formatoRuim.ok === false && formatoRuim.codigo === 'formato' && formatoRuim.licoes.length === 0, formatoRuim);

  const bloqueada = Object.assign({}, valida, { pacote: 'com.nu.production' });
  const secreta = Object.assign({}, valida, { passos: [{ tipo: 'clicar', alvo: 'Campo de senha', confirmacao: '' }] });
  const semPassos = Object.assign({}, valida, { passos: [] });
  const listaSuja = [valida, null, 42, bloqueada, secreta, semPassos];
  const limpa = L.carregarLicoes(listaSuja);
  ok('leitura descarta inválidas, app bloqueado e segredo, e mantém a válida', limpa.ok === true && limpa.licoes.length === 1 && limpa.licoes[0].pacote === 'com.whatsapp' && limpa.ignoradas === 5 && limpa.duplicadas === 0, limpa);
  const jsonLimpo = L.serializarLicoes(listaSuja);
  ok('serialização nunca grava app bloqueado nem segredo', JSON.parse(jsonLimpo).length === 1 && !/senha|nu\.production/.test(jsonLimpo), jsonLimpo);

  const antiga = Object.assign({}, valida, {
    vezes: 1, criadaEm: AGORA - 5000, ultimaEm: AGORA,
    passos: [{ tipo: 'clicar', alvo: 'Antigo', confirmacao: 'ok' }]
  });
  const nova = Object.assign({}, valida, {
    vezes: 3, criadaEm: AGORA + 1000, ultimaEm: AGORA + 2000,
    passos: [{ tipo: 'clicar', alvo: 'Novo', confirmacao: 'Novo' }]
  });
  const ded = L.carregarLicoes([antiga, nova]);
  ok('duplicada fica uma só: passos da mais recente, maior vezes e menor criadaEm', ded.ok === true && ded.licoes.length === 1 && ded.duplicadas === 1 && ded.licoes[0].vezes === 3 && ded.licoes[0].criadaEm === AGORA - 5000 && ded.licoes[0].ultimaEm === AGORA + 2000 && ded.licoes[0].passos[0].alvo === 'Novo', ded.licoes);
  const dedInvertida = L.carregarLicoes([nova, antiga]);
  ok('ordem de entrada não muda a lição unida', JSON.stringify(dedInvertida.licoes) === JSON.stringify(ded.licoes), dedInvertida.licoes);

  const estranha = Object.assign({}, valida, { id: 'licao-forjado', vezes: 50000, criadaEm: null, ultimaEm: null });
  const cEstranha = L.carregarLicoes([estranha]);
  ok('vezes limitado a 9999, id recalculado e datas ausentes zeradas', cEstranha.ok === true && cEstranha.licoes[0].vezes === 9999 && cEstranha.licoes[0].id === valida.id && cEstranha.licoes[0].criadaEm === 0 && cEstranha.licoes[0].ultimaEm === 0, cEstranha.licoes[0]);
  const cNegativa = L.carregarLicoes([Object.assign({}, valida, { vezes: -3 })]);
  const cTexto = L.carregarLicoes([Object.assign({}, valida, { vezes: 'abc' })]);
  ok('vezes inválido ou negativo vira 1', cNegativa.licoes[0].vezes === 1 && cTexto.licoes[0].vezes === 1, [cNegativa.licoes[0].vezes, cTexto.licoes[0].vezes]);
  const iso = new Date(AGORA).toISOString();
  const cIso = L.carregarLicoes([Object.assign({}, valida, { criadaEm: iso, ultimaEm: iso })]);
  ok('data em texto ISO é aceita', cIso.ok === true && cIso.licoes[0].criadaEm === AGORA && cIso.licoes[0].ultimaEm === AGORA, cIso.licoes[0]);

  const jsonGrande = L.serializarLicoes([base, insta, ded.licoes[0]], { maximo: 1 });
  ok('serialização respeita o teto mantendo a mais recente', JSON.parse(jsonGrande).length === 1 && JSON.parse(jsonGrande)[0].objetivo === 'Enviar mensagem para mãe', jsonGrande);

  // Mesclagem entre dois aparelhos.
  const outroObj = L.registrarLicao([], dados({ objetivo: 'Enviar foto', agora: AGORA + 5000 })).licoes[0];
  const antigaA = Object.assign({}, valida, { vezes: 4, criadaEm: AGORA - 1000, ultimaEm: AGORA, passos: [{ tipo: 'clicar', alvo: 'A', confirmacao: 'ok' }] });
  const antigaB = Object.assign({}, valida, { vezes: 2, criadaEm: AGORA - 3000, ultimaEm: AGORA - 2000, passos: [{ tipo: 'clicar', alvo: 'B', confirmacao: 'ok' }] });
  const antesA = JSON.stringify([antigaA]);
  const antesB = JSON.stringify([antigaB]);
  const mA = L.mesclarLicoes([antigaA], [antigaB]);
  ok('mescla do mesmo objetivo guarda passos da mais recente, maior vezes e menor criadaEm', mA.ok === true && mA.licoes.length === 1 && mA.duplicadas === 1 && mA.ignoradas === 0 && mA.licoes[0].passos[0].alvo === 'A' && mA.licoes[0].vezes === 4 && mA.licoes[0].criadaEm === AGORA - 3000 && mA.licoes[0].ultimaEm === AGORA, mA);
  ok('mesclar não altera as listas recebidas', JSON.stringify([antigaA]) === antesA && JSON.stringify([antigaB]) === antesB);
  const novaB = Object.assign({}, valida, { vezes: 2, criadaEm: AGORA + 500, ultimaEm: AGORA + 3000, passos: [{ tipo: 'clicar', alvo: 'B nova', confirmacao: 'ok' }] });
  const mB = L.mesclarLicoes([antigaA], [novaB]);
  ok('lado mais recente decide os passos e mantém maior vezes', mB.ok === true && mB.licoes.length === 1 && mB.licoes[0].passos[0].alvo === 'B nova' && mB.licoes[0].vezes === 4 && mB.licoes[0].criadaEm === AGORA - 1000 && mB.licoes[0].ultimaEm === AGORA + 3000, mB.licoes[0]);
  const mDiff = L.mesclarLicoes([antigaA], [insta, outroObj]);
  ok('objetivos e apps diferentes ficam todos na mescla', mDiff.ok === true && mDiff.licoes.length === 3 && mDiff.duplicadas === 0 && mDiff.ignoradas === 0, mDiff.licoes.length);
  const mSuja = L.mesclarLicoes([valida, bloqueada, secreta], []);
  ok('mescla descarta app bloqueado e segredo contando ignoradas', mSuja.ok === true && mSuja.licoes.length === 1 && mSuja.ignoradas === 2 && mSuja.duplicadas === 0, mSuja);
  const mTeto = L.mesclarLicoes([base], [Object.assign({}, valida, { objetivo: 'Tocar música', ultimaEm: AGORA + 9000 })], { maximo: 1 });
  ok('mescla respeita o teto no fim e mantém a mais recente', mTeto.ok === true && mTeto.licoes.length === 1 && mTeto.licoes[0].objetivo === 'Tocar música', mTeto.licoes);
  const mRuim = L.mesclarLicoes(null, []);
  ok('mesclar entrada inválida falha sem lançar', mRuim.ok === false && mRuim.codigo === 'licoes' && mRuim.licoes.length === 0, mRuim);
  const carregadoJson = L.carregarLicoes(L.serializarLicoes([valida, insta]));
  ok('ida e volta JSON preserva as duas lições', carregadoJson.ok === true && carregadoJson.licoes.length === 2 && JSON.stringify(L.carregarLicoes(L.serializarLicoes(carregadoJson.licoes)).licoes) === JSON.stringify(carregadoJson.licoes));
}

if (falhas) { console.log('\n' + falhas + ' falha(s).'); process.exit(1); }
console.log('\nLições por app: ' + total + ' verificações aprovadas.');
