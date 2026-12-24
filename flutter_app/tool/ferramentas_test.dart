// Teste puro do bloco 7A: registro de ferramentas, validação e recibos.
// Rodar: dart --enable-asserts tool/ferramentas_test.dart
import '../lib/core/comandos_android.dart';
import '../lib/core/ferramentas.dart';
import '../lib/core/ferramentas_fase4.dart';
import '../lib/core/ferramentas_fase5.dart';

void main() {
  var erros = 0;
  void check(bool cond, String msg) {
    if (!cond) {
      erros++;
      print('FALHA: $msg');
    }
  }

  // Catálogo: sem duplicatas e cobrindo Fases 4/5 e comandos Android.
  final catalogo = catalogoFerramentas();
  check(catalogo.isNotEmpty, 'catálogo não vazio');
  final registro = registroPadrao;
  check(registro.length == catalogo.length, 'registro sem repetição');
  check(registro.keys.toSet().length == catalogo.length, 'ids únicos');

  for (final f in FerramentaFase4.values) {
    check(registro.containsKey(f.id), 'Fase 4 no registro: ${f.id}');
    final r = registro[f.id]!;
    check(r.dominio == 'fase4', 'domínio fase4 de ${f.id}');
    check(r.exigeConfirmacao == f.exigeConfirmacao,
        'confirmação de ${f.id} igual à Fase 4');
  }
  for (final f in FerramentaFase5.values) {
    check(registro.containsKey(f.id), 'Fase 5 no registro: ${f.id}');
    final r = registro[f.id]!;
    check(r.dominio == 'fase5', 'domínio fase5 de ${f.id}');
    check(!r.exigeConfirmacao, 'Fase 5 reversível não confirma: ${f.id}');
  }
  for (final acao in acoesAndroid) {
    check(registro.containsKey('android.${acao.nome}'),
        'comando Android no registro: ${acao.nome}');
  }
  for (final id in const [
    'palco.buscar',
    'tela.abrir',
    'app.acao',
    'contato.apelido',
    'pessoa.ficha',
    'midia.controlar',
    'hermes.plano',
    'web.buscar',
    'codigo.executar',
  ]) {
    check(registro.containsKey(id), 'rota da Fase 7A no registro: $id');
  }
  check(registro['pessoa.ficha']!.exigeConfirmacao,
      'ficha de pessoa exige consentimento');
  check(registro['codigo.executar']!.risco == RiscoFerramenta.irreversivel,
      'rodar código é irreversível');
  check(registro['codigo.executar']!.exigeConfirmacao,
      'rodar código exige confirmação');
  check(
      validarChamada(
              const ChamadaFerramenta(ferramenta: 'codigo.executar'))!
          .contains('linguagem'),
      'codigo.executar exige linguagem e código');

  // Risco e confirmação.
  final enviar = registro['gmail.enviar']!;
  check(enviar.risco == RiscoFerramenta.irreversivel, 'envio é irreversível');
  check(enviar.exigeConfirmacao, 'envio exige confirmação');
  check(registro['gmail.listar']!.risco == RiscoFerramenta.ler,
      'listar é leitura');
  check(!registro['gmail.listar']!.exigeConfirmacao,
      'listar não pede confirmação');
  check(registro['gmail.responder']!.exigeConfirmacao,
      'rascunho de resposta confirma, como na Fase 4');
  check(registro['android.lanterna']!.risco == RiscoFerramenta.alterar,
      'lanterna altera estado');
  check(registro['android.localizacao']!.risco == RiscoFerramenta.ler,
      'localização só lê');

  // Registro repetido ou sem id é erro de código.
  var repetiu = false;
  try {
    registroUnico(const [
      FerramentaRegistro(id: 'a', nome: 'A', risco: RiscoFerramenta.ler),
      FerramentaRegistro(id: 'a', nome: 'B', risco: RiscoFerramenta.ler),
    ]);
  } on ArgumentError {
    repetiu = true;
  }
  check(repetiu, 'id repetido derruba o registro');
  var vazio = false;
  try {
    registroUnico(const [
      FerramentaRegistro(id: '  ', nome: 'A', risco: RiscoFerramenta.ler),
    ]);
  } on ArgumentError {
    vazio = true;
  }
  check(vazio, 'id vazio derruba o registro');

  // Validação de chamada.
  final semDestino = ChamadaFerramenta(
    ferramenta: 'gmail.enviar',
    parametros: const {'corpo': 'oi'},
  );
  check(validarChamada(semDestino)!.contains('destinatario'),
      'falta parâmetro obrigatório é explicado');
  check(validarChamada(const ChamadaFerramenta(ferramenta: 'nao.existe'))!
          .contains('desconhecida'),
      'ferramenta desconhecida é recusada');
  check(
      validarChamada(const ChamadaFerramenta(
              ferramenta: 'gmail.enviar',
              parametros: {'destinatario': 'Ana', 'corpo': 'oi'})) ==
          null,
      'chamada completa passa');
  check(validarChamada(const ChamadaFerramenta(ferramenta: 'gmail.listar')) ==
      null, 'ferramenta sem parâmetros obrigatórios passa');

  // Recibo de sucesso exige evidência.
  final chamada = const ChamadaFerramenta(
    ferramenta: 'briefing.resumo',
    textoOriginal: 'resumo do dia',
  );
  final ok = reciboDeSucesso(
    chamada,
    evidencia: 'Resumo: 2 e-mails e 1 evento.',
    quando: DateTime.fromMillisecondsSinceEpoch(1000),
  );
  check(ok.ok, 'recibo de sucesso é ok');
  check(!ok.pendenteDeConfirmacao, 'sucesso não fica pendente');
  check(ok.evidencia == 'Resumo: 2 e-mails e 1 evento.',
      'evidência guardada no recibo');
  check(ok.quandoMs == 1000, 'horário do recibo');
  check(ok.ferramenta == 'briefing.resumo', 'ferramenta do recibo');
  check(ok.id.isNotEmpty, 'recibo tem id');
  var semProva = false;
  try {
    reciboDeSucesso(chamada, evidencia: '   ');
  } on ArgumentError {
    semProva = true;
  }
  check(semProva, 'sucesso sem evidência é recusado');

  // Recibo de falha e de pendência.
  final falha = reciboDeFalha(chamada, motivo: 'sem conta conectada');
  check(!falha.ok, 'falha não é ok');
  check(falha.motivo == 'sem conta conectada', 'falha guarda o motivo');
  final semMotivo = reciboDeFalha(chamada, motivo: '');
  check(semMotivo.motivo.isNotEmpty, 'falha sem motivo ganha texto padrão');
  final pendente = reciboPendente(chamada, pergunta: 'Enviar o e-mail?');
  check(!pendente.ok, 'pendência não é sucesso');
  check(pendente.pendenteDeConfirmacao, 'pendência marcada');
  check(pendente.motivo == 'Enviar o e-mail?', 'pendência traz a pergunta');

  // Ids não repetem nem no mesmo milissegundo.
  final outro = reciboDeSucesso(chamada,
      evidencia: 'outro', quando: DateTime.fromMillisecondsSinceEpoch(1000));
  check(outro.id != ok.id, 'dois recibos no mesmo ms não repetem id');

  // JSON ida e volta.
  final mapa = ok.paraMapa();
  final voltou = ReciboFerramenta.deMapa(mapa);
  check(voltou != null, 'recibo volta do mapa');
  check(voltou!.ok == ok.ok && voltou.motivo == ok.motivo, 'campos preservados');
  check(voltou.evidencia == ok.evidencia, 'evidência preservada');
  check(ReciboFerramenta.deMapa(const {'ferramenta': ''}) == null,
      'mapa inválido vira nulo');

  // Resumo para a tela/histórico.
  check(resumoDoRecibo(ok).startsWith('ok ·'), 'resumo de sucesso');
  check(resumoDoRecibo(falha).startsWith('falha ·'), 'resumo de falha');
  check(resumoDoRecibo(pendente).contains('aguardando confirmação'),
      'resumo de pendência');

  // Histórico com teto.
  final hist = HistoricoDeRecibos(limite: 3);
  for (var i = 0; i < 5; i++) {
    hist.adicionar(reciboDeFalha(chamada, motivo: 'falha $i'));
  }
  check(hist.total == 3, 'histórico respeita o teto');
  check(hist.itens.first.motivo == 'falha 2', 'o mais antigo sai primeiro');
  check(hist.ultimo!.motivo == 'falha 4', 'último recibo é o mais novo');
  hist.limpar();
  check(hist.total == 0 && hist.ultimo == null, 'limpar zera o histórico');

  if (erros == 0) {
    print('OK: ferramentas — registro, risco, validação e recibos (7A).');
  } else {
    print('FALHOU: $erros problema(s).');
  }
}
