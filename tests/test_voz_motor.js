'use strict';
/* Testes do motor de voz com sinais sintéticos: mesma "voz", outra "voz", ruído,
   clipping, pausas e identificação entre perfis. Não substitui teste com microfone. */
const V = require('../voz_motor.js');

let falhas = 0;
function ok(nome, cond, det) {
  if (cond) console.log('OK: ' + nome);
  else { falhas++; console.log('FALHA: ' + nome + (det !== undefined ? ' -> ' + det : '')); }
}

function ruido(n) {
  let s = 123456789;
  return () => { s = (1103515245 * s + 12345) & 0x7fffffff; return (s / 0x3fffffff) - 1; };
}

/* Voz sintética: harmônicos com envelope de formantes, vibrato, pausas e ruído. */
function voz(f0, formantes, segundos, opts) {
  const o = opts || {}, sr = o.sr || 16000, n = Math.floor(segundos * sr);
  const out = new Float32Array(n), rnd = ruido(n + 3);
  const pausas = o.pausas || [];
  for (let i = 0; i < n; i++) {
    const t = i / sr;
    let amp = 1;
    if (o.fade !== false) {
      const ataque = Math.min(1, t / 0.08), fim = Math.min(1, (segundos - t) / 0.08);
      amp = Math.max(0, Math.min(ataque, fim));
    }
    // Silêncio nas pontas DEPOIS do fade, como numa gravação real: dá piso ao VAD.
    if (t < 0.35 || t > segundos - 0.35) amp = 0;
    for (const p of pausas) if (t >= p[0] && t <= p[1]) amp = 0;
    const f = f0 * (1 + (o.vibrato == null ? 0.03 : o.vibrato) * Math.sin(2 * Math.PI * 4.5 * t));
    let s = 0;
    for (let h = 1; h <= 28; h++) {
      const hz = h * f;
      if (hz > sr / 2 - 200) break;
      let env = h === 1 ? 0.7 : 0.02;
      for (const fm of formantes) env += Math.exp(-Math.pow((hz - fm) / 220, 2));
      s += (env / Math.pow(h, 0.7)) * Math.sin(2 * Math.PI * hz * t + h);
    }
    out[i] = amp * s * (o.ganho || 0.12) + (rnd() * (o.ruido == null ? 0.0005 : o.ruido));
  }
  if (o.clip) for (let i = 0; i < n; i++) out[i] = Math.max(-1, Math.min(1, out[i] * 30));
  return { samples: out, sr };
}

const A1 = voz(115, [620, 1180, 2550], 3.2);
const A2 = voz(118, [640, 1200, 2500], 3.0, { pausas: [[1.2, 1.45]] });
const B1 = voz(215, [850, 1650, 2950], 3.2);
const Aruido = voz(115, [620, 1180, 2550], 3.2, { ruido: 0.02, ganho: 0.12 });
const Baixo = voz(115, [620, 1180, 2550], 3.2, { ganho: 0.02, ruido: 0.0002 });
const Curto = voz(115, [620, 1180, 2550], 1.0);
const Clipado = voz(115, [620, 1180, 2550], 3.0, { clip: true });

const pa = V.analisar(A1.samples, A1.sr);
const pa2 = V.analisar(A2.samples, A2.sr);
const pb = V.analisar(B1.samples, B1.sr);
const pn = V.analisar(Aruido.samples, Aruido.sr);
const pbaixo = V.analisar(Baixo.samples, Baixo.sr);
const pcurto = V.analisar(Curto.samples, Curto.sr);
const pclip = V.analisar(Clipado.samples, Clipado.sr);

ok('vetor tem a dimensão declarada', pa.v.length === V.DIM && V.DIM === 59, pa.v.length);
ok('análise limpa tem qualidade suficiente', pa.qualidade.ok, pa.qualidade.problemas);
ok('detecta fala de 3 s', pa.qualidade.falaSeg >= 2.0, pa.qualidade.falaSeg);
ok('estima pitch na faixa de voz grave', pa.metricas.pitchHz >= 90 && pa.metricas.pitchHz <= 170, pa.metricas.pitchHz);
ok('estima SNR alto no sinal limpo', pa.qualidade.snrDb > 25, pa.qualidade.snrDb);

const mesma = V.similaridade(pa, pa2);
const outra = V.similaridade(pa, pb);
ok('mesma voz fica acima de outra voz', mesma > outra + 0.08, { mesma, outra });
ok('mesma voz passa do limiar padrão', mesma >= 0.72, mesma);
ok('outra voz fica abaixo do limiar', outra < 0.72, outra);

