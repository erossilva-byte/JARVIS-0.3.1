import 'dart:convert';

import 'package:jarvis_nova/core/skills_catalogo.dart';
import 'package:jarvis_nova/core/sync_pacote.dart' show sha256Hex;

void main() {
  // Vetor fixo (SHA-256 de "abc") garante que o hash é o mesmo do Node.
  assert(sha256Hex('abc') ==
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
  assert(sha256Hex('olá 😀') == sha256Hex('olá 😀'));

  const conteudo = '---\nnome: Revisar texto\ndescricao: Corrige textos.\n'
      'gatilhos: revisar texto, corrigir\n---\n\n'
      '1. Leia o texto inteiro.\n2. Corrija ortografia e concordância.\n';
  final hash = sha256Hex(conteudo);
  final tamanho = utf8.encode(conteudo).length;

  Map<String, Object?> entrada([Map<String, Object?> extra = const {}]) =>
      <String, Object?>{
        'id': 'revisar-texto',
        'nome': 'Revisar texto',
        'descricao': 'Corrige e encurta textos sem mudar o sentido.',
        'url': 'https://skills.exemplo.local/skills/revisar-texto/SKILL.md',
        'hash': hash,
        'tamanho': tamanho,
        'tags': <String>['texto', 'revisão'],
        ...extra,
      };
  Map<String, Object?> catalogo([List<Object?>? skills]) => <String, Object?>{
        'protocolo': protocoloCatalogoSkills,
        'skills': skills ?? <Object?>[entrada()],
      };

  // 1. Validação do catálogo.
  var c = validarCatalogoSkills(catalogo());
  assert(c.ok && c.entradas.length == 1);
  assert(c.entradas[0].id == 'revisar-texto');
  assert(c.entradas[0].hash == hash);
  assert(validarCatalogoSkills(catalogo([entrada({'hash': hash.toUpperCase()})]))
          .entradas[0]
          .hash ==
      hash);
  assert(validarCatalogoSkills(catalogo([entrada({'tags': ['texto', 'texto', ' ']})]))
          .entradas[0]
          .tags
          .length ==
      1);
  assert(validarCatalogoSkills({'skills': [entrada()]}).ok);
  assert(
      validarCatalogoSkills(<Object?>[]).ok == false); // lista solta não é catálogo

  assert(validarCatalogoSkills(null).ok == false);
  assert(validarCatalogoSkills({'protocolo': 'x', 'skills': []}).codigo == 'protocolo');
  assert(validarCatalogoSkills({}).ok == false);
  assert(
      validarCatalogoSkills({
        'skills': List<Object?>.filled(limiteEntradasSkills + 1, entrada()),
      }).codigo ==
          'limite');
  assert(validarCatalogoSkills(catalogo([entrada(), entrada()])).codigo == 'repetida');
  assert(validarCatalogoSkills(catalogo([entrada({'id': 'a b'})])).ok == false);
  assert(validarCatalogoSkills(catalogo([entrada({'nome': '  '})])).ok == false);
  assert(validarCatalogoSkills(catalogo([entrada({'nome': 'Oi\u0000'})])).ok == false);
  assert(validarCatalogoSkills(catalogo([entrada({'descricao': 3})])).ok == false);
  assert(
      validarCatalogoSkills(
              catalogo([entrada({'url': 'http://exemplo.local/skill.md'})]))
          .ok);
  assert(
      validarCatalogoSkills(
              catalogo([entrada({'url': 'ftp://exemplo.local/skill.md'})]))
          .ok ==
          false);
  assert(
      validarCatalogoSkills(catalogo([
        entrada({'url': 'https://eu:segredo@exemplo.local/s.md'})
      ])).ok ==
          false);
  assert(
      validarCatalogoSkills(
              catalogo([entrada({'url': 'https://exemplo.local/a b.md'})]))
          .ok ==
          false);
  assert(validarCatalogoSkills(catalogo([entrada({'hash': ''})])).codigo == 'hash');
  assert(validarCatalogoSkills(catalogo([entrada({'hash': 'abc'})])).codigo == 'hash');
  assert(validarCatalogoSkills(catalogo([entrada({'tamanho': 0})])).codigo == 'tamanho');
  assert(
      validarCatalogoSkills(catalogo([entrada({'tamanho': 1.5})])).codigo ==
          'tamanho');
  assert(
      validarCatalogoSkills(catalogo([
        entrada({'tamanho': limiteConteudoSkillBytes + 1})
      ])).codigo ==
          'limite');
  assert(validarCatalogoSkills(catalogo([entrada({'tags': 'texto'})])).ok == false);
  assert(
      validarCatalogoSkills(catalogo([
        entrada({'tags': List<String>.generate(11, (i) => 't$i')})
      ])).codigo ==
          'limite');
  assert(
      validarCatalogoSkills(catalogo([
        entrada({'tags': <String>['x' * 31]})
      ])).codigo ==
          'limite');

  // 2. Busca.
  final varias = [
    entrada({'id': 'revisar-texto', 'nome': 'Revisar texto', 'descricao': 'Corrige textos.', 'tags': <String>['revisão', 'texto']}),
    entrada({'id': 'fechar-mes', 'nome': 'Fechar mês', 'descricao': 'Conferir contas do mês.', 'tags': <String>['financas']}),
    entrada({'id': 'resumo-reuniao', 'nome': 'Resumo de reunião', 'descricao': 'Gera ata curta.', 'tags': <String>['trabalho']}),
  ];
  final cats = validarCatalogoSkills({'skills': varias}).entradas;
  var b = buscarNoCatalogo(cats, 'revisao');
  assert(b.isNotEmpty && b[0].id == 'revisar-texto', 'busca por acento');
  b = buscarNoCatalogo(cats, 'REUNIAO');
  assert(b.length == 1 && b[0].id == 'resumo-reuniao', 'busca por caixa');
  b = buscarNoCatalogo(cats, 'contas');
  assert(b.length == 1 && b[0].id == 'fechar-mes', 'busca por descrição');
  b = buscarNoCatalogo(cats, 'texto');
  assert(b.isNotEmpty && b[0].id == 'revisar-texto', 'relevância');
  assert(buscarNoCatalogo(cats, 'nao-existe').isEmpty);
  assert(buscarNoCatalogo(cats, '').length == 3);
  assert(buscarNoCatalogo(cats, '', limite: 2).length == 2);
  assert(buscarNoCatalogo(cats, '', limite: 0).length == 3);
  assert(buscarNoCatalogo(const [], 'x').isEmpty);

  // 3. Conferência de integridade.
  final alvo = cats[0];
  var v = verificarConteudoSkill(alvo.paraMapa(), conteudo);
  assert(v.ok && v.verificado && v.hash == hash && v.tamanho == tamanho);
  assert(
      verificarConteudoSkill(alvo.paraMapa(), conteudo.replaceFirst('Leia', 'Liia'))
              .codigo ==
          'hash');
  assert(verificarConteudoSkill(alvo.paraMapa(), conteudo + 'x').codigo == 'tamanho');
  final emoji = 'olá 😀';
  assert(
      verificarConteudoSkill(
              {'hash': sha256Hex(emoji), 'tamanho': utf8.encode(emoji).length}, emoji)
          .ok);
  v = verificarConteudoSkill({'nome': 'Sem hash'}, conteudo);
  assert(!v.ok && v.codigo == 'sem-hash' && !v.verificado);
  assert(verificarConteudoSkill({'hash': hash}, conteudo).codigo == 'sem-tamanho');
  assert(verificarConteudoSkill(alvo.paraMapa(), null).codigo == 'conteudo');
  assert(verificarConteudoSkill(alvo.paraMapa(), 'abc\u0000').codigo == 'conteudo');
  assert(
      verificarConteudoSkill(
              {'hash': hash, 'tamanho': tamanho}, 'a' * (limiteConteudoSkillBytes + 1))
          .codigo ==
          'limite');
  assert(verificarConteudoSkill(null, conteudo).codigo == 'entrada');

  // 4. Revisão e instalação.
  var r = revisarHabilidadeSkill(alvo.paraMapa(), conteudo);
  assert(r.ok && r.verificado, 'revisão verificada');
  assert(r.nome == 'Revisar texto');
  assert(r.gatilhos.contains('revisão'));
  assert(r.origem == 'Skills/revisar-texto.md');
  assert(r.conteudo == conteudo);
  assert(!revisarHabilidadeSkill(alvo.paraMapa(), conteudo + 'x').ok);
  assert(
      revisarHabilidadeSkill(
              {'id': 'x', 'nome': 'X', 'url': 'https://a.local/x.md'}, conteudo)
          .codigo ==
          'sem-hash');
  final vazio = '   ';
  assert(
      revisarHabilidadeSkill({
        'id': 'x',
        'nome': 'X',
        'hash': sha256Hex(vazio),
        'tamanho': utf8.encode(vazio).length,
      }, vazio)
          .codigo ==
          'conteudo', 'markdown vazio');

  r = instalarDoCatalogoSkill(catalogo(), 'revisar-texto', conteudo);
  assert(r.ok && r.verificado && r.id == 'revisar-texto');
  assert(instalarDoCatalogoSkill(c, 'revisar-texto', conteudo).ok);
  assert(instalarDoCatalogoSkill(catalogo(), 'nao-existe', conteudo).codigo ==
      'nao-encontrada');
  assert(instalarDoCatalogoSkill(catalogo(), ' ', conteudo).codigo == 'id');
  assert(instalarDoCatalogoSkill({'skills': 'x'}, 'revisar-texto', conteudo).ok ==
      false);
  assert(instalarDoCatalogoSkill(catalogo(), 'revisar-texto', conteudo + 'x').codigo ==
      'tamanho');
  assert(instalarDoCatalogoSkill(catalogo(), 'revisar-texto',
      conteudo.replaceFirst('Leia', 'Liia'))
      .codigo ==
      'hash');

  assert(textoResumoRevisaoSkill(r).contains('SHA-256 confere'));
  assert(textoResumoRevisaoSkill(r).contains('Skills/revisar-texto.md'));
  final rf = instalarDoCatalogoSkill(catalogo(), 'revisar-texto', 'conteudo errado');
  assert(textoResumoRevisaoSkill(rf).startsWith('Não instalada:'));

  print('ok skills_catalogo');
}
