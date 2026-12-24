import '../core/canais_remotos.dart';

/// Serviço dos canais remotos. A rede real fica aqui; o núcleo puro decide.
class CanaisRemotosService {
  CanaisRemotosService({this.canal});

  final CanalRemoto? canal;

  Future<bool> enviar(MensagemDeCanal mensagem) async {
    if (canal == null) return false;
    if (!canalSuportado(mensagem.canal)) return false;
    return canal!.enviar(mensagem);
  }

  Future<List<MensagemDeCanal>> receber({int limite = 20}) async {
    if (canal == null) return const <MensagemDeCanal>[];
    return canal!.receber(limite: limite);
  }
}