const cMesma = V.comparar(pa, pa2);
const cOutra = V.comparar(pa, pb);
ok('comparação classifica mesma voz como compatível', cMesma.estado === 'compativel', cMesma);
ok('comparação nunca aceita outra voz', cOutra.estado !== 'compativel', cOutra);
ok('comparação com qualidade ruim é inconclusiva', V.comparar(pa, pclip).estado === 'inconclusivo' || V.comparar(pa, pclip).estado === 'diferente');
ok('curto passa pela qualidade (passthrough)', pcurto.qualidade.ok === true && pcurto.qualidade.passthrough === true, pcurto.qualidade);
ok('clipping é detectado', !pclip.qualidade.ok && pclip.qualidade.clipping > 0.5, pclip.qualidade);
ok('ruído reduz o SNR estimado', pn.qualidade.snrDb < pa.qualidade.snrDb, { limpo: pa.qualidade.snrDb, ruidoso: pn.qualidade.snrDb });
ok('voz baixa ainda é analisada', pbaixo.v.length === V.DIM && pbaixo.qualidade.falaSeg > 1.5, pbaixo.qualidade);

const perfis = [
  { id: 'eu', nome: 'Eu', v: pa.v },
  { id: 'bia', nome: 'Bia', v: pb.v }
];
const idEu = V.identificar(perfis, pa2);
const idBia = V.identificar(perfis, pb);
ok('identifica o perfil correto (eu)', idEu.estado === 'compativel' && idEu.id === 'eu', idEu);
ok('identifica o perfil correto (Bia)', idBia.estado === 'compativel' && idBia.id === 'bia', idBia);
const ambiguo = V.identificar([{ id: 'a', v: pa.v }, { id: 'b', v: pa.v }], pa2);
ok('perfis idênticos resultam em inconclusivo', ambiguo.estado === 'inconclusivo', ambiguo);
const desconhecido = V.identificar([{ id: 'eu', v: pa.v }], pb);
ok('voz desconhecida não é aceita', desconhecido.estado === 'diferente', desconhecido);

ok('pista de replay é apenas indicativa', typeof V.pistaReplay(pa).suspeita === 'boolean');
ok('similaridade fora de faixa é limitada', V.similaridade([1, 0], [-1, 0]) === 0 && V.similaridade([1, 0], [1, 0]) === 1);

// Várias vozes no mesmo perfil: a comparação escolhe a voz mais parecida.
const multi = V.identificar([
  { id: 'a', nome: 'A', vozes: [pb.v, pa.v] },
  { id: 'b', nome: 'B', v: pb.v }
], pa2);
ok('perfil com várias vozes usa a voz mais parecida', multi.estado === 'compativel' && multi.id === 'a', multi);

// Diagnóstico de cadastro: evita gravar a mesma voz em duas pessoas.
const diagIgual = V.diagnosticarCadastro([{ id: 'eu', nome: 'Eu', v: pa.v }], pa2);
ok('diagnóstico aponta voz já cadastrada', diagIgual.estado === 'compativel' && diagIgual.conflitos[0].nome === 'Eu', diagIgual);
const diagOutra = V.diagnosticarCadastro([{ id: 'eu', nome: 'Eu', v: pa.v }], pb);
ok('diagnóstico não acusa duplicata para voz diferente', diagOutra.estado !== 'compativel', diagOutra);

/* ================= Motor neural de locutor: decisão pura ================= */
function vetorCosine(x) { return [x, Math.sqrt(Math.max(0, 1 - x * x)), 0]; }
function erroDe(fn) { try { fn(); return null; } catch (e) { return e; } }

