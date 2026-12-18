/// Troca de timbre pela pílula do topo — bloco 201 (Fase 4 do roteiro).
///
/// O roteiro lista, entre as sugestões extras da pílula, “trocar timbre”. Os
/// perfis de timbre já existem (`core/timbre_voz.dart`, tela de timbre, canal
/// de voz); faltava um controle na pílula que trocasse de perfil sem abrir o
/// app e dissesse honestamente o que aconteceu.
///
/// A regra é curta: o botão avança para o próximo perfil em ciclo
/// (Grave → Natural → Ágil → Rápida → Grave). O relato só diz “aplicado agora”
/// quando a síntese confirmou; se só ficou gravado, diz que a próxima fala usa
/// o novo timbre. Falha vira frase com o motivo, nunca sucesso.
///
/// Dart puro: quem lê e grava o perfil é `services/acoes_da_pilula_service.dart`.
library;

import 'timbre_voz.dart';

/// Id do próximo perfil de timbre depois de [atualId], em ciclo.
///
/// Id desconhecido ou vazio cai no padrão (`grave`) e o próximo é `natural`.
String proximoTimbre(String? atualId) {
  final atual = timbreDe(atualId).id;
  final perfis = perfisTimbre;
  final indice = perfis.indexWhere((perfil) => perfil.id == atual);
  if (indice < 0) return perfis.first.id;
  return perfis[(indice + 1) % perfis.length].id;
}

/// Relato honesto depois de gravar o perfil.
///
/// [aplicado] é o que a síntese respondeu: falso não vira “aplicado”.
String relatoDoTimbre(PerfilTimbre perfil, {required bool aplicado}) {
  final base = 'Timbre ${perfil.nome}: tom '
      '${perfil.pitch.toStringAsFixed(2)} e ritmo '
      '${perfil.velocidade.toStringAsFixed(2)}.';
  if (aplicado) return '$base Aplicado agora.';
  return '$base Gravado, mas a síntese ainda não aplicou agora; '
      'a próxima fala já usa o novo timbre.';
}

/// Frase curta quando a troca falha, com o motivo quando o canal explicou.
String falhaAoTrocarTimbre(String motivo) {
  final limpo = motivo.trim();
  if (limpo.isEmpty) return 'Não consegui trocar o timbre agora.';
  return 'Não consegui trocar o timbre: $limpo';
}
