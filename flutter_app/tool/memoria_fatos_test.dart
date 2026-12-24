// Teste puro do bloco 7F: extração automática de fatos, conflito que preserva
// as duas versões e resumo de sessão da memória local.
// Rodar: dart --enable-asserts tool/memoria_fatos_test.dart
import '../lib/core/memoria.dart';
import '../lib/core/memoria_conversa.dart';
import '../lib/core/memoria_fatos.dart';
import '../lib/core/memoria_sessao.dart';

List<FatoExtraido> extrair(String texto) => extrairFatosDaMensagem(texto);

void main() {
  var erros = 0;
  void check(bool cond, String msg) {
    if (!cond) {
      erros++;
      print('FALHA: $msg');
    }
  }

  // Extração: só o que a pessoa disse, com valor limpo.
  final nome = extrair('Meu nome é Ana Paula.');
  check(nome.length == 1 && nome.first.chave == 'nome',
      'extrai o nome');
  check(nome.first.valor == 'Ana Paula', 'valor do nome sem pontuação');
  check(nome.first.tema == 'pessoas', 'nome vai para pessoas');

  final cidade = extrair('Eu moro em São Paulo.');
  check(cidade.length == 1 &&
          cidade.first.chave == 'cidade' &&
          cidade.first.valor == 'São Paulo',
      'extrai a cidade com acento');

  final aniversario = extrair('Meu aniversário é 12 de março.');
  check(aniversario.length == 1 &&
          aniversario.first.chave == 'aniversario' &&
          aniversario.first.valor == '12 de março',
      'extrai o aniversário');

  final profissao = extrair('Eu trabalho como engenheira elétrica.');
  check(profissao.length == 1 &&
          profissao.first.chave == 'profissao' &&
          profissao.first.valor == 'engenheira elétrica',
      'extrai a profissão');

  final preferencia = extrair('Eu prefiro café sem açúcar.');
  check(preferencia.length == 1 &&
          preferencia.first.chave == 'preferencia' &&
          preferencia.first.valor == 'café sem açúcar',
      'extrai a preferência');
  check(preferencia.first.tema == 'preferencias',
      'preferência vai para preferencias');

  final lembrete =
      extrair('Lembra que eu tenho reunião amanhã às 9h.');
  check(lembrete.length == 1 && lembrete.first.chave.startsWith('lembrete-'),
      'lembrete ganha chave própria');
  check(lembrete.first.valor == 'tenho reunião amanhã às 9h',
      'lembrete sem o “eu” inicial');
  final lembrete2 =
      extrair('Lembra que eu tenho reunião amanhã às 9h.');
  check(lembrete.first.chave == lembrete2.first.chave,
      'mesmo lembrete gera a mesma chave');

  final dois = extrair('Meu nome é Ana. Eu moro em Recife.');
  check(dois.length == 2 &&
          dois.map((f) => f.chave).toSet().containsAll(['nome', 'cidade']),
      'dois fatos na mesma mensagem');

  // Pergunta não vira fato; texto curto não vira fato.
  check(extrair('Qual é meu nome?').isEmpty, 'pergunta não vira fato');
  check(extrair('Meu nome é Ana?').isEmpty,
      'frase com interrogação não vira fato');
  check(extrair('oi').isEmpty, 'saudação não vira fato');
  check(extrair('Eu moro em').isEmpty, 'valor vazio não vira fato');
  check(extrair('O que você acha do motor?').isEmpty,
      'conversa não vira fato');

  // Aplicação: fato novo, repetido e conflito.
  final t1 = DateTime(2026, 12, 20, 10);
  final t2 = DateTime(2026, 12, 24, 15);
  final primeiro = aplicarFatosExtraidos(const [], nome, agora: t1);
  check(primeiro.salvas.length == 1, 'fato novo gera uma nota');
  final oficial = primeiro.salvas.single;
  check(oficial.id == 'fato-nome', 'id estável do fato');
  check(oficial.titulo == 'Fato · Nome', 'título do fato');
  check(oficial.texto == 'Ana Paula', 'texto guarda o valor');
  check(oficial.extras['origem'] == origemFatoAutomatico,
      'origem fato-automatico');
  check(oficial.extras['chave'] == 'nome', 'chave do fato nos extras');
  check(oficial.extras['valor'] == 'Ana Paula', 'valor do fato nos extras');
  check(oficial.tags.contains('fato'), 'tag fato');
  check(primeiro.conflitos.isEmpty, 'sem conflito na primeira vez');
  check(!primeiro.vazio, 'resultado não vazio');
  check(ehNotaDeFato(oficial), 'nota de fato reconhecida');

  final igual = aplicarFatosExtraidos([oficial], nome, agora: t2);
  check(igual.salvas.isEmpty && igual.conflitos.isEmpty,
      'mesmo valor não gera nota nem conflito');
  check(igual.ignorados.length == 1, 'fato repetido é ignorado');

  final novoNome = extrair('Meu nome é Bia.');
  final mudou = aplicarFatosExtraidos([oficial], novoNome, agora: t2);
  check(mudou.conflitos.length == 1, 'valor diferente gera conflito');
  check(mudou.conflitos.single.anterior == 'Ana Paula' &&
          mudou.conflitos.single.novo == 'Bia',
      'conflito guarda as duas versões');
  check(mudou.salvas.length == 2,
      'conflito salva o oficial novo e o backup');
  final novoOficial = mudou.salvas.singleWhere((n) => n.id == 'fato-nome');
  final backup = mudou.salvas.singleWhere((n) => n.id != 'fato-nome');
  check(novoOficial.texto == 'Bia', 'oficial fica com o valor novo');
  check(novoOficial.criadaEm == t1, 'oficial mantém a data de criação');
  check(novoOficial.atualizadaEm == t2, 'oficial atualiza a data');
  check(backup.id.startsWith('fato-backup-nome-'), 'id do backup');
  check(backup.texto == 'Ana Paula', 'backup guarda o valor anterior');
  check(backup.extras['origem'] == origemBackupDeFato,
      'origem do backup');
  check(backup.titulo.contains('(versão anterior)'),
      'título do backup avisa que é versão anterior');
  check(backup.tags.contains('fato'), 'backup continua marcado como fato');
  check(ehNotaDeFato(backup), 'backup reconhecido como nota de fato');
  final aviso = avisoDeConflitoDeFatos(mudou.conflitos);
  check(aviso.contains('versão anterior'), 'aviso cita a versão anterior');
  check(aviso.contains('Ana Paula') && aviso.contains('Bia'),
      'aviso mostra as duas versões');
  check(avisoDeConflitoDeFatos(const []).isEmpty,
      'sem conflito, sem aviso');

  // Resumo de sessão: mínimo de trocas, id estável, assuntos e perguntas.
  TrocaDeConversa troca(int minuto, String pergunta, String resposta) =>
      TrocaDeConversa(
        em: DateTime(2026, 12, 24, 14, minuto),
        pergunta: pergunta,
        resposta: resposta,
      );
  final duas = [
    troca(0, 'como liga o motor trifásico?', 'Usa contator e relé térmico.'),
    troca(5, 'qual o contator certo?', 'Depende da corrente do motor.'),
  ];
  check(resumoDeSessao(duas) == null,
      'sessão curta não vira resumo');
  final trocas = [
    troca(0, 'como liga o motor trifásico?', 'Usa contator e relé térmico.'),
    troca(5, 'qual o contator certo?', 'Depende da corrente do motor.'),
    troca(10, 'e o relé térmico?', 'Ajusta pela corrente nominal do motor.'),
    troca(15, 'obrigado', 'De nada.'),
  ];
  final resumo = resumoDeSessao(trocas, agora: DateTime(2026, 12, 24, 15));
  check(resumo != null, 'quatro trocas geram resumo');
  check(resumo!.id.startsWith('sessao-'), 'id do resumo');
  check(resumo.titulo.startsWith('Resumo da sessão —'),
      'título do resumo');
  check(resumo.texto.contains('Sessão de 24/12/2026'),
      'resumo cita a data');
  check(resumo.texto.contains('das 14:00 às 14:15'),
      'resumo cita o período');
  check(resumo.texto.contains('com 4 trocas'), 'resumo conta as trocas');
  check(resumo.texto.contains('Assuntos:'), 'resumo lista assuntos');
  check(resumo.texto.contains('motor'), 'assunto motor no resumo');
  check(resumo.texto.contains('Perguntas:'), 'resumo lista perguntas');
  check(resumo.extras['origem'] == origemResumoSessao,
      'origem resumo-sessao');
  check(ehResumoDeSessao(resumo), 'resumo reconhecido');
  check(resumo.tema == 'contextos', 'resumo fica em contextos');
  final mesmoResumo =
      resumoDeSessao(trocas, agora: DateTime(2026, 12, 25));
  check(mesmoResumo?.id == resumo.id,
      'mesmo trecho gera o mesmo id de resumo');
  check(assuntosDaSessao(trocas).contains('motor'),
      'assuntos da sessão incluem motor');

  // Controle de quando resumir e poda dos resumos antigos.
  check(precisaDeResumoSessao(trocas, const []),
      'sem resumo e com trocas suficientes, precisa resumir');
  check(!precisaDeResumoSessao(trocas, [resumo]),
      'logo depois do resumo, não resume de novo');
  final depois = [
    ...trocas,
    troca(30, 'e o disjuntor?', 'Usa curva C para motor.'),
    troca(35, 'qual a bitola do cabo?', 'Depende da corrente.'),
    troca(40, 'tem que aterrar?', 'Sempre.'),
    troca(45, 'qual a tensão?', '220 V na bancada.'),
  ];
  check(precisaDeResumoSessao(depois, [resumo]),
      'quatro trocas novas disparam outro resumo');
  check(trocasDepoisDoResumo(depois, [resumo]).length == 4,
      'só as trocas depois do resumo contam');

  final muitosResumos = <NotaMemoria>[
    for (var i = 0; i < 7; i++)
      NotaMemoria(
        id: 'sessao-$i',
        titulo: 'Resumo da sessão — $i',
        texto: 'Sessão $i',
        criadaEm: DateTime(2026, 12, 1 + i),
        atualizadaEm: DateTime(2026, 12, 1 + i),
        extras: const {'origem': origemResumoSessao},
      ),
    NotaMemoria(
      id: 'nota-comum',
      titulo: 'Nota comum',
      texto: 'não é resumo',
      criadaEm: DateTime(2026, 12, 20),
      atualizadaEm: DateTime(2026, 12, 20),
    ),
  ];
  final podadas = podarResumosDeSessao(muitosResumos);
  final restantesResumos = podadas.where(ehResumoDeSessao).toList();
  check(restantesResumos.length == maximoResumosDeSessao,
      'poda mantém o máximo de resumos');
  check(restantesResumos.any((n) => n.id == 'sessao-6'),
      'resumo mais recente fica');
  check(!restantesResumos.any((n) => n.id == 'sessao-0'),
      'resumo mais antigo sai primeiro');
  check(podadas.any((n) => n.id == 'nota-comum'),
      'poda nunca remove nota comum');
  final fimDezembro = DateTime(2026, 12, 26).millisecondsSinceEpoch;
  final ate = ultimoResumoAteMs([
    resumo,
    NotaMemoria(
      id: 'outro',
      titulo: 'Outro resumo',
      texto: 'Sessão',
      criadaEm: DateTime(2026, 12, 26),
      atualizadaEm: DateTime(2026, 12, 26),
      extras: {'origem': origemResumoSessao, 'ateMs': '$fimDezembro'},
    ),
  ]);
  check(ate == fimDezembro, 'lê o ateMs do resumo mais recente');

  if (erros == 0) {
    print('OK: memória de fatos — extração automática, conflito sem descarte '
        'e resumo de sessão com poda (7F).');
  } else {
    print('FALHOU: $erros problema(s).');
  }
}
