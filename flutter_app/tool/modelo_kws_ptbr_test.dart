// Teste puro do modelo KWS pt-BR (Fase 3).
// Rodar: /tmp/dart-sdk/bin/dart --packages=/tmp/dartpkg/package_config.json --enable-asserts tool/modelo_kws_ptbr_test.dart
import '../lib/core/modelo_kws.dart';

void main() {
  var erros = 0;
  void check(bool cond, String msg) {
    if (!cond) {
      erros++;
      print('FALHA: $msg');
    }
  }

  // Catálogo: dois modelos conhecidos.
  check(ModeloKws.values.length == 2, 'dois modelos conhecidos');
  check(CatalogoModeloKws.gigaSpeech.idioma == 'en', 'GigaSpeech é inglês');
  check(CatalogoModeloKws.ptBr.idioma == 'pt-BR', 'ptBr é pt-BR');
  check(CatalogoModeloKws.padrao == ModeloKws.gigaSpeech,
      'padrão é GigaSpeech');

  // Ordem de preferência.
  final comPt = CatalogoModeloKws.ordemDePreferencia(ptBrDisponivel: true);
  check(comPt.first == ModeloKws.ptBr,
      'com pt-BR disponível, pt-BR primeiro');
  check(comPt.contains(ModeloKws.gigaSpeech),
      'GigaSpeech como reserva');
  final semPt = CatalogoModeloKws.ordemDePreferencia(ptBrDisponivel: false);
  check(semPt.first == ModeloKws.gigaSpeech,
      'sem pt-BR, GigaSpeech primeiro');
  check(semPt.length == 1, 'sem pt-BR, só GigaSpeech');

  // Seleção.
  check(
      SelecaoModeloKws.primeiro(
              preferido: ModeloKws.ptBr, ptBrDisponivel: true) ==
          ModeloKws.ptBr,
      'seleciona pt-BR quando disponível');
  check(
      SelecaoModeloKws.primeiro(
              preferido: ModeloKws.ptBr, ptBrDisponivel: false) ==
          ModeloKws.gigaSpeech,
      'fallback para GigaSpeech quando pt-BR indisponível');
  check(
      SelecaoModeloKws.primeiro(
              preferido: ModeloKws.gigaSpeech, ptBrDisponivel: true) ==
          ModeloKws.gigaSpeech,
      'GigaSpeech preferido fica GigaSpeech');

  // Avisos não vazios.
  check(SelecaoModeloKws.avisoPtBrIndisponivel().isNotEmpty,
      'aviso pt-BR indisponível não vazio');
  check(SelecaoModeloKws.avisoNenhumModelo().isNotEmpty,
      'aviso nenhum modelo não vazio');
  check(SelecaoModeloKws.avisoNenhumModelo().contains('surdo') == false,
      'aviso não usa conjunto padrão');

  // Chave de preferência.
  check(CatalogoModeloKws.chaveModeloAtivo == 'jarvis.kws.modelo',
      'chave do modelo ativo');

  if (erros == 0) {
    print('OK: modelo_kws_ptbr — seleção, preferência, fallback e avisos (Fase 3).');
  } else {
    print('FALHOU: $erros problema(s).');
  }
}
