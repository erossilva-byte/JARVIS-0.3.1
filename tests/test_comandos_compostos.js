'use strict';
const C = require('../comandos_compostos.js');
let falhas = 0, total = 0;
function ok(n, c, d) { total++; if (c) console.log('OK: ' + n); else { falhas++; console.log('FALHA: ' + n + (d !== undefined ? ' -> ' + JSON.stringify(d) : '')); } }

/* 1. Contrato antigo preservado. */
const r = C.dividir('abre a visão e lê a tela');
ok('divide em 2', r.length === 2, r);
ok('primeiro abrir-visao', r[0].comando === 'abrir-visao', r[0]);
ok('segundo ler-tela', r[1].comando === 'ler-tela', r[1]);
ok('ehComposto true', C.ehComposto('abre a visão e lê a tela') === true);
ok('simples nao composto', C.ehComposto('abrir arquivos') === false);
ok('vazio', C.dividir('').length === 0);
ok('classificar desconhecido', C.classificar('faz algo estranho').comando === 'desconhecido');

/* 2. Frases locais ampliadas: cada comando tem verbo, frase canônica e é reconhecido. */
const esperados = {
  'desfazer': ['desfazer', 'desfazer a última ação', 'voltar atrás'],
  'ler-tela': ['leia a tela', 'lê a tela', 'descreva a tela'],
  'ler-notificacoes': ['ler as notificações', 'leia as notificações'],
  'continuar-musica': ['continuar a música', 'retomar a música', 'reproduzir a música'],
  'pausar-musica': ['pausar a música', 'pause a música', 'parar a música'],
  'proxima-musica': ['próxima música', 'avançar a música', 'pular faixa'],
  'musica-anterior': ['música anterior', 'voltar a música', 'faixa anterior'],
  'volume-aumentar': ['aumentar o volume', 'aumentar volume', 'subir o volume'],
  'volume-diminuir': ['diminuir o volume', 'baixar o volume'],
  'silenciar': ['silenciar o volume', 'mutar o volume'],
  'ligar-lanterna': ['acender a lanterna', 'ligar a lanterna', 'ativar a lanterna'],
  'desligar-lanterna': ['desligar a lanterna', 'apagar a lanterna'],
  'abrir-painel-notificacoes': ['abrir o painel de notificações', 'abrir notificações'],
  'abrir-config-rapidas': ['abrir configurações rápidas', 'abrir ajustes rápidos'],
  'abrir-painel': ['abrir o painel', 'abrir painel'],
  'voltar-tela': ['pressione voltar', 'voltar para a tela'],
  'tela-inicial': ['ir para a tela inicial'],
  'hora': ['que horas são', 'que horas são?'],
  'data-hoje': ['que dia é hoje', 'data de hoje'],
  'estado-dispositivo': ['qual o estado do dispositivo', 'como está a bateria'],
  'listar-tarefas': ['listar minhas tarefas', 'minhas tarefas'],
  'abrir-academia': ['modo academia', 'abre o modo academia', 'abrir o modo academia', 'academia'],
  'modo-offline': ['ativar modo offline'],
  'modo-online': ['desativar modo offline']
};
for (const cmd of Object.keys(esperados)) {
  const frase = C.fraseLocal(cmd);
  ok('frase local existe: ' + cmd, typeof frase === 'string' && frase.length > 0, frase);
  const cls = C.classificar(frase);
  ok('frase canônica classifica como ' + cmd, cls && cls.comando === cmd && C.fraseLocal(cls.comando) === frase, cls);
  for (const variante of esperados[cmd]) {
    const v = C.classificar(variante);
    ok('variante “' + variante + '” → ' + cmd, v && v.comando === cmd, v);
  }
}
ok('toda chave de FRASES_LOCAIS tem variante testada', Object.keys(C.FRASES_LOCAIS).every((k) => Object.prototype.hasOwnProperty.call(esperados, k)));
ok('todo VERBO com frase local aparece em FRASES_LOCAIS', C.VERBOS.every((v) => C.fraseLocal(v.cmd) !== null || ['abrir-visao', 'abrir-arquivos', 'tocar-musica'].includes(v.cmd)), C.VERBOS.map((v) => v.cmd));
ok('VERBOS é exportado e tem os comandos antigos', Array.isArray(C.VERBOS) && C.VERBOS.some((v) => v.cmd === 'abrir-visao') && C.VERBOS.some((v) => v.cmd === 'ler-tela'));