ok('constantes neurais: limiar 0,3 e clipe de 0,8 s', V.NEURAL_LIMIAR === 0.3 && V.NEURAL_MIN_SEGUNDOS === 0.8 && /voxceleb_resnet34_LM\.onnx$/.test(V.NEURAL_MODELO), { limiar: V.NEURAL_LIMIAR, min: V.NEURAL_MIN_SEGUNDOS, modelo: V.NEURAL_MODELO });
ok('cosseno neural: vetores iguais = 1', Math.abs(V.cossenoNeural([1, 0, 0], [1, 0, 0]) - 1) < 1e-9);
ok('cosseno neural: ortogonais = 0', Math.abs(V.cossenoNeural([1, 0, 0], [0, 1, 0])) < 1e-9);
ok('cosseno neural: opostos = -1', Math.abs(V.cossenoNeural([1, 0, 0], [-1, 0, 0]) + 1) < 1e-9);
ok('cosseno neural: 0,31 mede ~0,31', Math.abs(V.cossenoNeural([1, 0, 0], vetorCosine(0.31)) - 0.31) < 1e-6, V.cossenoNeural([1, 0, 0], vetorCosine(0.31)));
ok('cosseno neural recusa dimensões diferentes', (erroDe(() => V.cossenoNeural([1, 0], [1, 0, 0])) || {}).codigo === 'embedding');
ok('cosseno neural recusa vetor vazio', (erroDe(() => V.cossenoNeural([], [1])) || {}).codigo === 'embedding');
ok('cosseno neural recusa NaN', (erroDe(() => V.cossenoNeural([NaN, 1], [1, 0])) || {}).codigo === 'embedding');
ok('cosseno neural recusa vetor todo zero', (erroDe(() => V.cossenoNeural([0, 0], [1, 0])) || {}).codigo === 'embedding');

const media = V.mediaEmbeddings([[1, 0], [0, 1]]);
ok('média de embeddings (enroll) é [0,5, 0,5]', media.length === 2 && Math.abs(media[0] - 0.5) < 1e-9 && Math.abs(media[1] - 0.5) < 1e-9, media);
ok('média de embeddings confere cosseno ~0,707 com [1,0]', Math.abs(V.cossenoNeural(media, [1, 0]) - Math.SQRT1_2) < 1e-3, V.cossenoNeural(media, [1, 0]));
ok('média recusa lista vazia', (erroDe(() => V.mediaEmbeddings([])) || {}).codigo === 'embedding');
ok('média recusa dimensões misturadas', (erroDe(() => V.mediaEmbeddings([[1, 0], [1, 0, 0]])) || {}).codigo === 'embedding');

const perfilNeural = { id: 'a', nome: 'A', embedding: [1, 0, 0] };
const amostraNeural = (emb, duracao) => ({ emb: emb, duracaoSeg: duracao == null ? 2 : duracao });
const criarFalso = (extras) => V.criarMotorNeural(Object.assign({ extrair: (a) => a.emb }, extras || {}));
const motorNeural = criarFalso();
ok('motor neural disponível com extrator injetado', motorNeural.disponivel() === true && motorNeural.motorAtivo() === 'neural');
ok('motor neural usa limiar 0,3 por padrão', motorNeural.limiar === 0.3 && motorNeural.minSegundos === 0.8 && motorNeural.margem === 0.06);
ok('modelo neural é o WeSpeaker ResNet34', /voxceleb_resnet34_LM\.onnx$/.test(motorNeural.modelo));

let rn = motorNeural.comparar(perfilNeural, amostraNeural([1, 0, 0]));
ok('comparação neural: mesma voz é compatível', rn.estado === 'compativel' && rn.motor === 'neural' && rn.fallback === false && rn.similaridade === 1 && rn.confianca === 1 && rn.julgado === true, rn);
rn = motorNeural.comparar(perfilNeural, amostraNeural(vetorCosine(0.31)));
ok('comparação neural: 0,31 passa do limiar 0,3', rn.estado === 'compativel' && rn.similaridade === 0.31, rn);
rn = motorNeural.comparar(perfilNeural, amostraNeural(vetorCosine(0.29)));
ok('comparação neural: 0,29 fica abaixo do limiar', rn.estado === 'diferente' && rn.similaridade === 0.29 && /limiar neural \(30%\)/.test((rn.motivos || []).join(' ')), rn);
rn = motorNeural.comparar(perfilNeural, amostraNeural([0, 1, 0]));
ok('comparação neural: voz ortogonal é diferente', rn.estado === 'diferente' && rn.similaridade === 0, rn);
rn = motorNeural.comparar(perfilNeural, amostraNeural([-1, 0, 0]));
ok('comparação neural: voz oposta é diferente', rn.estado === 'diferente' && rn.similaridade === -1, rn);
rn = motorNeural.comparar(perfilNeural, amostraNeural(vetorCosine(0.42)), { limiar: 0.5 });
ok('comparação neural aceita limiar configurável (0,5 reprova 0,42)', rn.estado === 'diferente' && rn.limiar === 0.5, rn);
rn = motorNeural.comparar(perfilNeural, amostraNeural(vetorCosine(0.25)), { limiar: 0.2 });
ok('comparação neural aceita limiar configurável (0,2 aprova 0,25)', rn.estado === 'compativel' && rn.limiar === 0.2, rn);
rn = motorNeural.comparar(perfilNeural, amostraNeural(vetorCosine(0.2)), { limiar: 7 });
ok('limiar inválido volta ao padrão 0,3', rn.estado === 'diferente' && rn.limiar === 0.3, rn);
rn = motorNeural.comparar([1, 0, 0], amostraNeural([1, 0, 0]));
ok('perfil como vetor simples funciona', rn.estado === 'compativel' && rn.similaridade === 1, rn);
rn = motorNeural.comparar({ id: 'a', embeddings: [[0, 1, 0], [1, 0, 0]] }, amostraNeural([1, 0, 0]));
ok('perfil com várias amostras usa a mais parecida', rn.estado === 'compativel' && rn.similaridade === 1, rn);
rn = motorNeural.comparar(vetorCosine(0.5), amostraNeural([1, 0, 0]));
ok('perfil como lista de números é aceito', rn.estado === 'compativel' && Math.abs(rn.similaridade - 0.5) < 1e-3, rn);
rn = motorNeural.comparar({ id: 'vazio', nome: 'Vazio' }, amostraNeural([1, 0, 0]));
ok('perfil sem embedding neural é inconclusivo', rn.estado === 'inconclusivo' && rn.motor === 'neural' && rn.fallback === false, rn);
rn = motorNeural.comparar({ id: 'ruim', embedding: [1, 0] }, amostraNeural([1, 0, 0]));
ok('embedding de perfil com dimensão errada é inconclusivo', rn.estado === 'inconclusivo', rn);

