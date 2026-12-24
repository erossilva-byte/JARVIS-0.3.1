import 'package:material_ui/material_ui.dart';

import '../core/acessibilidade.dart';
import '../core/acessibilidade_objetivo.dart';
import 'acessibilidade_service.dart';

/// Serviço da automação orientada a objetivo: usa o serviço de tela do 095/096
/// e expõe a barra de PARAR. O objetivo só roda enquanto a barra não for
/// tocada.
class AcessibilidadeObjetivoService {
  AcessibilidadeObjetivoService({AcessibilidadeService? tela})
      : _tela = tela ?? AcessibilidadeService();

  final AcessibilidadeService _tela;

  ObjetivoDeTela? objetivoAtual;

  Future<void> iniciarObjetivo(String texto) async {
    BarraDeParada.limpar();
    objetivoAtual = AcessibilidadeObjetivo.interpretarObjetivo(texto);
  }

  Future<void> parar() async {
    BarraDeParada.parar();
    if (objetivoAtual != null) {
      objetivoAtual = objetivoAtual!.copiarCom(
        estado: EstadoAutomacaoObjetivo.paradaPeloUsuario,
      );
    }
  }

  bool get paradaPedida => BarraDeParada.parada;

  AcessibilidadeService get tela => _tela;
}
