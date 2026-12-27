'use strict';
/* Reconhecimento de música (item 1.5): cliente com cache, provedor HTTP, fluxo do
 * comando de voz e contrato de ligação no app. Sem microfone e sem rede reais. */
const fs = require('node:fs');
const path = require('node:path');
const R = require('../reconhecimento_musica.js');
let falhas = 0;
function ok(n, c, d) { if (c) console.log('OK: ' + n); else { falhas++; console.log('FALHA: ' + n + (d !== undefined ? ' -> ' + d : '')); } }

(async () => {
  /* 1. Cliente com cache e estado (contrato antigo preservado). */
  const rec = R.criarReconhecedor({ fetcher: function () { return Promise.resolve({ titulo: 'Imagine', artista: 'John Lennon' }); } });
  const amostra = [0.1, 0.2, 0.3];
  let r = await rec.identificar(amostra);
  ok('identifica', r && r.titulo === 'Imagine', r);
  ok('estado identificado', rec.estado() === 'identificado');
  ok('cache', rec.temCache(amostra));
  r = await rec.identificar(amostra);
  ok('cache retorna mesmo', r && r.titulo === 'Imagine');
  const rec2 = R.criarReconhecedor({});
  const r3 = await rec2.identificar(amostra);
  ok('sem provedor null', r3 === null);
  ok('estado sem-provedor', rec2.estado() === 'sem-provedor');

  /* 2. Provedor HTTP: só com HTTPS e chave; envia multiparte com Authorization. */
  const semUrl = R.criarProvedorHttp({ url: 'http://exemplo.test/musica', chave: 'k123' });
  ok('recusa endereço sem HTTPS', semUrl.configurado() === false && (await semUrl.identificar(new Blob(['x']))) === null);
  const comCred = R.criarProvedorHttp({ url: 'https://usuario:senha@exemplo.test/musica', chave: 'k123' });
  ok('recusa credenciais na URL', comCred.configurado() === false);
  const semChave = R.criarProvedorHttp({ url: 'https://exemplo.test/musica', chave: '' });
  ok('recusa sem chave', semChave.configurado() === false);

  let visto = null;
  const provedor = R.criarProvedorHttp({
    url: 'https://musica.exemplo.test/identificar',
    chave: 'chave-musica-secreta',
    fetcher: async (url, opts) => {
      visto = { url, opts };
      return { ok: true, status: 200, json: async () => ({ resultado: { title: 'Evidências', artist: 'Chitãozinho & Xororó' } }) };
    }
  });
  ok('provedor HTTP configurado', provedor.configurado() === true);
  const blob = new Blob([new Uint8Array([1, 2, 3, 4])], { type: 'audio/webm' });
  const mus = await provedor.identificar(blob);
  ok('provedor envia POST multiparte', visto && visto.url === 'https://musica.exemplo.test/identificar' && visto.opts.method === 'POST' && visto.opts.body instanceof FormData);
  ok('provedor usa chave no cabeçalho', visto && visto.opts.headers.Authorization === 'Bearer chave-musica-secreta');
  ok('provedor normaliza título e artista', mus && mus.titulo === 'Evidências' && mus.artista === 'Chitãozinho & Xororó', mus);

  const erroHttp = R.criarProvedorHttp({
    url: 'https://musica.exemplo.test/identificar', chave: 'k',
    fetcher: async () => ({ ok: false, status: 500, json: async () => ({}) })
  });
  ok('erro HTTP vira null', (await erroHttp.identificar(blob)) === null);
  const semTitulo = R.criarProvedorHttp({
    url: 'https://musica.exemplo.test/identificar', chave: 'k',
    fetcher: async () => ({ ok: true, status: 200, json: async () => ({ artista: 'Alguém' }) })
  });
  ok('resposta sem título vira null', (await semTitulo.identificar(blob)) === null);

  /* 3. Fluxo do comando: honesto sem provedor, identificado e desconhecido. */
  const registros = [];
  let capturou = 0;
  const semProvedor = R.criarFluxoMusica({
    provedor: null,
    capturar: () => { capturou++; return Promise.resolve(blob); },
    registrar: (t, d) => registros.push(t + ':' + d)
  });
  r = await semProvedor.executar();
  ok('sem provedor responde com honestidade', r.ok === false && r.motivo === 'sem-provedor' && /não tenho provedor de música configurado/i.test(r.fala), r);
  ok('sem provedor não abre o microfone', capturou === 0 && semProvedor.estado() === 'sem-provedor');
  ok('sem provedor registra o motivo', registros.some((x) => x.includes('sem provedor configurado')));

  let vezes = 0;
  const fluxoOk = R.criarFluxoMusica({
    provedor: { identificar: async () => { vezes++; return mus; } },
    capturar: async () => blob,
    registrar: (t, d) => registros.push(t + ':' + d)
  });
  r = await fluxoOk.executar();
  ok('identifica e monta a fala', r.ok === true && r.fala === 'É Evidências, de Chitãozinho & Xororó.' && r.resultado.titulo === 'Evidências', r);
  ok('estado identificado no fluxo', fluxoOk.estado() === 'identificado' && vezes === 1);

  const fluxoNao = R.criarFluxoMusica({
    provedor: { identificar: async () => null },
    capturar: async () => blob,
    registrar: (t, d) => registros.push(t + ':' + d)
  });
  r = await fluxoNao.executar();
  ok('trecho desconhecido responde honesto', r.ok === false && r.motivo === 'desconhecido' && r.fala === 'Não reconheci a música.', r);
  ok('estado desconhecido', fluxoNao.estado() === 'desconhecido');

  const fluxoVazio = R.criarFluxoMusica({
    provedor: { identificar: async () => mus },
    capturar: async () => null,
    registrar: (t, d) => registros.push(t + ':' + d)
  });
  r = await fluxoVazio.executar();
  ok('captura vazia responde honesto', r.ok === false && r.motivo === 'captura' && /não consegui gravar um trecho/i.test(r.fala), r);

  const fluxoErro = R.criarFluxoMusica({
    provedor: { identificar: async () => { throw new Error('rede caiu'); } },
    capturar: async () => blob,
    registrar: (t, d) => registros.push(t + ':' + d)
  });
  r = await fluxoErro.executar();
  ok('erro do provedor não derruba o app', r.ok === false && r.motivo === 'erro' && /não consegui identificar a música agora/i.test(r.fala), r);

  let libera = null;
  const lento = R.criarFluxoMusica({
    provedor: { identificar: () => new Promise((res) => { libera = () => res(mus); }) },
    capturar: async () => blob
  });
  const p1 = lento.executar();
  await new Promise((res) => setTimeout(res, 10));
  const p2 = await lento.executar();
  ok('não abre duas escutas ao mesmo tempo', p2.ok === false && p2.motivo === 'ocupado', p2);
  libera();
  await p1;

  /* 4. Ligação no app: script carregado, campos em Ajustes, chave no cofre e comando de voz. */
  const raiz = path.join(__dirname, '..');
  const app = fs.readFileSync(path.join(raiz, 'app.js'), 'utf8');
  const html = fs.readFileSync(path.join(raiz, 'index.html'), 'utf8');
  const pkg = JSON.parse(fs.readFileSync(path.join(raiz, 'package.json'), 'utf8'));
  ok('index.html carrega reconhecimento_musica.js antes de app.js',
    html.indexOf('<script src="reconhecimento_musica.js"></script>') > 0
    && html.indexOf('<script src="reconhecimento_musica.js"></script>') < html.indexOf('<script src="app.js"></script>'));
  ok('pacote do PC inclui reconhecimento_musica.js', (pkg.build.files || []).includes('reconhecimento_musica.js'));
  ok('tela tem endereço e chave do provedor', html.includes('id="c-musica-url"') && html.includes('id="c-key-musica"') && html.includes('id="c-apagar-musica"'));
  ok('chave de música passa pelo cofre (CHAVES e CAMPOS_CHAVE)', /CHAVES = \{[^}]*musica: ''/.test(app) && /CAMPOS_CHAVE = \{[^}]*musica: '#c-key-musica'/.test(app));
  ok('app salva e carrega o endereço do provedor', app.includes("store.get('musica_url', '')") && app.includes("store.set('musica_url'"));
  const cmd = app.slice(app.indexOf('const pedeMusica ='), app.indexOf('\n', app.indexOf('if (pedeMusica)')));
  ok('comando de voz “que música é essa” existe', /\(\?:que\|qual\) \(\?:musica\|som\)/.test(cmd) && cmd.includes('reconhecerMusicaAgora()'));
  ok('sem provedor a função devolve null', /if \(!url \|\| !chave\) return null;/.test(app));
  const cap = app.slice(app.indexOf('async function capturarTrechoMusica'), app.indexOf('async function reconhecerMusicaAgora'));
  ok('captura limita o trecho e solta o microfone', cap.includes('Math.min(12000') && cap.includes('getTracks().forEach((t) => t.stop())') && cap.includes('MediaRecorder'));
  ok('fluxo do app registra e fala a resposta', app.includes('M.criarFluxoMusica(') && app.includes('await falar(r.fala);'));

  if (falhas) { console.log('\n' + falhas + ' falha(s).'); process.exit(1); }
  console.log('\nReconhecimento de música: cliente, provedor, fluxo e ligação no app verificados.');
})().catch((e) => { console.error(e); process.exit(1); });
