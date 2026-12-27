'use strict';
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const S = require('../memoria_sugestoes.js');
let ok = 0;
const t = (nome, fn) => { try { fn(); ok++; console.log('OK: ' + nome); } catch (e) { console.error('FALHOU: ' + nome + ' — ' + e.message); process.exitCode = 1; } };

t('extrai fatos declarados em primeira pessoa', () => {
  assert.deepStrictEqual(S.extrair('Eu gosto de café sem açúcar.'), ['gosto de café sem açúcar']);
  assert.deepStrictEqual(S.extrair('Jarvis, eu moro em Recife.'), ['moro em Recife']);
  assert.deepStrictEqual(S.extrair('eu prefiro respostas curtas'), ['prefiro respostas curtas']);
  assert.deepStrictEqual(S.extrair('meu aniversário é 5 de maio'), ['aniversário é 5 de maio']);
  assert.deepStrictEqual(S.extrair('Eu trabalho como professor'), ['trabalho como professor']);
});

t('não sugere perguntas, ordens nem frases de terceiros', () => {
  assert.deepStrictEqual(S.extrair('eu gosto de pizza?'), []);
  assert.deepStrictEqual(S.extrair('abrir spotify'), []);
  assert.deepStrictEqual(S.extrair('você gosta de música'), []);
  assert.deepStrictEqual(S.extrair('ela mora em São Paulo'), []);
  assert.deepStrictEqual(S.extrair('lembre que eu gosto de café'), []);
  assert.deepStrictEqual(S.extrair('desfazer a última ação'), []);
});

t('ignora conteúdo sensível', () => {
  assert.deepStrictEqual(S.extrair('minha senha é 1234'), []);
  assert.deepStrictEqual(S.extrair('meu token de acesso é abc'), []);
  assert.deepStrictEqual(S.extrair('meu cpf é 000'), []);
});

t('sugerir guarda pendente, evita duplicata e respeita o limite', () => {
  const m = {};
  const sug = S.criarSugestoes({ armazenamento: m, maximo: 2 });
  const r1 = sug.sugerir('Eu gosto de café');
  assert.strictEqual(r1.adicionadas.length, 1);
  assert.strictEqual(r1.adicionadas[0].texto, 'gosto de café');
  const dup = sug.sugerir('eu gosto de café');
  assert.strictEqual(dup.adicionadas.length, 0, 'mesmo fato não entra duas vezes');
  sug.sugerir('eu moro em Recife');
  sug.sugerir('eu prefiro respostas curtas');
  assert.strictEqual(sug.listar().length, 2, 'limite de pendentes respeitado');
  assert.strictEqual(sug.listar()[1].texto, 'prefiro respostas curtas');
});

t('aceitar e recusar removem a pendente; recusada não volta', () => {
  const dados = {};
  const m = { getItem: (k) => (k in dados ? dados[k] : null), setItem: (k, v) => { dados[k] = String(v); } };
  const sug = S.criarSugestoes({ armazenamento: m });
  const item = sug.sugerir('eu estudo engenharia').adicionadas[0];
  const aceito = sug.aceitar(item.id);
  assert.strictEqual(aceito.ok, true);
  assert.strictEqual(aceito.item.texto, 'estudo engenharia');
  assert.strictEqual(sug.listar().length, 0);
  const item2 = sug.sugerir('eu gosto de jazz').adicionadas[0];
  assert.strictEqual(sug.recusar(item2.id).ok, true);
  const denovo = sug.sugerir('Eu gosto de jazz.');
  assert.strictEqual(denovo.adicionadas.length, 0, 'fato recusado não é sugerido de novo');
  // Persistência: outra instância com o mesmo armazenamento vê o mesmo estado.
  const sug2 = S.criarSugestoes({ armazenamento: m });
  assert.strictEqual(sug2.sugerir('eu gosto de jazz').adicionadas.length, 0);
});

t('app integra sugestões como revisão explícita (voz + turno)', () => {
  const raiz = path.join(__dirname, '..');
  const app = fs.readFileSync(path.join(raiz, 'app.js'), 'utf8');
  const html = fs.readFileSync(path.join(raiz, 'index.html'), 'utf8');
  assert.ok(html.includes('<script src="memoria_sugestoes.js"></script>'), 'index.html carrega memoria_sugestoes.js');
  assert.ok(html.indexOf('<script src="memoria_sugestoes.js">') < html.indexOf('<script src="app.js">'), 'vem antes de app.js');
  assert.ok(app.includes('JarvisMemoriaSugestoes.criarSugestoes'), 'app.js instancia o módulo');
  assert.ok(app.includes('SUGESTOES_MEMORIA.sugerir(texto)'), 'turno extrai sugestões');
  assert.ok(app.includes('SUGESTOES_MEMORIA.aceitar'), 'aceite explícito cria a nota');
  assert.ok(app.includes('SUGESTOES_MEMORIA.recusar'), 'recusa explícita descarta');
  assert.ok(app.includes('aceitar|aceite|guardar|guarde|aprovar|aprove'), 'comando de voz de aceite existe');
});

console.log('\ntest_memoria_sugestoes: ' + ok + ' verificações aprovadas');
if (process.exitCode) process.exit(process.exitCode);
