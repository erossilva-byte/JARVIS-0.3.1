/* J.A.R.V.I.S. Nova — supervisor de tarefas com checkpoint (puro).

   Mantém uma lista de tarefas, cada uma com passos e um índice de checkpoint
   (último passo concluído). Permite pausar, retomar do checkpoint, marcar
   passo concluído, listar pendentes e resumir. Sem DOM, rede ou aparelho.
*/
(function (raiz, fabrica) {
  const api = fabrica();
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  if (raiz) raiz.SupervisorTarefas = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  const ESTADOS = ['pendente', 'em_execucao', 'pausada', 'concluida', 'cancelada', 'falhou'];

  function criarSupervisor() {
    return { tarefas: [], ordem: [] };
  }

  function _achar(sup, id) {
    return (sup.tarefas || []).find((t) => t && t.id === id) || null;
  }

  function adicionar(sup, tarefa) {
    const t = Object.assign({}, tarefa || {});
    if (!t.id) t.id = 't' + (sup.tarefas.length + 1);
    if (!t.estado) t.estado = 'pendente';
    if (!Array.isArray(t.passos)) t.passos = [];
    if (typeof t.checkpoint !== 'number') t.checkpoint = -1;
    if (sup.tarefas.some((x) => x.id === t.id)) {
      // substitui
      sup.tarefas = sup.tarefas.map((x) => x.id === t.id ? t : x);
    } else {
      sup.tarefas.push(t);
      sup.ordem.push(t.id);
    }
    return sup;
  }

  function pausar(sup, id) {
    const t = _achar(sup, id);
    if (!t) return { ok: false, motivo: 'nao-encontrada' };
    if (t.estado === 'concluida' || t.estado === 'cancelada') {
      return { ok: false, motivo: 'estado-final' };
    }
    t.estado = 'pausada';
    return { ok: true, tarefa: t };
  }

  function retomar(sup, id) {
    const t = _achar(sup, id);
    if (!t) return { ok: false, motivo: 'nao-encontrada' };
    if (t.estado === 'concluida' || t.estado === 'cancelada') {
      return { ok: false, motivo: 'estado-final' };
    }
    t.estado = 'em_execucao';
    return { ok: true, tarefa: t, aPartirDe: t.checkpoint + 1 };
  }

  function marcarPasso(sup, id, indice) {
    const t = _achar(sup, id);
    if (!t) return { ok: false, motivo: 'nao-encontrada' };
    const i = Number(indice);
    if (!Number.isInteger(i) || i < 0 || i >= t.passos.length) {
      return { ok: false, motivo: 'indice-invalido' };
    }
    t.checkpoint = Math.max(t.checkpoint, i);
    if (t.checkpoint >= t.passos.length - 1) {
      t.estado = 'concluida';
    }
    return { ok: true, tarefa: t, checkpoint: t.checkpoint };
  }

  function checkpoint(sup, id) {
    const t = _achar(sup, id);
    if (!t) return null;
    return {
      tarefaId: t.id,
      estado: t.estado,
      checkpoint: t.checkpoint,
      total: t.passos.length,
      proximoPasso: t.checkpoint + 1
    };
  }

  function pendentes(sup) {
    return (sup.tarefas || []).filter((t) => t.estado !== 'concluida' && t.estado !== 'cancelada');
  }

  function cancelar(sup, id) {
    const t = _achar(sup, id);
    if (!t) return { ok: false, motivo: 'nao-encontrada' };
    t.estado = 'cancelada';
    return { ok: true, tarefa: t };
  }

  function resumo(sup) {
    const ts = sup.tarefas || [];
    const cont = (e) => ts.filter((t) => t.estado === e).length;
    return {
      total: ts.length,
      pendentes: cont('pendente'),
      em_execucao: cont('em_execucao'),
      pausadas: cont('pausada'),
      concluidas: cont('concluida'),
      canceladas: cont('cancelada'),
      falhadas: cont('falhou')
    };
  }

  return {
    criarSupervisor: criarSupervisor,
    adicionar: adicionar,
    pausar: pausar,
    retomar: retomar,
    marcarPasso: marcarPasso,
    checkpoint: checkpoint,
    pendentes: pendentes,
    cancelar: cancelar,
    resumo: resumo,
    ESTADOS: ESTADOS
  };
});