/* Clipes curtos (< 0,8 s) passam sem julgamento e sem chamar o extrator. */
let chamouExtrair = 0;
const motorCurto = V.criarMotorNeural({ extrair: () => { chamouExtrair++; return [1, 0, 0]; } });
rn = motorCurto.comparar(perfilNeural, amostraNeural([0, 1, 0], 0.79));
ok('clipe de 0,79 s passa sem julgamento', rn.estado === 'sem-julgamento' && rn.passou === true && rn.julgado === false && rn.decisao === 'passar' && rn.similaridade === null, rn);
ok('clipe curto não chama o extrator neural', chamouExtrair === 0);
ok('clipe curto traz aviso de que não é prova', /sem julgamento/.test((rn.motivos || []).join(' ')) && rn.confianca === 0, rn);
rn = motorCurto.comparar(perfilNeural, amostraNeural([1, 0, 0], 0.8));
ok('clipe de 0,8 s já é julgado', rn.estado === 'compativel' && rn.julgado === true && chamouExtrair === 1, rn);
rn = motorCurto.comparar(perfilNeural, { qualidade: { falaSeg: 0.5 } });
ok('duração pode vir de qualidade.falaSeg', rn.estado === 'sem-julgamento' && chamouExtrair === 1, rn);
rn = motorCurto.comparar(perfilNeural, { emb: [1, 0, 0], qualidade: { passthrough: true } });
ok('qualidade.passthrough true passa sem julgamento', rn.estado === 'sem-julgamento' && chamouExtrair === 1, rn);
rn = motorCurto.comparar(perfilNeural, new Float32Array(8000));
ok('áudio cru de 0,5 s a 16 kHz passa sem julgamento', rn.estado === 'sem-julgamento' && Math.abs(rn.duracaoSeg - 0.5) < 1e-6, rn);
rn = motorCurto.comparar(perfilNeural, amostraNeural([1, 0, 0], 2), { minSegundos: 3 });
ok('limite mínimo de clipe é configurável', rn.estado === 'sem-julgamento' && rn.limiar === 0.3, rn);
rn = motorCurto.comparar(perfilNeural, amostraNeural([1, 0, 0], 2), { minSegundos: 1 });
ok('clipe de 2 s é julgado quando o mínimo é 1 s', rn.estado === 'compativel' && rn.julgado === true, rn);
chamouExtrair = 1;

