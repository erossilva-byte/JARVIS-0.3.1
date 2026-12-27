'use strict';
/* Contrato estático (Fase A): toda ação solicitada tem executor real e o resultado
   (sucesso/falha) é exibido no chat e falado. Cobre A2 e A4 do roteiro. */
const assert = require('assert');
const fs = require('fs');
const path = require('path');

const raiz = path.join(__dirname, '..');
const app = fs.readFileSync(path.join(raiz, 'app.js'), 'utf8');

// 1. O turno executa a ação validada via executarSeguro (executor real).
assert.ok(app.includes('const res = await executarSeguro(r.acao);'),
  'turno não executa a ação via executarSeguro');

// 2. Resultado nulo (ação cancelada) é anunciado, não silenciado.
assert.ok(app.includes("await falar('Ação cancelada.'"),
  'resultado nulo (cancelado) não é falado');

// 3. Fallback de resultado quando não há fala direta da ação.
assert.ok(app.includes('const textoResultado ='),
  'fallback de texto de resultado ausente');

// 4. O resultado do fallback é falado (e exibido no chat).
assert.ok(app.includes('await falar(textoResultado, false'),
  'resultado do fallback não é falado');

// 5. Falha é anunciada com motivo.
assert.ok(app.includes("'A ação falhou.'"),
  'falha da ação não é anunciada');

// 6. Bloqueio é anunciado.
assert.ok(app.includes("'Ação bloqueada.'"),
  'bloqueio da ação não é anunciado');

// 7. Execução bem-sucedida sem fala nem info é anunciada.
assert.ok(app.includes("'Ação executada.'"),
  'sucesso sem detalhe não é anunciado');

console.log('test_execucao_resultado: OK');
