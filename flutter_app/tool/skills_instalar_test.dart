// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/skills_instalar.dart';

void main() {
  assert(caminhoArquivoSkillSkillsInstalar('abc') == 'Skills/abc.md');
  assert(caminhoArquivoSkillSkillsInstalar('bad/id') == null);
  final h = lerHabilidadeMarkdownSkillsInstalar('# T\npasso 1', 'Skills/x.md');
  assert(h != null && h['nome'] == 'T');
  final m = mesclarHabilidadeSkillsInstalar([], <String, Object?>{'nome': 'A', 'origem': 'Skills/a.md'});
  assert(m.length == 1);
  final hc = habilidadesQueCasamSkillsInstalar([<String, Object?>{'nome': 'Teste', 'gatilhos': <String>['foo']}], 'foo bar');
  assert(hc.isNotEmpty);
  print('ok skills_instalar');
}
