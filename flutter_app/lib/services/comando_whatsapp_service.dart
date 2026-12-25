import '../core/comando_whatsapp.dart';
import 'sistema_android.dart';

/// Abre o WhatsApp com a mensagem preparada.
class ComandoWhatsAppService {
  const ComandoWhatsAppService();

  /// Abre o WhatsApp para o comando. Devolve `true` quando abriu.
  Future<bool> abrir(ComandoWhatsApp comando) async {
    try {
      return await SistemaAndroid.abrirUrl(comando.link);
    } catch (_) {
      return false;
    }
  }

  /// Alias.
  Future<bool> enviar(ComandoWhatsApp comando) => abrir(comando);
  Future<bool> mandar(ComandoWhatsApp comando) => abrir(comando);
}

/// Alias da classe.
typedef WhatsAppService = ComandoWhatsAppService;
typedef WhatsAppCommandService = ComandoWhatsAppService;
typedef MensagemWhatsAppService = ComandoWhatsAppService;
