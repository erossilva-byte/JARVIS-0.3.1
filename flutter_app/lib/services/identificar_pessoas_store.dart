import 'package:shared_preferences/shared_preferences.dart';

/// Interruptor "identificar pessoas" — Fase 2, bloco 2C.
///
/// Fica numa preferência do Flutter (`jarvis.pessoas.identificarVoz`, padrão
/// ligado) que o Android lê em `flutter.jarvis.pessoas.identificarVoz`. Não
/// guarda vetor nem nome: só a escolha de mostrar ou não quem falou.
///
/// Fora da lista fechada de backup (`backup.dart`): é ajuste local do
/// aparelho, não configuração para exportar.
class IdentificarPessoasStore {
  const IdentificarPessoasStore();

  static const String chave = 'jarvis.pessoas.identificarVoz';
  static const String chaveNativa = 'flutter.jarvis.pessoas.identificarVoz';

  /// Cópia em memória para o controlador consultar sem esperar disco.
  /// Padrão: ligado; o Android só calcula nome quando a preferência permite.
  static bool ativoAgora = true;

  /// Lê a preferência; sem armazenamento responde o padrão (ligado).
  Future<bool> carregar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final valor = prefs.getBool(chave) ?? true;
      ativoAgora = valor;
      return valor;
    } catch (_) {
      return ativoAgora;
    }
  }

  Future<bool> definir(bool ligado) async {
    ativoAgora = ligado;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(chave, ligado);
    } catch (_) {
      // Sem preferência, a cópia em memória ainda vale para esta sessão.
    }
    return ligado;
  }
}