/* Falha do modelo nunca vira aprovação; ausência de ONNX cai no motor atual. */
const atualChamadas = [];
const motorAtualFalso = {
  comparar: (p, a, o) => { atualChamadas.push({ metodo: 'comparar', p, a, o }); return { estado: 'compativel', similaridade: 0.8, confianca: 0.8, motivos: [] }; },
  identificar: (ps, a, o) => { atualChamadas.push({ metodo: 'identificar', ps, a, o }); return { estado: 'compativel', id: 'x', nome: 'X', similaridade: 0.78, motivos: [] }; }
};
const motorSemOnnx = V.criarMotorNeural({ motorAtual: motorAtualFalso });
ok('sem extrator: neural indisponível e motor atual ativo', motorSemOnnx.disponivel() === false && motorSemOnnx.motorAtivo() === 'atual');
rn = motorSemOnnx.comparar(perfilNeural, amostraNeural([1, 0, 0]), { limiar: 0.3, fallback: { limiar: 0.72 } });
ok('sem ONNX cai no motor atual', rn.estado === 'compativel' && rn.motor === 'atual' && rn.fallback === true && rn.similaridade === 0.8 && /ONNX.*ausente/.test(rn.fallbackMotivo), rn);
ok('fallback usa as opções do motor atual, não o limiar 0,3', atualChamadas.length === 1 && atualChamadas[0].metodo === 'comparar' && atualChamadas[0].o.limiar === 0.72, atualChamadas);
rn = motorSemOnnx.identificar([perfilNeural], amostraNeural([1, 0, 0]), { fallback: { limiar: 0.68, margem: 0.07 } });
ok('identificação sem ONNX cai no motor atual', rn.estado === 'compativel' && rn.id === 'x' && rn.motor === 'atual' && rn.fallback === true, rn);
ok('fallback de identificação repassa opções atuais', atualChamadas[1].metodo === 'identificar' && atualChamadas[1].o.margem === 0.07, atualChamadas[1]);

const motorSemOnnxNenhum = V.criarMotorNeural({ motorAtual: null });
ok('sem ONNX e sem motor atual: motorAtivo nenhum', motorSemOnnxNenhum.motorAtivo() === 'nenhum');
rn = motorSemOnnxNenhum.comparar(perfilNeural, amostraNeural([1, 0, 0]));
ok('sem ONNX e sem motor atual: inconclusivo', rn.estado === 'inconclusivo' && rn.fallback === false && rn.motor === 'nenhum' && /não está disponível/.test((rn.motivos || []).join(' ')), rn);
rn = motorSemOnnxNenhum.identificar([perfilNeural], amostraNeural([1, 0, 0]));
ok('sem ONNX e sem motor atual: identificação inconclusiva', rn.estado === 'inconclusivo' && rn.id === null, rn);

const motorDesligado = V.criarMotorNeural({ disponivel: false, extrair: () => { throw new Error('não deveria chamar'); }, motorAtual: motorAtualFalso });
rn = motorDesligado.comparar(perfilNeural, amostraNeural([1, 0, 0]));
ok('disponivel:false usa fallback sem chamar extrator', rn.fallback === true && rn.motor === 'atual' && rn.estado === 'compativel', rn);

const motorErroIndisponivel = V.criarMotorNeural({ extrair: () => { const e = new Error('modelo não baixado'); e.codigo = 'indisponivel'; throw e; }, motorAtual: motorAtualFalso });
rn = motorErroIndisponivel.comparar(perfilNeural, amostraNeural([1, 0, 0]));
ok('erro de indisponibilidade do modelo cai no fallback', rn.fallback === true && rn.motor === 'atual' && rn.estado === 'compativel', rn);
const motorVazio = V.criarMotorNeural({ extrair: () => null, motorAtual: motorAtualFalso });
rn = motorVazio.comparar(perfilNeural, amostraNeural([1, 0, 0]));
ok('extrator sem embedding cai no fallback', rn.fallback === true && rn.motor === 'atual', rn);

let atualErroChamou = 0;
const motorAtualErro = { comparar: () => { atualErroChamou++; throw new Error('falha atual'); } };
const motorErroFalha = V.criarMotorNeural({ extrair: () => { throw new Error('ONNX quebrou'); }, motorAtual: motorAtualErro });
rn = motorErroFalha.comparar(perfilNeural, amostraNeural([1, 0, 0]));
ok('erro do modelo neural é inconclusivo, não fallback', rn.estado === 'inconclusivo' && rn.motor === 'neural' && rn.fallback === false && rn.confianca === 0 && /ONNX quebrou/.test((rn.motivos || []).join(' ')), rn);
ok('erro do modelo neural não chama o motor atual', atualErroChamou === 0);
rn = motorErroFalha.identificar([perfilNeural], amostraNeural([1, 0, 0]));
ok('erro do modelo neural na identificação é inconclusivo', rn.estado === 'inconclusivo' && rn.id === null && rn.motor === 'neural', rn);
const motorEmbeddingRuim = V.criarMotorNeural({ extrair: () => [NaN, 1], motorAtual: motorAtualFalso });
rn = motorEmbeddingRuim.comparar(perfilNeural, amostraNeural([1, 0, 0]));
ok('embedding inválido do modelo é inconclusivo, não fallback', rn.estado === 'inconclusivo' && rn.fallback === false && rn.motor === 'neural', rn);

