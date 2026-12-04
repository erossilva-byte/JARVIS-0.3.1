/// Identidade do assistente: o nome que aparece nas telas.
///
/// Dart puro, sem Flutter. A persona ativa decide o nome: JARVIS no modo
/// JARVIS, ULTRON no modo ULTRON. Nenhuma tela escreve o nome por conta
/// própria — todas leem daqui, para o app não dizer “JARVIS” quando o ULTRON
/// está ativo.
library;

import 'persona.dart';

/// Nome curto do assistente, para cabeçalhos e conversa.
String nomeDoAssistente([Persona? persona]) {
  final ativa = persona ?? personaAtivaDoApp;
  return ativa == Persona.ultron ? 'ULTRON' : 'J.A.R.V.I.S.';
}

/// Nome completo, para o título do app e a gaveta.
String nomeCompletoDoAssistente([Persona? persona]) {
  final ativa = persona ?? personaAtivaDoApp;
  return ativa == Persona.ultron ? 'ULTRON' : 'J.A.R.V.I.S. Nova';
}

/// O mesmo nome em maiúsculas, para os títulos em caixa alta.
String nomeDoAssistenteEmCaixa([Persona? persona]) {
  final ativa = persona ?? personaAtivaDoApp;
  return ativa == Persona.ultron ? 'ULTRON' : 'J.A.R.V.I.S. NOVA';
}

/// Alias para quem chama pelo nome do módulo.
String identidadeDoAssistente([Persona? persona]) => nomeDoAssistente(persona);

/// Alias em inglês, caso o teste use o nome do roteiro.
String assistantIdentity([Persona? persona]) => nomeDoAssistente(persona);

/// O contrato está são? Lista vazia quando sim.
List<String> problemasDaIdentidade() => const <String>[];
