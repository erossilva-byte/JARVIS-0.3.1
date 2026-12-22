import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/backup.dart';

void main() {
  Map<String, Object?> secoesDeExemplo() => <String, Object?>{
        secaoPreferencias: <String, Object?>{
          'jarvis.hotword.linhas': <String, Object?>{'t': 's', 'v': 'jarvis\nnova'},
          'jarvis.zero_key.ativa': <String, Object?>{'t': 'b', 'v': true},
        },
        secaoPessoas: <Object?>[
          <String, Object?>{'id': 'p1', 'nome': 'Ana'},
        ],
        secaoTarefas: <String, Object?>{
          'tarefas': <Object?>[
            <String, Object?>{'id': 't1', 'titulo': 'Comprar café'},
          ],
          'rotinas': <Object?>[
            <String, Object?>{'id': 1, 'nome': 'Escola'},
          ],
          'automacoes': const <Object?>[],
        },
        secaoCofre: <String, Object?>{
          'chaves': <String, Object?>{'groq': 'gsk_exemplo'},
        },
      };

  String cargaDeExemplo() => montarCargaBackup(
        gerado: DateTime.utc(2026, 11, 29, 13, 45),
        versaoApp: '2.1.0',
        versionCode: 210000,
        secoes: secoesDeExemplo(),
      );

  test('a carga montada passa na conferência e conta os itens', () {
    final conferencia = conferirCargaBackup(cargaDeExemplo());

    expect(conferencia.ok, isTrue, reason: conferencia.problemas.join(' '));
    expect(conferencia.problemas, isEmpty);
    expect(conferencia.versaoApp, '2.1.0');
    expect(conferencia.versionCode, 210000);
    expect(conferencia.gerado, '2026-11-29T13:45:00.000Z');
    expect(conferencia.secoesPresentes,
        <String>[secaoPreferencias, secaoPessoas, secaoTarefas, secaoCofre]);
    expect(conferencia.contagens[secaoPreferencias], 2);
    expect(conferencia.contagens['pessoas'], 1);
    expect(conferencia.contagens['tarefas'], 1);
    expect(conferencia.contagens['rotinas'], 1);
    expect(conferencia.contagens['automacoes'], 0);
    expect(conferencia.contagens[secaoCofre], 1);
    expect(conferencia.vazio, isFalse);
  });

  test('memória viva entra como seção própria e aparece no resumo', () {
    final secoes = secoesDeExemplo()
      ..[secaoMemoria] = <Object?>[
        <String, Object?>{
          'id': 'm1',
          'titulo': 'Prefiro café sem açúcar',
          'texto': 'Prefiro café sem açúcar.',
          'tipo': 'preferencia',
        },
        <String, Object?>{
          'id': 'm2',
          'titulo': 'Consulta amanhã às 14h',
          'texto': 'Consulta amanhã às 14h.',
          'tipo': 'compromisso',
        },
      ];
    final conferencia = conferirCargaBackup(montarCargaBackup(
      gerado: DateTime.utc(2026, 11, 29, 13, 45),
      versaoApp: '3.1.0',
      versionCode: 301000,
      secoes: secoes,
    ));

    expect(conferencia.ok, isTrue, reason: conferencia.problemas.join(' '));
    expect(conferencia.secoesPresentes, contains(secaoMemoria));
    expect(conferencia.contagens[secaoMemoria], 2);
    expect(resumoDoBackup(conferencia), contains('2 memórias'));
    expect(nomesDasSecoes[secaoMemoria], 'memória viva');
  });

  test('backup antigo sem memória continua válido e restaura o que tem', () {
    final conferencia = conferirCargaBackup(cargaDeExemplo());

    expect(conferencia.ok, isTrue, reason: conferencia.problemas.join(' '));
    expect(conferencia.secoesPresentes, isNot(contains(secaoMemoria)));
    expect(conferencia.contagens[secaoMemoria], 0);
    expect(conferencia.secoesPresentes, isNot(contains(secaoDocumentos)));
    expect(conferencia.contagens[secaoDocumentos], 0);
  });

  test('documentos locais entram como seção própria e aparecem no resumo', () {
    final secoes = secoesDeExemplo()
      ..[secaoDocumentos] = <Object?>[
        <String, Object?>{
          'id': 'd1',
          'nome': 'contrato.pdf',
          'formato': 'pdf',
          'trechos': <Object?>[
            <String, Object?>{
              'numero': 1,
              'rotulo': 'p. 1',
              'texto': 'Prazo: 10 dias.',
            },
          ],
        },
        <String, Object?>{
          'id': 'd2',
          'nome': 'gastos.csv',
          'formato': 'csv',
          'trechos': <Object?>[
            <String, Object?>{
              'numero': 1,
              'rotulo': 'linhas 1–3',
              'texto': 'Item;Valor\nCafé;10',
            },
          ],
        },
      ];
    final conferencia = conferirCargaBackup(montarCargaBackup(
      gerado: DateTime.utc(2026, 12, 3, 9, 0),
      versaoApp: '3.1.0',
      versionCode: 301000,
      secoes: secoes,
    ));

    expect(conferencia.ok, isTrue, reason: conferencia.problemas.join(' '));
    expect(conferencia.secoesPresentes, contains(secaoDocumentos));
    expect(conferencia.contagens[secaoDocumentos], 2);
    expect(resumoDoBackup(conferencia), contains('2 documentos'));
    expect(nomesDasSecoes[secaoDocumentos], 'documentos locais');
  });

  test('agenda local entra como seção própria e aparece no resumo', () {
    final secoes = secoesDeExemplo()
      ..[secaoAgenda] = <String, Object?>{
        'compromissos': <Object?>[
          <String, Object?>{'id': 'c1', 'titulo': 'Reunião com Maria'},
        ],
        'acoes': <Object?>[
          <String, Object?>{'id': 'r1', 'situacao': 'preparada'},
        ],
      };
    final conferencia = conferirCargaBackup(montarCargaBackup(
      gerado: DateTime.utc(2026, 11, 29, 13, 45),
      versaoApp: '3.1.0',
      versionCode: 301000,
      secoes: secoes,
    ));

    expect(conferencia.ok, isTrue, reason: conferencia.problemas.join(' '));
    expect(conferencia.secoesPresentes, contains(secaoAgenda));
    expect(conferencia.contagens[secaoAgenda], 1);
    expect(resumoDoBackup(conferencia), contains('1 compromisso'));
    expect(nomesDasSecoes[secaoAgenda], 'agenda local');
  });

  test('backup antigo, sem a seção de agenda, continua aceito', () {
    final conferencia = conferirCargaBackup(cargaDeExemplo());

    expect(conferencia.ok, isTrue, reason: conferencia.problemas.join(' '));
    expect(conferencia.secoesPresentes, isNot(contains(secaoAgenda)));
    expect(conferencia.contagens[secaoAgenda], 0);
  });

  test('o digest não depende da ordem em que o mapa foi montado', () {
    final a = <String, Object?>{'b': 1, 'a': <String, Object?>{'y': 2, 'x': 1}};
    final b = <String, Object?>{'a': <String, Object?>{'x': 1, 'y': 2}, 'b': 1};

    expect(jsonCanonico(a), jsonCanonico(b));
    expect(digestSha256(a), digestSha256(b));
    expect(digestSha256(a), hasLength(64));
  });

  test('seção alterada depois do backup reprova a conferência', () {
    final bruto = jsonDecode(cargaDeExemplo()) as Map<String, Object?>;
    final secoes = Map<String, Object?>.from(bruto['secoes'] as Map);
    final pessoas = List<Object?>.from(secoes[secaoPessoas] as List);
    pessoas.add(<String, Object?>{'id': 'p2', 'nome': 'Intruso'});
    secoes[secaoPessoas] = pessoas;
    bruto['secoes'] = secoes;

    final conferencia = conferirCargaBackup(jsonEncode(bruto));

    expect(conferencia.ok, isFalse);
    expect(conferencia.problemas.join(' '),
        contains('foi alterada depois do backup'));
    // A seção adulterada não ganha digest; as outras continuam conferidas.
    expect(conferencia.digests.containsKey(secaoPessoas), isFalse);
    expect(conferencia.digests.containsKey(secaoPreferencias), isTrue);
  });

  test('seção sem conferência é recusada com o nome que a pessoa entende', () {
    final bruto = jsonDecode(cargaDeExemplo()) as Map<String, Object?>;
    final conferencia = Map<String, Object?>.from(
        bruto['conferencia'] as Map<String, Object?>);
    conferencia.remove(secaoCofre);
    bruto['conferencia'] = conferencia;

    final lida = conferirCargaBackup(jsonEncode(bruto));

    expect(lida.ok, isFalse);
    expect(lida.problemas.join(' '), contains('cofre de chaves'));
    expect(lida.problemas.join(' '), contains('sem conferência'));
  });

  test('arquivo que não é backup do JARVIS é recusado com motivo', () {
    expect(conferirCargaBackup('').problemas, contains('O backup está vazio.'));
    expect(conferirCargaBackup('não é json').ok, isFalse);
    expect(conferirCargaBackup('[1,2,3]').ok, isFalse);

    final outro = jsonEncode(<String, Object?>{
      'formato': 'outra-coisa',
      'versao': 1,
      'secoes': <String, Object?>{},
      'conferencia': <String, Object?>{},
    });
    final conferencia = conferirCargaBackup(outro);
    expect(conferencia.ok, isFalse);
    expect(conferencia.problemas.join(' '), contains('não é um backup'));
  });

  test('backup de uma versão mais nova é recusado em vez de lido pela metade',
      () {
    final bruto = jsonDecode(cargaDeExemplo()) as Map<String, Object?>;
    bruto['versao'] = versaoBackup + 1;

    final conferencia = conferirCargaBackup(jsonEncode(bruto));

    expect(conferencia.ok, isFalse);
    expect(conferencia.problemas.join(' '), contains('versão mais nova'));
  });

  test('seção desconhecida não é aplicada e não derruba a leitura', () {
    final bruto = jsonDecode(cargaDeExemplo()) as Map<String, Object?>;
    final secoes = Map<String, Object?>.from(bruto['secoes'] as Map);
    secoes['coisa_nova'] = <String, Object?>{'x': 1};
    bruto['secoes'] = secoes;

    final conferencia = conferirCargaBackup(jsonEncode(bruto));

    expect(conferencia.ok, isTrue, reason: conferencia.problemas.join(' '));
    expect(conferencia.secoes.containsKey('coisa_nova'), isFalse);
  });

  test('o resumo diz data, versão e quantidades', () {
    final resumo = resumoDoBackup(conferirCargaBackup(cargaDeExemplo()));

    expect(resumo, contains('Backup de 29/11/2026'));
    expect(resumo, contains('app 2.1.0'));
    expect(resumo, contains('2 preferências'));
    expect(resumo, contains('1 ficha de pessoa'));
    expect(resumo, contains('1 tarefa'));
    expect(resumo, contains('1 rotina'));
    expect(resumo, contains('1 chave no cofre'));
    expect(resumo, isNot(contains('0 ')));
  });

  test('backup vazio fala "nenhum item" em vez de lista vazia', () {
    final conferencia = conferirCargaBackup(montarCargaBackup(
      gerado: DateTime.utc(2026, 4, 1),
      versaoApp: '2.1.0',
      versionCode: 210000,
      secoes: const <String, Object?>{},
    ));

    expect(conferencia.ok, isFalse); // nenhuma seção conhecida é defeito
    expect(resumoDoBackup(conferencia), contains('nenhum item'));
  });

  test('as preferências do backup são só as declaradas', () {
    for (final dentro in <String>[
      'jarvis.hotword.ativos',
      'jarvis.hotword.linhas',
      'jarvis.zero_key.ativa',
      'jarvis.acessibilidade.ativa',
      'jarvis.modelo.groq',
      'jarvis.voz_externa.id',
      'jarvis.consentimento.visao',
      'jarvis.humor.nivel',
    ]) {
      expect(ehPreferenciaDeBackup(dentro), isTrue, reason: dentro);
    }
    for (final fora in <String>[
      'jarvis.conversa.historico',
      'jarvis.memoria.v1',
      'jarvis.bloqueio.config',
      'jarvis.tarefas.v1',
      'outra.coisa',
    ]) {
      expect(ehPreferenciaDeBackup(fora), isFalse, reason: fora);
    }
  });

  test('data ilegível não derruba o resumo', () {
    expect(dataLegivel(''), 'data desconhecida');
    expect(dataLegivel('nada'), 'nada');
    expect(dataLegivel('2026-11-29T13:45:00.000Z'), contains('29/11/2026'));
  });
}