const motorFallbackFalha = V.criarMotorNeural({ motorAtual: { comparar: () => { throw new Error('atual quebrou'); } } });
rn = motorFallbackFalha.comparar(perfilNeural, amostraNeural([1, 0, 0]));
ok('falha do motor atual no fallback vira inconclusivo', rn.estado === 'inconclusivo' && rn.motor === 'atual' && rn.fallback === true && /atual quebrou/.test((rn.motivos || []).join(' ')), rn);
const motorFallbackVazio = V.criarMotorNeural({ motorAtual: { comparar: () => null } });
rn = motorFallbackVazio.comparar(perfilNeural, amostraNeural([1, 0, 0]));
ok('resposta vazia do motor atual vira inconclusivo', rn.estado === 'inconclusivo' && rn.fallback === true, rn);

/* Identificação neural entre perfis: limiar + margem. */
const perfisNeurais = [
  { id: 'a', nome: 'A', embeddings: [[1, 0, 0]] },
  { id: 'b', nome: 'B', embeddings: [[0, 1, 0]] }
];
let idn = motorNeural.identificar(perfisNeurais, amostraNeural([1, 0, 0]));
ok('identificação neural acerta o perfil', idn.estado === 'compativel' && idn.id === 'a' && idn.motor === 'neural' && idn.similaridade === 1 && idn.margem === 1, idn);
idn = motorNeural.identificar(perfisNeurais, amostraNeural([0, 0, 1]));
ok('identificação neural recusa voz desconhecida', idn.estado === 'diferente' && idn.id === null && /limiar neural/.test((idn.motivos || []).join(' ')), idn);
idn = motorNeural.identificar([perfisNeurais[0]], amostraNeural(vetorCosine(0.29)));
ok('identificação neural não aceita abaixo de 0,3', idn.estado === 'diferente' && idn.id === null, idn);
idn = motorNeural.identificar([
  { id: 'a', nome: 'A', embedding: [1, 0, 0] },
  { id: 'b', nome: 'B', embedding: [0.97, Math.sqrt(1 - 0.97 * 0.97), 0] }
], amostraNeural([1, 0, 0]));
ok('perfis próximos (margem < 0,06) ficam inconclusivos', idn.estado === 'inconclusivo' && idn.id === null && (idn.ambiguos || []).length === 2, idn);
idn = motorNeural.identificar([
  { id: 'a', nome: 'A', embedding: [1, 0, 0] },
  { id: 'b', nome: 'B', embedding: [0.9, Math.sqrt(0.19), 0] }
], amostraNeural([1, 0, 0]));
ok('perfis com margem suficiente (0,10) identificam o melhor', idn.estado === 'compativel' && idn.id === 'a' && Math.abs(idn.margem - 0.1) < 1e-6, idn);
idn = motorNeural.identificar([perfilNeural, perfilNeural], amostraNeural([1, 0, 0]));
ok('perfis idênticos ficam inconclusivos', idn.estado === 'inconclusivo' && idn.id === null, idn);
idn = motorNeural.identificar([], amostraNeural([1, 0, 0]));
ok('sem perfis neurais: sem-perfil', idn.estado === 'sem-perfil' && idn.id === null, idn);
idn = motorNeural.identificar(perfisNeurais, amostraNeural([1, 0, 0], 0.5));
ok('identificação neural de clipe curto passa sem julgamento', idn.estado === 'sem-julgamento' && idn.passou === true && idn.id === null, idn);
idn = motorCurto.identificar(perfisNeurais, amostraNeural([1, 0, 0], 0.5));
ok('identificação curta não chama o extrator', idn.estado === 'sem-julgamento', idn);
idn = motorNeural.identificar([{ id: 'a', nome: 'A', embedding: [1, 0] }], amostraNeural([1, 0, 0]));
ok('perfil com dimensão errada na identificação é inconclusivo', idn.estado === 'inconclusivo' && idn.id === null, idn);

if (falhas) { console.log('\n' + falhas + ' verificação(ões) do motor de voz falharam.'); process.exit(1); }
console.log('\nMotor de voz: VAD, pitch, embedding, comparação, identificação e decisão neural verificados com sinais sintéticos e embeddings falsos.');
