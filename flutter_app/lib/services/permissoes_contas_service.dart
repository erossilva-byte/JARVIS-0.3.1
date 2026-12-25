/// Serviço fino para permissões, contas e segurança do aparelho (item 8).
///
/// Dart puro: só repassa para os núcleos. A pedida real de permissão, o
/// cofre de contas e a leitura dos sinais do Android ficam nas telas.
library;

import '../core/permissoes.dart' as permissoes;
import '../core/permissoes.dart' show EstadoPermissao;
import '../core/contas.dart' as contas;
import '../core/contas.dart' show ContaUsuario;
import '../core/seguranca_aparelho.dart' as seguranca;
import '../core/seguranca_aparelho.dart' show RelatorioSegurancaAparelho;

class PermissoesContasService {
  const PermissoesContasService();

  // Permissões.
  List<String> permissoesFaltando(Map<String, EstadoPermissao> e) =>
      permissoes.permissoesFaltando(e);
  String resumoPermissoes(Map<String, EstadoPermissao> e) =>
      permissoes.resumoPermissoes(e);
  bool podeOuvir(Map<String, EstadoPermissao> e) => permissoes.appPodeOuvir(e);

  // Contas.
  ContaUsuario? contaAtiva(List<ContaUsuario> c) => contas.contaAtiva(c);
  List<ContaUsuario> trocarContaAtiva(List<ContaUsuario> c, String id) =>
      contas.trocarContaAtiva(c, id);
  String resumoContas(List<ContaUsuario> c) => contas.resumoContas(c);

  // Segurança do aparelho.
  RelatorioSegurancaAparelho verificar(Map<String, Object?> s) =>
      seguranca.verificarSegurancaAparelho(s);
}