/* 3. Comandos sem frase local continuam protegidos: null e não executam. */
ok('abrir visão segue sem frase local', C.fraseLocal('abrir-visao') === null);
ok('abrir arquivos segue sem frase local', C.fraseLocal('abrir-arquivos') === null);
ok('tocar música segue sem frase local', C.fraseLocal('tocar-musica') === null);
ok('classificar abrir visão', C.classificar('abra a câmera').comando === 'abrir-visao');
ok('classificar abrir arquivos', C.classificar('abrir arquivos').comando === 'abrir-arquivos');
ok('classificar tocar música', C.classificar('tocar música').comando === 'tocar-musica');
ok('comando desconhecido não tem frase local', C.fraseLocal('desconhecido') === null && C.fraseLocal('abrir-visao') === null);
ok('texto composto com comando sem frase não passa em todas as frases', (() => {
  const partes = C.dividir('pausar a música e tocar música');
  return partes.length === 2 && partes.every((p) => p.comando !== 'desconhecido') && partes.some((p) => C.fraseLocal(p.comando) === null);
})());

/* 4. Separação e variações de escrita. */
let rr = C.dividir('pausar a música e continuar a música');
ok('divide pausar e continuar', rr.length === 2 && rr[0].comando === 'pausar-musica' && rr[1].comando === 'continuar-musica', rr);
rr = C.dividir('acender a lanterna, aumentar o volume; desligar a lanterna');
ok('divide por vírgula e ponto e vírgula', rr.length === 3 && rr[0].comando === 'ligar-lanterna' && rr[1].comando === 'volume-aumentar' && rr[2].comando === 'desligar-lanterna', rr);
rr = C.dividir('pressione voltar depois ir para a tela inicial');
ok('divide por “depois”', rr.length === 2 && rr[0].comando === 'voltar-tela' && rr[1].comando === 'tela-inicial', rr);
rr = C.dividir('desfazer e pausar a música');
ok('divide desfazer e mídia', rr.length === 2 && rr[0].comando === 'desfazer' && rr[1].comando === 'pausar-musica', rr);
rr = C.dividir('PRÓXIMA MÚSICA E AUMENTAR O VOLUME');
ok('ignora caixa e acento', rr.length === 2 && rr[0].comando === 'proxima-musica' && rr[1].comando === 'volume-aumentar', rr);
rr = C.dividir('próxima música e qual o estado do dispositivo');
ok('divide mídia e estado do aparelho', rr.length === 2 && rr[0].comando === 'proxima-musica' && rr[1].comando === 'estado-dispositivo', rr);
ok('frase simples com “e” no meio não é composta', C.ehComposto('abrir arquivos') === false && C.ehComposto('desligar a lanterna') === false);
ok('“que dia é hoje” não divide no é', C.dividir('que dia é hoje').length === 1 && C.dividir('que dia é hoje')[0].comando === 'data-hoje', C.dividir('que dia é hoje'));
ok('saudação ou ruído não viram comando', C.classificar('bom dia jarvis').comando === 'desconhecido');
ok('“próximo compromisso” não vira próxima música', C.classificar('próximo compromisso').comando === 'desconhecido', C.classificar('próximo compromisso'));
ok('“pausa” sem objeto não vira pausar música', C.classificar('pausa').comando !== 'pausar-musica', C.classificar('pausa'));

/* 5. Contrato com o app: toda frase local é texto não vazio e sem comando repetido com frase diferente. */
const vistas = new Map();
let duplicadas = 0;
for (const cmd of Object.keys(C.FRASES_LOCAIS)) {
  const frase = C.FRASES_LOCAIS[cmd].trim().toLowerCase();
  if (vistas.has(frase) && vistas.get(frase) !== cmd) duplicadas++;
  vistas.set(frase, cmd);
}
ok('nenhuma frase local repetida entre comandos', duplicadas === 0);
ok('app.js passa cada frase por comandoRapido', (() => {
  const fs = require('fs');
  const path = require('path');
  const app = fs.readFileSync(path.join(__dirname, '..', 'app.js'), 'utf8');
  return app.includes('CC.fraseLocal(p.comando)') && app.includes('await comandoRapido(frases[i])') && app.includes('frases.every(Boolean)');
})());

if (falhas) { console.log('\n' + falhas + ' falha(s).'); process.exit(1); }
console.log('\nComandos compostos: ' + total + ' verificações aprovadas.');
