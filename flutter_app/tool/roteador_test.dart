// Teste puro do bloco 7A: roteador único (uma família por pedido).
// Rodar: dart --enable-asserts tool/roteador_test.dart
import '../lib/core/ferramentas.dart';
import '../lib/core/roteador.dart';

void main() {
  var erros = 0;
  void check(bool cond, String msg) {
    if (!cond) {
      erros++;
      print('FALHA: $msg');
    }
  }

  RotaRoteador? rota(String texto) => decidirRota(texto);

  // Palco.
  final palco = rota('mostra fotos de motor trifásico');
  check(palco?.origem == OrigemRota.palco, 'palco: origem');
  check(palco?.ferramenta.id == 'palco.buscar', 'palco: ferramenta');
  check(palco?.parametros['tipo'] == 'imagem', 'palco: tipo imagem');
  check((palco?.parametros['consulta'] ?? '').toString().contains('motor'),
      'palco: consulta');

  // Tela do próprio JARVIS.
  final tela = rota('abre o modo visão');
  check(tela?.origem == OrigemRota.tela, 'tela: origem');
  check(tela?.ferramenta.id == 'tela.abrir', 'tela: ferramenta');
  check(tela?.parametros['tela'] == 'visao', 'tela: visao');

  // Apelido.
  final apelido = rota('o apelido do Murilo é Murilin');
  check(apelido?.origem == OrigemRota.apelido, 'apelido: origem');
  check(apelido?.ferramenta.id == 'contato.apelido', 'apelido: ferramenta');

  // Ficha de pessoa.
  final ficha = rota('cria a ficha de Murilo, que tem 16 anos');
  check(ficha?.origem == OrigemRota.ficha, 'ficha: origem');
  check(ficha?.ferramenta.id == 'pessoa.ficha', 'ficha: ferramenta');
  check(ficha?.exigeConfirmacao == true, 'ficha exige confirmação');

  // App de terceiro já na ação.
  final app = rota('abre o WhatsApp na conversa da Ana');
  check(app?.origem == OrigemRota.appComAcao, 'app com ação: origem');
  check(app?.ferramenta.id == 'app.acao', 'app com ação: ferramenta');

  // Briefing da Fase 5, sem virar abrir app.
  final aviso = rota('desliga o aviso de e-mail');
  check(aviso?.origem == OrigemRota.fase5, 'desligar aviso é Fase 5');
  check(aviso?.ferramenta.id == 'briefing.desligar_email',
      'desligar aviso: ferramenta');
  check(aviso?.parametros['secao'] == 'emails', 'desligar aviso: seção');
  final resumo = rota('Resumo do dia');
  check(resumo?.origem == OrigemRota.fase5, 'resumo do dia: origem');
  check(resumo?.ferramenta.id == 'briefing.resumo', 'resumo do dia: ferramenta');

  // Fase 4.
  final email = rota('o que tenho de importante no e-mail?');
  check(email?.origem == OrigemRota.fase4, 'e-mail importante: origem');
  check(email?.ferramenta.id == 'gmail.listar', 'e-mail importante: ferramenta');
  final envio = rota('manda um e-mail pro João dizendo que chego às 14h');
  check(envio?.ferramenta.id == 'gmail.enviar', 'envio: ferramenta');
  check(envio?.exigeConfirmacao == true, 'envio exige confirmação');
  final evento = rota('cria um evento reunião com João amanhã às 10h');
  check(evento?.ferramenta.id == 'agenda.criar', 'evento: ferramenta');

  // Comando Android.
  final whats = rota('abre o WhatsApp');
  check(whats?.origem == OrigemRota.android, 'abrir app: origem');
  check(whats?.ferramenta.id == 'android.abrir_app', 'abrir app: ferramenta');
  final volume = rota('aumenta o volume');
  check(volume?.ferramenta.id == 'android.volume', 'volume: ferramenta');
  final alarme = rota('alarme 7:30');
  check(alarme?.ferramenta.id == 'android.alarme', 'alarme: ferramenta');
  check(alarme?.parametros['hora'] == 7 && alarme?.parametros['minuto'] == 30,
      'alarme: hora e minuto');

  // Música do aparelho.
  final musica = rota('toca uma música');
  check(musica?.origem == OrigemRota.midia, 'música: origem');
  check(musica?.ferramenta.id == 'midia.controlar', 'música: ferramenta');

  // Busca web com citação (7D): “pesquisa X” vira web.buscar.
  final web = rota('pesquisa energia solar');
  check(web?.origem == OrigemRota.web, 'web: origem');
  check(web?.ferramenta.id == 'web.buscar', 'web: ferramenta');
  check(web?.parametros['consulta'] == 'energia solar', 'web: consulta');
  final webComResumo = rota('pesquisa sobre energia solar e me resume');
  check(webComResumo?.origem == OrigemRota.web,
      'web com pedido de resumo ainda é busca');
  check(webComResumo?.parametros['consulta'] == 'energia solar',
      'web: consulta sem o pedido de resumo');

  // Sandbox de código (7E): “executa no sandbox: <código>” vira codigo.executar.
  final sandbox = rota('executa no sandbox: print(2 + 2)');
  check(sandbox?.origem == OrigemRota.codigo, 'sandbox: origem');
  check(sandbox?.ferramenta.id == 'codigo.executar', 'sandbox: ferramenta');
  check(sandbox?.parametros['linguagem'] == 'python', 'sandbox: linguagem');
  check(sandbox?.parametros['codigo'] == 'print(2 + 2)', 'sandbox: código');
  check(sandbox?.exigeConfirmacao == true, 'sandbox exige confirmação');
  final sandboxJs =
      rota('roda esse javascript no sandbox: console.log(6 * 7)');
  check(sandboxJs?.origem == OrigemRota.codigo, 'sandbox JS: origem');
  check(sandboxJs?.parametros['linguagem'] == 'javascript',
      'sandbox JS: linguagem');
  check(rota('o que é sandbox?') == null, 'conversa sobre sandbox não vira rota');

  // Plano do Hermes só quando pedido.
  final plano = rota('planeja isso passo a passo');
  check(plano?.origem == OrigemRota.hermes, 'plano: origem');
  check(plano?.ferramenta.id == 'hermes.plano', 'plano: ferramenta');

  // Conversa e pergunta não viram rota.
  for (final conversa in const [
    'que horas são?',
    'como está o tempo?',
    'o que é impedância?',
    'oi',
    'explique o que é corrente elétrica',
  ]) {
    check(rota(conversa) == null, 'conversa virou rota: "$conversa"');
  }

  // Determinístico e uma rota só.
  final a = rota('mostra fotos de motor trifásico');
  final b = rota('mostra fotos de motor trifásico');
  check(a?.ferramenta.id == b?.ferramenta.id && a?.origem == b?.origem,
      'mesmo texto, mesma rota');

  // Toda rota reconhecida tem chamada válida no registro.
  for (final texto in const [
    'mostra fotos de motor trifásico',
    'abre o modo visão',
    'o apelido do Murilo é Murilin',
    'cria a ficha de Murilo, que tem 16 anos',
    'abre o WhatsApp na conversa da Ana',
    'desliga o aviso de e-mail',
    'Resumo do dia',
    'o que tenho de importante no e-mail?',
    'manda um e-mail pro João dizendo que chego às 14h',
    'cria um evento reunião com João amanhã às 10h',
    'abre o WhatsApp',
    'aumenta o volume',
    'alarme 7:30',
    'toca uma música',
    'planeja isso passo a passo',
    'pesquisa energia solar',
    'pesquisa sobre energia solar e me resume',
    'executa no sandbox: print(2 + 2)',
    'roda esse javascript no sandbox: console.log(6 * 7)',
  ]) {
    final r = rota(texto);
    check(r != null, 'rota ausente para "$texto"');
    if (r != null) {
      check(validarChamada(r.chamada) == null,
          'chamada inválida em "$texto": ${validarChamada(r.chamada)}');
      check(r.descricao.trim().isNotEmpty, 'rota sem descrição: "$texto"');
    }
  }

  if (erros == 0) {
    print('OK: roteador — uma rota por pedido, conversa preservada (7A).');
  } else {
    print('FALHOU: $erros problema(s).');
  }
}
