/* J.A.R.V.I.S. Nova — política de motor de ativação (KWS/OpenWakeWord/Whisper).

   Decide qual motor de palavra de ativação usar, sem depender de aparelho:
   KWS embutido, OpenWakeWord (ONNX local), Whisper local ou Whisper em nuvem.
   Respeita preferência do usuário, modo somente local, economia (bateria baixa
   / modo essencial) e avisa quando o áudio sai do aparelho.
*/
(function (raiz, fabrica) {
  const api = fabrica();
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  if (raiz) raiz.MotorAtivacao = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  const ROTAS = ['kws', 'openwakeword', 'whisper-local', 'whisper-nuvem', 'nenhum'];

  function decidirMotor(ajustes, aparelho) {
    ajustes = ajustes || {};
    aparelho = aparelho || {};

    const preferencia = String(ajustes.motor_ativacao || ajustes.motorAtivacao || 'auto').toLowerCase();
    const kws = !!aparelho.kwsDisponivel;
    const oww = !!aparelho.openwakewordDisponivel;
    const whisperLocal = !!aparelho.whisperLocalDisponivel;
    const whisperNuvem = !!aparelho.whisperNuvemDisponivel;
    const somenteLocal = !!(ajustes.somenteLocal || aparelho.somenteLocal);
    const bateriaBaixa = !!aparelho.bateriaBaixa;
    const modoEssencial = !!aparelho.modoEssencial;
    const redeMovel = !!aparelho.redeMovel;

    let rota = 'nenhum';
    let motivo = '';
    let avisoNuvem = false;
    let saiDoAparelho = false;

    const prefMap = {
      kws: 'kws', openwakeword: 'openwakeword',
      whisper: 'whisper', 'whisper-local': 'whisper-local',
      'whisper-nuvem': 'whisper-nuvem', local: 'kws'
    };

    if (preferencia !== 'auto' && prefMap[preferencia]) {
      const want = prefMap[preferencia];
      if (want === 'kws' && kws) { rota = 'kws'; motivo = 'preferencia-usuario'; }
      else if (want === 'openwakeword' && oww) { rota = 'openwakeword'; motivo = 'preferencia-usuario'; }
      else if (want === 'whisper-local' && whisperLocal) { rota = 'whisper-local'; motivo = 'preferencia-usuario'; }
      else if (want === 'whisper-nuvem' && whisperNuvem) { rota = 'whisper-nuvem'; motivo = 'preferencia-usuario'; avisoNuvem = true; saiDoAparelho = true; }
      else if (want === 'whisper') {
        if (whisperLocal) { rota = 'whisper-local'; motivo = 'preferencia-usuario'; }
        else if (whisperNuvem && !somenteLocal) { rota = 'whisper-nuvem'; motivo = 'preferencia-usuario'; avisoNuvem = true; saiDoAparelho = true; }
      }
    }

    if (rota === 'nenhum') {
      const economia = somenteLocal || modoEssencial || bateriaBaixa;
      if (economia) {
        if (kws) { rota = 'kws'; motivo = 'economia-local'; }
        else if (oww) { rota = 'openwakeword'; motivo = 'economia-local'; }
        else if (whisperLocal) { rota = 'whisper-local'; motivo = 'economia-local'; }
        else { rota = 'nenhum'; motivo = 'sem-motor-local'; }
      } else {
        if (oww) { rota = 'openwakeword'; motivo = 'qualidade'; }
        else if (kws) { rota = 'kws'; motivo = 'disponivel'; }
        else if (whisperLocal) { rota = 'whisper-local'; motivo = 'disponivel'; }
        else if (whisperNuvem) { rota = 'whisper-nuvem'; motivo = 'nuvem'; avisoNuvem = true; saiDoAparelho = true; }
        else { rota = 'nenhum'; motivo = 'sem-motor'; }
      }
    }

    if (somenteLocal && rota === 'whisper-nuvem') {
      if (whisperLocal) { rota = 'whisper-local'; motivo = 'somente-local'; avisoNuvem = false; saiDoAparelho = false; }
      else if (kws) { rota = 'kws'; motivo = 'somente-local'; avisoNuvem = false; saiDoAparelho = false; }
      else if (oww) { rota = 'openwakeword'; motivo = 'somente-local'; avisoNuvem = false; saiDoAparelho = false; }
      else { rota = 'nenhum'; motivo = 'somente-local-sem-motor'; avisoNuvem = false; saiDoAparelho = false; }
    }

    if (saiDoAparelho && redeMovel) { avisoNuvem = true; }

    return {
      rota: rota,
      motivo: motivo,
      avisoNuvem: !!avisoNuvem,
      saiDoAparelho: !!saiDoAparelho,
      economia: !!(somenteLocal || modoEssencial || bateriaBaixa)
    };
  }

  return { decidirMotor: decidirMotor, ROTAS: ROTAS };
});