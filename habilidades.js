/* J.A.R.V.I.S. Nova — habilidades em Markdown (núcleo puro, paridade JS/Dart).
 *
 * Habilidades são procedimentos que a pessoa escreve em Markdown e o JARVIS carrega
 * do próprio aparelho (pasta Skills/, Habilidades/ ou Habilidade/). O cabeçalho
 * opcional (frontmatter) traz nome, descrição e gatilhos; o corpo é o passo a
 * passo. Nada de código: o texto entra no pedido ao provedor de IA como
 * instrução, e só quando a pergunta casa com os gatilhos.
 *
 * Este módulo é puro: não lê disco, não chama IA. Quem lê os arquivos é a
 * camada de plataforma; aqui só fica a regra testável.
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.Habilidades = api;
})(typeof window !== 'undefined' ? window : (typeof globalThis !== 'undefined' ? globalThis : null), function () {
  'use strict';

  var pastasHabilidades = ['skills', 'habilidades', 'habilidade'];
  var limiteHabilidades = 24;
  var limiteInstrucoes = 2400;
  var limiteBlocoHabilidades = 4000;

  var deAcento = 'áàâãäéèêëíìîïóòôõöúùûüç';
  var paraAcento = 'aaaaaeeeeiiiiooooouuuuc';

  function semAcento(texto) {
    var saida = '';
    var t = String(texto == null ? '' : texto).toLowerCase();
    for (var i = 0; i < t.length; i++) {
      var ch = t.charAt(i);
      var idx = deAcento.indexOf(ch);
      saida += (idx < 0 ? ch : paraAcento.charAt(idx));
    }
    return saida;
  }

  function limpo(texto) {
    return semAcento(texto).replace(/\s+/g, ' ').trim();
  }

  function tituloDoCaminho(origem) {
    var arquivo = String(origem == null ? '' : origem).split('/').pop();
    var semExt = arquivo.replace(/\.md$/i, '');
    var limpoNome = semExt.replace(/[-_]+/g, ' ').trim();
    return limpoNome === '' ? 'Habilidade' : limpoNome;
  }

  function caminhoDeHabilidade(caminho) {
    var partes = String(caminho == null ? '' : caminho)
      .replace(/\\/g, '/')
      .split('/')
      .filter(function (p) { return p.trim() !== ''; });
    if (partes.length < 2) return false;
    var pastas = partes.slice(0, partes.length - 1);
    return pastas.some(function (pasta) {
      return pastasHabilidades.indexOf(pasta.toLowerCase().trim()) >= 0;
    });
  }

  function lerMarkdown(bruto, tituloReserva) {
    tituloReserva = (tituloReserva == null || tituloReserva === '') ? 'Sem título' : tituloReserva;
    var linhas = String(bruto == null ? '' : bruto).replace(/\r\n/g, '\n').split('\n');
    var extras = {};
    var inicioCorpo = 0;
    if (linhas.length > 0 && linhas[0].trim() === '---') {
      var fim = -1;
      for (var i = 1; i < linhas.length; i++) {
        if (linhas[i].trim() === '---') { fim = i; break; }
      }
      if (fim > 0) {
        for (var j = 1; j < fim; j++) {
          var linha = linhas[j];
          var sep = linha.indexOf(':');
          if (sep <= 0) continue;
          var chave = linha.substring(0, sep).trim();
          var valor = linha.substring(sep + 1).trim();
          if (valor.charAt(0) === '[' && valor.charAt(valor.length - 1) === ']') {
            valor = valor.substring(1, valor.length - 1);
          }
          if (chave !== '') extras[chave] = valor;
        }
        inicioCorpo = fim + 1;
      }
    }
    var corpo = linhas.slice(inicioCorpo).join('\n');
    var titulo = extras['titulo'] || extras['title'] || extras['nome'] || '';
    if (titulo.trim() === '') {
      var cab = '';
      var ls = corpo.split('\n');
      for (var k = 0; k < ls.length; k++) {
        if (ls[k].trim().indexOf('# ') === 0) { cab = ls[k].trim(); break; }
      }
      if (cab !== '') titulo = cab.substring(2).trim();
    }
    if (titulo.trim() === '') titulo = tituloReserva;
    return { titulo: titulo.trim(), texto: corpo.trim(), extras: extras };
  }

  function listaDeGatilhos(bruto) {
    if (bruto == null || String(bruto).trim() === '') return [];
    return String(bruto)
      .split(/[,;\n]/)
      .map(function (item) { return item.replace(/^[-*+]\s*/, '').trim(); })
      .filter(function (item) { return item !== ''; })
      .map(function (item) { return item.length <= 60 ? item : item.substring(0, 60); })
      .slice(0, 12);
  }

  function lerHabilidade(bruto, origem) {
    origem = (origem == null) ? '' : String(origem);
    if (String(bruto == null ? '' : bruto).trim() === '') return null;
    var lido = lerMarkdown(bruto, tituloDoCaminho(origem));
    var extras = lido.extras || {};
    function extra(chaves) {
      for (var i = 0; i < chaves.length; i++) {
        var v = extras[chaves[i]];
        if (v != null && String(v).trim() !== '') return String(v).trim();
      }
      return '';
    }
    var nome = extra(['nome', 'titulo', 'title', 'name']);
    var descricao = extra(['descricao', 'description', 'resumo']);
    var gatilhos = listaDeGatilhos(extra(['gatilhos', 'triggers', 'quando', 'para']));
    var instrucoes = lido.texto.trim();
    if (instrucoes === '') return null;
    var nomeFinal = nome !== '' ? nome : lido.titulo;
    if (nomeFinal.trim() === '') return null;
    if (instrucoes.length > limiteInstrucoes) {
      instrucoes = instrucoes.substring(0, limiteInstrucoes).replace(/\s+$/, '') + '…';
    }
    return {
      nome: nomeFinal,
      instrucoes: instrucoes,
      descricao: descricao,
      gatilhos: gatilhos,
      origem: origem
    };
  }

  function habilidadesDosArquivos(arquivos) {
    var habilidades = [];
    var vistos = {};
    arquivos = Array.isArray(arquivos) ? arquivos : [];
    for (var i = 0; i < arquivos.length; i++) {
      var arq = arquivos[i] || {};
      var caminho = arq.caminho || arq.path || '';
      var conteudo = arq.conteudo || arq.content || '';
      if (!caminhoDeHabilidade(caminho)) continue;
      var hab = lerHabilidade(conteudo, caminho);
      if (hab == null) continue;
      var chave = limpo(hab.nome);
      if (Object.prototype.hasOwnProperty.call(vistos, chave)) continue;
      vistos[chave] = true;
      habilidades.push(hab);
      if (habilidades.length >= limiteHabilidades) break;
    }
    return habilidades;
  }

  function habilidadesQueCasam(habilidades, pergunta, limite) {
    if (limite == null) limite = 2;
    var texto = limpo(pergunta);
    if (texto === '' || !Array.isArray(habilidades) || habilidades.length === 0) return [];
    var achadas = [];
    for (var i = 0; i < habilidades.length; i++) {
      var hab = habilidades[i];
      var gatilhos = (hab.gatilhos && hab.gatilhos.length) ? hab.gatilhos : [];
      var porGatilho = gatilhos.some(function (g) {
        var alvo = limpo(g);
        return alvo.length >= 3 && texto.indexOf(alvo) >= 0;
      });
      var porNome = String(hab.nome || '')
        .split(/[^0-9A-Za-zÀ-ÿ]+/)
        .map(limpo)
        .filter(function (p) { return p.length >= 4; })
        .some(function (p) { return texto.indexOf(p) >= 0; });
      if (porGatilho || porNome) {
        achadas.push(hab);
        if (achadas.length >= limite) break;
      }
    }
    return achadas;
  }

  function blocoHabilidades(habilidades) {
    if (!Array.isArray(habilidades) || habilidades.length === 0) return '';
    var partes = [
      'O usuário escreveu os procedimentos abaixo e quer que você os siga.',
      'Use somente os que se aplicam ao pedido; se nenhum servir, ignore o bloco.',
      'Quando seguir um deles, comece a resposta dizendo o nome da habilidade.'
    ];
    for (var i = 0; i < habilidades.length; i++) {
      var hab = habilidades[i];
      var linhas = ['## ' + hab.nome];
      if (hab.descricao) linhas.push(hab.descricao);
      if (hab.gatilhos && hab.gatilhos.length) linhas.push('Quando: ' + hab.gatilhos.join('; '));
      linhas.push('Passos:');
      linhas.push(hab.instrucoes);
      partes.push(linhas.join('\n'));
    }
    var bloco = partes.join('\n\n').trim();
    if (bloco.length > limiteBlocoHabilidades) {
      bloco = bloco.substring(0, limiteBlocoHabilidades).replace(/\s+$/, '') + '…';
    }
    return bloco;
  }

  var exemploHabilidade = '---\nnome: Revisar texto\ndescricao: Corrige e encurta textos sem mudar o sentido.\ngatilhos: revisar texto, corrigir texto, deixar mais claro\n---\n\n1. Leia o texto inteiro antes de mexer.\n2. Corrija ortografia e concordância.\n3. Corte repetições e frases longas.\n4. No fim, liste as mudanças principais em uma frase.\n';

  return {
    pastasHabilidades: pastasHabilidades,
    limiteHabilidades: limiteHabilidades,
    limiteInstrucoes: limiteInstrucoes,
    limiteBlocoHabilidades: limiteBlocoHabilidades,
    semAcento: semAcento,
    limpo: limpo,
    caminhoDeHabilidade: caminhoDeHabilidade,
    lerMarkdown: lerMarkdown,
    lerHabilidade: lerHabilidade,
    habilidadesDosArquivos: habilidadesDosArquivos,
    habilidadesQueCasam: habilidadesQueCasam,
    blocoHabilidades: blocoHabilidades,
    exemploHabilidade: exemploHabilidade
  };
});