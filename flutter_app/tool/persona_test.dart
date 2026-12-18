/// Teste das personas e da troca de modo (Fase 5 do roteiro).
///
/// Roda com `dart run tool/persona_test.dart` — Dart puro, sem emulador.
/// O que se prende aqui: os dados das duas personas, o tratamento proibido do
/// ULTRON, os gatilhos da troca, o takeover de 2,5 a 4 s e a rotação das duas
/// chaves de voz.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/rotacao_voz.dart';
import 'package:jarvis_nova/core/troca_persona.dart';
import 'package:jarvis_nova/core/voz_externa.dart';

int falhas = 0;
int verificacoes = 0;

void exigir(bool condicao, String mensagem) {
  verificacoes++;
  if (condicao) return;
  falhas++;
  print('FALHA: $mensagem');
}

void iguais(Object? esperado, Object? obtido, String mensagem) {
  verificacoes++;
  if (esperado == obtido) return;
  falhas++;
  print('FALHA: $mensagem (esperado: $esperado; obtido: $obtido)');
}

void main() {
  PersonaAtiva.reiniciarParaTeste();

  // ------------------------------------------------------------ dados
  final jarvis = Persona.jarvis;
  final ultron = Persona.ultron;

  iguais('J.A.R.V.I.S.', jarvis.nome, 'nome do JARVIS');
  iguais('ULTRON', ultron.nome, 'nome do ULTRON');
  iguais(0xFF3E8FBF, jarvis.cor, 'azul do JARVIS');
  iguais(0xFFD92332, ultron.cor, 'vermelho do ULTRON');
  iguais('grave', jarvis.timbre, 'timbre grave do JARVIS');
  iguais('rapida', ultron.timbre, 'timbre rápido do ULTRON');
  iguais(jarvis.timbre, jarvis.perfilDeTimbre.id, 'perfil de timbre do JARVIS');
  iguais(idVozPadrao, jarvis.vozId, 'ID padrão da voz continua no JARVIS');
  iguais('', ultron.vozId,
      'ULTRON sem ID próprio: herda o principal até cadastrar um');
  iguais('jarvis', jarvis.palavraDeAtivacao, 'palavra do JARVIS');
  iguais('ultron', ultron.palavraDeAtivacao, 'palavra do ULTRON');
  exigir(ultron.limiteDePalavras < jarvis.limiteDePalavras,
      'o ULTRON precisa responder mais curto que o JARVIS');
  iguais(Persona.ultron, jarvis.outra, 'a outra do JARVIS é o ULTRON');
  iguais(Persona.jarvis, ultron.outra, 'a outra do ULTRON é o JARVIS');
  iguais(Persona.jarvis, Persona.padrao, 'o padrão do app continua JARVIS');
  iguais(Persona.ultron, Persona.porNome('ultron'), 'persona por nome');
  exigir(Persona.porNome('mestre') == null, 'nome desconhecido não vira persona');

  // Textos visíveis: trocar a persona troca a fonte.
  exigir(jarvis.textos.nomeApp != ultron.textos.nomeApp,
      'nome do app deveria mudar com a persona');
  iguais('ULTRON', ultron.textos.nomeApp, 'app do ULTRON');
  exigir(ultron.textos.saudacao.length < jarvis.textos.saudacao.length,
      'saudação do ULTRON deveria ser mais curta');
  iguais('Ultron', ultron.textos.palavraDeAtivacao,
      'palavra de ativação no texto do ULTRON');
  exigir(jarvis.textos.paraMapa().length == 11,
      'os textos da persona deveriam ser onze campos');

  // ------------------------------------------------------------ diretiva
  exigir(jarvis.diretiva.contains('"senhor" com parcimônia'),
      'a diretiva do JARVIS não limita o "senhor"');
  exigir(ultron.diretiva.contains('Proibido usar'),
      'a diretiva do ULTRON não proíbe tratamento');
  exigir(ultron.diretivaCompleta.contains('obrigatória'),
      'a diretiva completa do ULTRON não marca a regra como obrigatória');
  exigir(jarvis.diretivaCompleta.contains('uma vez por resposta'),
      'a diretiva do JARVIS não diz o limite do tratamento');
  exigir(ultron.diretiva.contains('${ultron.limiteDePalavras} palavras'),
      'a diretiva não usa o limite da persona');

  // -------------------------------------------------- tratamento proibido
  exigir(ultron.contemTratamentoProibido('Senhor, feito.'),
      'ULTRON deveria reconhecer "senhor"');
  exigir(jarvis.contemTratamentoProibido('Senhor, feito.') == false,
      'JARVIS pode usar "senhor"');
  iguais('O sistema está pronto.',
      ultron.corrigirTratamento('Senhor, o sistema está pronto.'),
      'vocativo no começo sai da resposta');
  iguais('Sim.', ultron.corrigirTratamento('Sim, mestre.'),
      'vocativo no meio sai e não deixa vírgula solta');
  iguais('Tudo pronto.', ultron.corrigirTratamento('Patrão, tudo pronto.'),
      'vocativo no começo é removido');
  iguais('Pronto', ultron.corrigirTratamento('pronto, senhor'),
      'vocativo no fim é removido e a frase capitaliza');
  iguais('Ainda estou aqui.', ultron.corrigirTratamento('Ainda estou aqui.'),
      'resposta limpa não muda');
  iguais('Senhor, o sistema caiu.',
      jarvis.corrigirTratamento('Senhor, o sistema caiu.'),
      'o JARVIS não tem o que corrigir');

  // -------------------------------------------------------- gatilhos
  iguais(Persona.ultron, GatilhoDePersona.ler('modo ultron'),
      '“modo ultron” troca');
  iguais(Persona.ultron, GatilhoDePersona.ler('Ultron, assuma'),
      '“Ultron, assuma” troca');
  iguais(Persona.ultron, GatilhoDePersona.ler('assuma o controle'),
      '“assuma o controle” troca');
  iguais(Persona.ultron, GatilhoDePersona.ler('ativa o Ultron'),
      '“ativa o Ultron” troca');
  iguais(Persona.jarvis, GatilhoDePersona.ler('volta jarvis'),
      '“volta jarvis” troca de volta');
  iguais(Persona.jarvis, GatilhoDePersona.ler('modo JARVIS'),
      '“modo JARVIS” troca de volta');
  iguais(Persona.jarvis, GatilhoDePersona.ler('Jarvis, assuma'),
      '“Jarvis, assuma” troca de volta');
  exigir(GatilhoDePersona.ler('ultron') == null,
      '“ultron” sozinho pode ser pergunta: não troca');
  exigir(GatilhoDePersona.ler('o que é o Ultron?') == null,
      'pergunta sobre o Ultron não troca');
  exigir(GatilhoDePersona.ler('quem é o mestre?') == null,
      'pergunta comum não troca');
  exigir(GatilhoDePersona.ler('modo avião') == null,
      'outro modo do aparelho não troca a persona');
  exigir(GatilhoDePersona.ler('   ') == null, 'frase vazia não troca');

  // ----------------------------------------------------- plano de troca
  final plano = PlanoDeTroca.entre(jarvis, ultron);
  iguais(jarvis, plano.de, 'plano sai do JARVIS');
  iguais(ultron, plano.para, 'plano vai para o ULTRON');
  iguais('J.A.R.V.I.S. não está mais no comando. Eu assumi.', plano.linha,
      'linha do takeover');
  iguais(0xFFD92332, plano.cor, 'o takeover usa a cor de quem assume');
  exigir(plano.duracao >= PlanoDeTroca.duracaoMinima &&
          plano.duracao <= PlanoDeTroca.duracaoMaxima,
      'duração do takeover fora da faixa de 2,5 a 4 s');
  exigir(plano.podePular, 'o takeover precisa ter botão de pular');
  exigir(plano.preservaMemoria, 'a troca nunca apaga a conversa');
  iguais(5, PlanoDeTroca.fases.length, 'o takeover tem cinco fases');
  exigir(plano.sonsPendentes.isEmpty,
      'os dois sons do ULTRON existem no acervo');
  iguais('sfx_mode_switch.wav', plano.sons.first.arquivo,
      'o primeiro som do ULTRON é o de troca');

  final volta = PlanoDeTroca.entre(ultron, jarvis);
  iguais(
      'Recuperei o controle do sistema. Todos os módulos estão sob meu comando '
      'novamente.',
      volta.linha,
      'linha da volta ao JARVIS');
  exigir(volta.sonsPendentes.isEmpty,
      'os dois sons do JARVIS existem no acervo');
  iguais(2, volta.sons.length, 'a volta tem os dois sons do JARVIS');
  exigir(volta.sons.any((s) => s.arquivo == 'sfx_mode_switch.wav') &&
          volta.sons.any((s) => s.arquivo == 'sfx_jarvis_retake.wav'),
      'a volta inclui o som de troca e o som próprio do JARVIS');

  final lento = PlanoDeTroca.entre(jarvis, ultron,
      duracao: const Duration(seconds: 10));
  iguais(PlanoDeTroca.duracaoMaxima, lento.duracao,
      'duração acima do teto é presa em 4 s');
  final rapido = PlanoDeTroca.entre(jarvis, ultron,
      duracao: const Duration(milliseconds: 500));
  iguais(PlanoDeTroca.duracaoMinima, rapido.duracao,
      'duração abaixo do piso é presa em 2,5 s');
  iguais('', PlanoDeTroca.linhaDe(jarvis, jarvis),
      'troca para a mesma persona não tem linha');
  iguais(OrigemDaTroca.voz, plano.origem, 'origem padrão é a voz');
  iguais('pela pílula', OrigemDaTroca.pilula.rotulo,
      'rótulo da origem da pílula');

  // -------------------------------------------------- estado da troca
  final troca = TrocaDePersona(inicial: Persona.jarvis);
  exigir(troca.ler('o que é o Ultron?') == null,
      'pergunta não inicia takeover');
  exigir(troca.ler('modo ultron') != null, '“modo ultron” inicia takeover');
  exigir(troca.emTransicao, 'o takeover deveria estar em andamento');
  iguais(Persona.jarvis, troca.personaAtual,
      'a persona só muda quando o takeover conclui');
  final concluido = troca.concluir();
  iguais(Persona.ultron, concluido?.para, 'concluir devolve o plano aplicado');
  iguais(Persona.ultron, troca.personaAtual, 'a persona mudou ao concluir');
  iguais(Persona.ultron, PersonaAtiva.atual,
      'a persona ativa do app mudou ao concluir');
  exigir(!troca.emTransicao, 'depois de concluir não há takeover pendente');
  exigir(troca.concluir() == null, 'concluir sem plano não inventa troca');
  exigir(troca.ler('modo ultron') == null,
      'pedir a persona que já está no comando não desenha nada');

  final voltaTroca = troca.ler('volta jarvis');
  exigir(voltaTroca != null, 'volta ao JARVIS inicia takeover');
  troca.cancelar();
  exigir(!troca.emTransicao, 'cancelar encerra o takeover');
  iguais(Persona.ultron, troca.personaAtual,
      'cancelar não troca a persona');

  final pular = troca.ler('volta jarvis');
  exigir(pular != null, 'segundo pedido de volta inicia takeover');
  troca.pular();
  iguais(Persona.jarvis, troca.personaAtual, 'pular aplica a troca na hora');
  exigir(TrocaDePersona.preservaMemoria,
      'a classe da troca precisa declarar que a memória fica');

  PersonaAtiva.reiniciarParaTeste();
  iguais(Persona.jarvis, PersonaAtiva.atual, 'reiniciar volta ao padrão');

  // ---------------------------------------------------- chaves de voz
  final duas = ChavesDeVoz(principal: true, secundaria: true);
  iguais('vozExternaUltron|vozExterna',
      duas.ordem(Persona.ultron).join('|'),
      'ULTRON tenta a própria chave e depois a principal');
  iguais('vozExterna', duas.ordem(Persona.jarvis).join('|'),
      'JARVIS usa só a chave principal');
  final soPrincipal = ChavesDeVoz(principal: true);
  iguais('vozExterna', soPrincipal.ordem(Persona.ultron).join('|'),
      'sem chave secundária o ULTRON usa a principal');
  exigir(!const ChavesDeVoz().alguma, 'sem chave não há voz externa');
  exigir(!const ChavesDeVoz().temChavePara(Persona.ultron),
      'sem chave o ULTRON não tem voz externa');
  iguais('chave principal', ChavesDeVoz.rotulo('vozExterna'),
      'rótulo da chave principal');
  iguais('chave secundária (ULTRON)', ChavesDeVoz.rotulo('vozExternaUltron'),
      'rótulo da chave do ULTRON');

  final rotacao = RotacaoDeVoz(chaves: duas, persona: Persona.ultron);
  iguais('vozExternaUltron', rotacao.chaveAtual, 'começa pela chave do ULTRON');
  iguais(2, rotacao.restantes, 'duas tentativas disponíveis');
  exigir(rotacao.proxima(), 'ainda há a principal para tentar');
  iguais('vozExterna', rotacao.chaveAtual, 'depois tenta a principal');
  iguais(1, rotacao.tentativas, 'uma chave já foi tentada');
  exigir(!rotacao.proxima(), 'depois da principal não há outra');
  exigir(rotacao.esgotou, 'as duas chaves foram tentadas');
  rotacao.reiniciar();
  iguais('vozExternaUltron', rotacao.chaveAtual,
      'reiniciar volta à primeira chave');
  exigir(RotacaoDeVoz.erroDeCota(402), '402 é erro de cota');
  exigir(RotacaoDeVoz.erroDeCota(429), '429 é erro de cota');
  exigir(!RotacaoDeVoz.erroDeCota(401), '401 é credencial, não cota');
  exigir(!RotacaoDeVoz.erroDeCota(500), '500 é falha do serviço, não cota');
  exigir(
      rotacao.relatorio('vozExterna').contains('depois de 1 tentativa'),
      'o relatório precisa dizer que houve tentativa antes');

  final j = RotacaoDeVoz(chaves: duas, persona: Persona.jarvis);
  iguais(1, j.restantes, 'o JARVIS não herda a cota do ULTRON');
  rotacao.reiniciar();
  iguais('chave secundária (ULTRON)',
      ChavesDeVoz.rotulo(rotacao.chaveAtual!), 'a primeira tentativa é a dele');

  // ---------------------------------------------------------- cache
  final chaveJ = chaveDeCacheDaFala(
      persona: Persona.jarvis, idVoz: idVozPadrao, texto: 'bom dia');
  final chaveU = chaveDeCacheDaFala(
      persona: Persona.ultron, idVoz: idVozPadrao, texto: 'bom dia');
  exigir(chaveJ != chaveU,
      'a mesma frase em personas diferentes não pode dividir o cache');
  exigir(chaveJ.startsWith('jarvis|'), 'o cache começa pela persona');
  iguais('cache da persona', ChavesDeVoz.rotulo(RotacaoDeVoz.cache),
      'rótulo do cache');

  // ------------------------------------------------------------------ fim
  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('personas com $falhas falha(s)');
  }
  print('OK: personas — $verificacoes verificações (dados, tratamento, '
      'gatilhos, takeover e rotação de chaves).');
}
