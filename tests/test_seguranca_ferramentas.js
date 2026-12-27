'use strict';
// Segurança de ferramentas (roteiro, Fase 3): URL, limite de taxa, laço e
// integração com plano.js/sistema.js/hermes.js.
const assert = require('assert');
const SEG = require('../seguranca_ferramentas.js');
const P = require('../plano.js');
const Hermes = require('../hermes.js');

let falhas = 0;
function ok(nome, condicao, detalhe) {
  if (condicao) console.log('OK: ' + nome);
  else { falhas++; console.log('FALHA: ' + nome + (detalhe !== undefined ? ' -> ' + JSON.stringify(detalhe) : '')); }
}

/* ---------- urlSegura ---------- */
ok('https pública passa', SEG.urlSegura('https://exemplo.com/pagina').ok);
ok('http pública passa', SEG.urlSegura('http://exemplo.com').ok);
ok('file: recusada', !SEG.urlSegura('file:///etc/passwd').ok);
ok('javascript: recusada', !SEG.urlSegura('javascript:alert(1)').ok);
ok('credenciais na URL recusadas', !SEG.urlSegura('https://user:senha@exemplo.com').ok);
ok('metadados de nuvem recusados', !SEG.urlSegura('http://169.254.169.254/latest/meta-data').ok);
ok('metadata.google.internal recusado', !SEG.urlSegura('http://metadata.google.internal/').ok);
ok('localhost recusado por padrão', !SEG.urlSegura('http://localhost:8080/').ok);
ok('127.0.0.1 recusado por padrão', !SEG.urlSegura('http://127.0.0.1/').ok);
ok('IPv4 decimal vira 127.0.0.1 e é recusado', !SEG.urlSegura('http://2130706433/').ok);
ok('10.0.0.5 recusado por padrão', !SEG.urlSegura('http://10.0.0.5/').ok);
ok('192.168.1.10 recusado por padrão', !SEG.urlSegura('http://192.168.1.10/').ok);
ok('172.16.0.1 recusado por padrão', !SEG.urlSegura('http://172.16.0.1/').ok);
ok('IPv6 ::1 recusado por padrão', !SEG.urlSegura('http://[::1]/').ok);
ok('IPv6 fe80::1 recusado por padrão', !SEG.urlSegura('http://[fe80::1]/').ok);
ok('IPv4 mapeado em IPv6 recusado', !SEG.urlSegura('http://[::ffff:127.0.0.1]/').ok);
ok('privado permitido quando pedido', SEG.urlSegura('http://192.168.1.10/', { permitirPrivados: true }).ok);
ok('metadados continuam bloqueados com permitirPrivados', !SEG.urlSegura('http://169.254.169.254/', { permitirPrivados: true }).ok);
ok('URL vazia/inválida/la grande recusadas', !SEG.urlSegura('').ok && !SEG.urlSegura('não é url').ok && !SEG.urlSegura('https://a.com/' + 'x'.repeat(2100)).ok);

/* ---------- limitador de taxa ---------- */
let relogio = 1000;
const lim = SEG.criarLimitadorTaxa({ capacidade: 3, janelaMs: 1000, agora: () => relogio });
ok('3 primeiras chamadas passam', lim.permite('calc') && lim.permite('calc') && lim.permite('calc'));
ok('4ª chamada é barrada', lim.permite('calc') === false);
ok('outra chave não é afetada', lim.permite('hora') === true);
relogio += 1000;
ok('depois da janela volta a permitir', lim.permite('calc') === true);

/* ---------- guarda de ciclo ---------- */
const guarda = SEG.criarGuardaCiclo({ maxRepeticoes: 2, janelaMs: 1000, agora: () => relogio });
ok('1ª chamada ok', guarda.verificar('calc', { a: 1, b: 2 }).ok);
ok('2ª chamada idêntica ok', guarda.verificar('calc', { b: 2, a: 1 }).ok);
ok('3ª chamada idêntica barrada', guarda.verificar('calc', { a: 1, b: 2 }).ok === false);
ok('argumentos diferentes passam', guarda.verificar('calc', { a: 2, b: 2 }).ok);
relogio += 2000;
ok('depois da janela, repete sem barrar', guarda.verificar('calc', { a: 1, b: 2 }).ok);

/* ---------- integração: plano.js não executa a 3ª etapa idêntica ---------- */
(async () => {
  const plano = {
    objetivo: 'Laço',
    passos: [
      { id: 'p1', acao: 'hora', args: {} },
      { id: 'p2', acao: 'hora', args: {} },
      { id: 'p3', acao: 'hora', args: {} }
    ]
  };
  let chamadas = 0;
  const r = await P.executar(plano, {
    executar: async () => { chamadas++; return { recibo: { estado: 'ok', motivo: 'ok' } }; }
  });
  ok('plano com 3 etapas idênticas para na 3ª sem executar', r.status === 'falhou' && chamadas === 2, { status: r.status, chamadas });
  ok('motivo fala em laço', /laço/.test((r.ultimo && r.ultimo.motivo) || ''), r.ultimo);

  /* ---------- integração: Hermes recusa URL perigosa vinda do modelo ---------- */
  const acoes = { abrir_link: { risco: 1 } };
  const bom = Hermes.validarDecisao({ fala: 'Abrindo.', acao: { nome: 'abrir_link', args: { url: 'https://exemplo.com' } } }, { acoes, disponiveis: ['abrir_link'] });
  ok('Hermes mantém URL pública', !!bom.acao && !bom.aviso, bom);
  const ruim = Hermes.validarDecisao({ fala: 'Abrindo.', acao: { nome: 'abrir_link', args: { url: 'http://169.254.169.254/' } } }, { acoes, disponiveis: ['abrir_link'] });
  ok('Hermes descarta ação com URL de metadados', ruim.acao === null && /url-bloqueada/.test(ruim.aviso || ''), ruim);
  const esq = Hermes.validarDecisao({ fala: 'Abrindo.', acao: { nome: 'abrir_link', args: { url: 'file:///etc/passwd' } } }, { acoes, disponiveis: ['abrir_link'] });
  ok('Hermes descarta ação com protocolo perigoso', esq.acao === null && /url-bloqueada/.test(esq.aviso || ''), esq);
  const local = Hermes.validarDecisao({ fala: 'Abrindo.', acao: { nome: 'abrir_link', args: { url: 'http://192.168.0.10/' } } }, { acoes, disponiveis: ['abrir_link'] });
  ok('Hermes não bloqueia endereço local (casa inteligente)', !!local.acao && !local.aviso, local);

  if (falhas) { console.log('\n' + falhas + ' falha(s).'); process.exit(1); }
  console.log('\nSegurança de ferramentas: URL, taxa, laço e integrações verificados.');
})();
