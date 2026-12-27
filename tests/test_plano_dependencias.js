'use strict';
/* Encadeamento de plano por dependência de resultado (plano.js). */
const assert = require('assert');
const P = require('../plano.js');

const ACOES = {
  buscar: { risco: 0, disp: ['android', 'desktop'] },
  abrir_app: { risco: 1, disp: ['android'] },
  falar: { risco: 0, disp: ['android', 'desktop'] }
};
const disp = ['buscar', 'abrir_app', 'falar'];

(async () => {
  // 1. Dependência explícita por id e por índice.
  let n = P.normalizar({
    objetivo: 'Abrir o que foi buscado',
    passos: [
      { acao: 'buscar', args: { termo: 'Spotify' } },
      { acao: 'abrir_app', args: { app: '{{p1.resultado}}' }, dependeDe: 'p1' }
    ]
  }, { acoes: ACOES, disponiveis: disp });
  assert.equal(n.ok, true);
  assert.deepEqual(n.plano.passos[1].dependencias, ['p1']);
  let vistos = [];
  let r = await P.executar(n.plano, {
    executar: async (p) => {
      vistos.push(p.acao + ':' + JSON.stringify(p.args));
      if (p.acao === 'buscar') return { recibo: { estado: 'ok', motivo: 'ok' }, info: 'Spotify', resultado: 'Spotify' };
      return { recibo: { estado: 'ok', motivo: 'aberto' } };
    }
  });
  assert.equal(r.status, 'concluido');
  assert.equal(r.ok, 2);
  assert.deepEqual(vistos, ['buscar:{"termo":"Spotify"}', 'abrir_app:{"app":"Spotify"}']);

  // 2. Dependência inferida pela interpolação em args.
  n = P.normalizar({
    objetivo: 'Falar o resultado',
    passos: [
      { acao: 'buscar', args: { termo: 'hora' } },
      { acao: 'falar', args: { texto: 'Agora são {{p1.info}}' } }
    ]
  }, { acoes: ACOES, disponiveis: disp });
  assert.equal(n.ok, true);
  assert.deepEqual(n.plano.passos[1].dependencias, ['p1']);
  vistos = [];
  r = await P.executar(n.plano, {
    executar: async (p) => {
      vistos.push(p.args && p.args.texto);
      if (p.acao === 'buscar') return { recibo: { estado: 'ok' }, info: '10:30' };
      return { recibo: { estado: 'ok' } };
    }
  });
  assert.equal(r.status, 'concluido');
  assert.deepEqual(vistos, [undefined, 'Agora são 10:30']);

  // 3. Dependência por índice numérico.
  n = P.normalizar({
    objetivo: 'Índice',
    passos: [
      { acao: 'buscar', args: { termo: 'x' } },
      { acao: 'falar', args: { texto: '{{1.resultado}}' }, dependeDe: [1] }
    ]
  }, { acoes: ACOES, disponiveis: disp });
  assert.equal(n.ok, true);
  assert.deepEqual(n.plano.passos[1].dependencias, ['p1']);

  // 4. Campo aninhado e tipo preservado quando a string é só o placeholder.
  n = P.normalizar({
    objetivo: 'Objeto',
    passos: [
      { acao: 'buscar', args: { termo: 'x' } },
      { acao: 'falar', args: { dados: '{{p1.resultado}}', misto: 'valor={{p1.resultado}}' } }
    ]
  }, { acoes: ACOES, disponiveis: disp });
  r = await P.executar(n.plano, {
    executar: async (p) => {
      if (p.acao === 'buscar') return { recibo: { estado: 'ok' }, resultado: { cidade: 'SP', hora: 10 } };
      assert.deepEqual(p.args.dados, { cidade: 'SP', hora: 10 });
      assert.equal(p.args.misto, 'valor={"cidade":"SP","hora":10}');
      return { recibo: { estado: 'ok' } };
    }
  });
  assert.equal(r.status, 'concluido');

  // 5. Campo aninhado explícito.
  n = P.normalizar({
    objetivo: 'Campo',
    passos: [
      { acao: 'buscar', args: { termo: 'x' } },
      { acao: 'falar', args: { texto: '{{p1.resultado.cidade}}' } }
    ]
  }, { acoes: ACOES, disponiveis: disp });
  vistos = [];
  r = await P.executar(n.plano, {
    executar: async (p) => {
      vistos.push(p.args && p.args.texto);
      if (p.acao === 'buscar') return { recibo: { estado: 'ok' }, resultado: { cidade: 'Rio' } };
      return { recibo: { estado: 'ok' } };
    }
  });
  assert.equal(r.status, 'concluido');
  assert.deepEqual(vistos, [undefined, 'Rio']);

  // 6. {{resultado}} usa o último resultado bem-sucedido.
  n = P.normalizar({
    objetivo: 'Último',
    passos: [
      { acao: 'buscar', args: { termo: 'a' } },
      { acao: 'buscar', args: { termo: 'b' } },
      { acao: 'falar', args: { texto: '{{resultado}}' } }
    ]
  }, { acoes: ACOES, disponiveis: disp });
  vistos = [];
  r = await P.executar(n.plano, {
    executar: async (p) => {
      vistos.push(p.args && p.args.texto);
      if (p.acao === 'buscar') return { recibo: { estado: 'ok' }, info: p.args.termo.toUpperCase() };
      return { recibo: { estado: 'ok' } };
    }
  });
  assert.equal(r.status, 'concluido');
  assert.deepEqual(vistos, [undefined, undefined, 'B']);

  // 7. Dependência que falha pula a etapa seguinte e para o plano.
  n = P.normalizar({
    objetivo: 'Falha',
    passos: [
      { acao: 'buscar', args: { termo: 'x' } },
      { acao: 'falar', args: { texto: '{{p1.resultado}}' } }
    ]
  }, { acoes: ACOES, disponiveis: disp });
  vistos = [];
  r = await P.executar(n.plano, {
    executar: async (p) => {
      vistos.push(p.acao);
      return { recibo: { estado: 'falhou', motivo: 'sem rede' } };
    }
  });
  assert.equal(r.status, 'falhou');
  assert.equal(r.executados, 1);
  assert.deepEqual(vistos, ['buscar']);
  assert.equal(r.passos.length, 1);

  // 8. Campo inexistente na dependência falha antes de executar.
  n = P.normalizar({
    objetivo: 'Campo ruim',
    passos: [
      { acao: 'buscar', args: { termo: 'x' } },
      { acao: 'falar', args: { texto: '{{p1.resultado.cidade}}' } }
    ]
  }, { acoes: ACOES, disponiveis: disp });
  vistos = [];
  r = await P.executar(n.plano, {
    executar: async (p) => {
      vistos.push(p.acao);
      if (p.acao === 'buscar') return { recibo: { estado: 'ok' }, resultado: { hora: 10 } };
      return { recibo: { estado: 'ok' } };
    }
  });
  assert.equal(r.status, 'falhou');
  assert.deepEqual(vistos, ['buscar']);
  assert.match(r.passos[1].motivo, /campo inexistente/);

  // 9. Dependência inválida na normalização.
  assert.equal(P.normalizar({
    objetivo: 'x',
    passos: [{ acao: 'buscar' }, { acao: 'falar', dependeDe: 'p9' }]
  }, { acoes: ACOES, disponiveis: disp }).ok, false);
  assert.equal(P.normalizar({
    objetivo: 'x',
    passos: [{ acao: 'buscar', dependeDe: 'p2' }, { acao: 'falar' }]
  }, { acoes: ACOES, disponiveis: disp }).ok, false, 'dependência para etapa posterior é recusada');
  assert.equal(P.normalizar({
    objetivo: 'x',
    passos: [{ acao: 'buscar', dependeDe: 'p1' }]
  }, { acoes: ACOES, disponiveis: disp }).ok, false, 'dependência de si mesmo é recusada');

  // 10. Múltiplas dependências.
  n = P.normalizar({
    objetivo: 'Várias',
    passos: [
      { acao: 'buscar', args: { termo: 'a' } },
      { acao: 'buscar', args: { termo: 'b' } },
      { acao: 'falar', args: { texto: '{{p1.resultado}} e {{p2.resultado}}' }, dependeDe: ['p1', 'p2'] }
    ]
  }, { acoes: ACOES, disponiveis: disp });
  assert.equal(n.ok, true);
  assert.deepEqual(n.plano.passos[2].dependencias, ['p1', 'p2']);
  vistos = [];
  r = await P.executar(n.plano, {
    executar: async (p) => {
      vistos.push(p.acao);
      if (p.acao === 'buscar') return { recibo: { estado: 'ok' }, resultado: p.args.termo.toUpperCase() };
      return { recibo: { estado: 'ok' } };
    }
  });
  assert.equal(r.status, 'concluido');
  assert.equal(r.ok, 3);

  // 11. Incerteza não confirmada bloqueia a dependente.
  n = P.normalizar({
    objetivo: 'Incerto',
    passos: [
      { acao: 'buscar', args: { termo: 'x' } },
      { acao: 'falar', args: { texto: '{{p1.resultado}}' } }
    ]
  }, { acoes: ACOES, disponiveis: disp });
  r = await P.executar(n.plano, {
    executar: async (p) => ({ recibo: { estado: 'incerto', motivo: 'sem confirmação' } }),
    confirmarIncerteza: async () => false
  });
  assert.equal(r.status, 'pausado');
  assert.equal(r.executados, 1);
  assert.equal(r.passos.length, 1);

  console.log('test_plano_dependencias: 22 verificações aprovadas');
})().catch((e) => { console.error(e); process.exit(1); });
