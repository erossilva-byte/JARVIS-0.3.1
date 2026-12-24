// Teste puro do bloco 7G: acessibilidade orientada a objetivo e barra de PARAR.
// Rodar: dart --enable-asserts tool/acessibilidade_objetivo_test.dart
import '../lib/core/acessibilidade.dart';
import '../lib/core/acessibilidade_objetivo.dart';
import '../lib/core/tela_assistida.dart';

void main() {
  var erros = 0;
  void check(bool cond, String msg) {
    if (!cond) {
      erros++;
      print('FALHA: $msg');
    }
  }

  check(appsBloqueadosNaAutomacao.contains('com.nu.production'),
      'lista de apps bloqueados inclui banco');
  check(appBloqueadoNaAutomacao('com.nu.production'),
      'app de banco é bloqueado');
  check(!appBloqueadoNaAutomacao('com.whatsapp'),
      'app comum não é bloqueado');
  check(appProibidoNaAutomacao('com.picpay'), 'apelido do bloqueio funciona');
  check(pacoteBloqueadoNaAutomacao('com.android.vending'),
      'loja de apps é bloqueada');

  final campoSenha = const ElementoDeTela(
      texto: 'Senha', pacote: 'com.whatsapp', campo: true);
  final campoComum = const ElementoDeTela(
      texto: 'Mensagem', pacote: 'com.whatsapp', campo: true);
  check(campoDeSenha(campoSenha), 'campo de senha é reconhecido');
  check(!campoDeSenha(campoComum), 'campo comum não é senha');
  check(naoDigita, 'automação não digita');
  check(naoDigitaEmCampoDeSenha, 'automação não digita em senha');
  check(naoDigitaEmCampoDeTexto, 'automação não digita em campo de texto');

  check(interpretarObjetivo('') == null, 'objetivo vazio é null');
  check(interpretarObjetivo('como tocar violão') == null,
      'pergunta não vira objetivo');
  final objetivo = interpretarObjetivo('enviar mensagem para Ana');
  check(objetivo != null && objetivo.texto == 'enviar mensagem para Ana',
      'objetivo válido é criado');
  check(objetivo!.estado == EstadoAutomacaoObjetivo.parada,
      'objetivo começa parado');

  check(objetivoDeAutomacao('meu objetivo é enviar'), 'gatilho de objetivo');
  check(!objetivoDeAutomacao(''), 'texto vazio não é objetivo');

  // Barra de PARAR.
  BarraDeParada.limpar();
  check(!BarraDeParada.parada, 'barra começa desligada');
  check(BarraDeParada.rotulo == 'PARAR', 'rótulo da barra é PARAR');
  check(BarraDeParada.chave == 'barra-stop', 'chave da barra-stop');
  check(BarraDeParada.valueKey == 'barra-stop', 'valueKey da barra-stop');
  pararTudoNaTela();
  check(BarraDeParada.parada, 'pararTudoNaTela aciona a barra');
  check(paradaPedida(), 'paradaPedida reflete a barra');
  check(automacaoParada(), 'automacaoParada reflete a barra');
  pararAutomacao();
  check(BarraDeParada.parada, 'pararAutomacao mantém a parada');
  pararAutomacaoDeTela();
  check(BarraDeParada.parada, 'pararAutomacaoDeTela mantém a parada');
  BarraDeParada.limpar();
  check(!BarraDeParada.parada, 'limpar desliga a barra');

  // Verificação de resultado.
  const antes = TelaVista(
    pacote: 'com.whatsapp',
    titulo: 'Conversa',
    impressao: 'aaaa',
    textos: ['Oi'],
    acoes: [],
    quantidade: 1,
    limitada: false,
  );
  const depois = TelaVista(
    pacote: 'com.whatsapp',
    titulo: 'Conversa',
    impressao: 'bbbb',
    textos: ['Oi', 'Enviado'],
    acoes: [],
    quantidade: 2,
    limitada: false,
  );
  check(resultadoApareceuNaTela(antes: antes, depois: depois),
      'resultado apareceu quando a tela mudou');
  check(!resultadoApareceuNaTela(antes: antes, depois: antes),
      'sem mudança, sem resultado');

  check(limitePassosObjetivo == 12, 'limite de passos do objetivo');
  check(limiteSegundosObjetivo == 120, 'limite de segundos do objetivo');
  check(fraseDaBarraDeParada.contains('PARAR'),
      'frase da barra cita PARAR');
  check(escopoDaAutomacaoObjetivo.contains('não digita'),
      'escopo diz que não digita');

  final comando = const EsperarElemento('Enviar');
  check(comando.resumo.contains('Enviar'), 'comando esperar elemento');
  check(const VoltarNaTela().resumo == 'voltar', 'comando voltar');
  check(const IrParaHome().resumo.contains('inicial'), 'comando home');
  check(const CapturarArvore().resumo.contains('árvore'),
      'comando capturar árvore');
  check(const PararAutomacaoObjetivo().resumo.contains('parar'),
      'comando parar automação');

  check(AutomacaoObjetivo.interpretar('abrir o app') != null,
      'AutomacaoObjetivo interpreta');
  AutomacaoObjetivo.parar();
  check(AutomacaoObjetivo.paradaPedida(), 'AutomacaoObjetivo.parar');
  AutomacaoObjetivo.limparParada();
  check(!AutomacaoObjetivo.paradaPedida(), 'AutomacaoObjetivo.limparParada');

  if (erros == 0) {
    print('OK: acessibilidade orientada a objetivo — apps bloqueados, barra '
        'de PARAR, verificação de resultado e comandos (7G).');
  } else {
    print('FALHOU: $erros problema(s).');
  }
}
