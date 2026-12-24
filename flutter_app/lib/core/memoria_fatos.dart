/// Fatos automáticos da memória local e resolução de conflito (bloco 7F da
/// Fase 7).
///
/// “Meu nome é Ana”, “moro em São Paulo”, “prefiro café sem açúcar” viram
/// notas próprias, marcadas com `origem: fato-automatico` e a chave do fato.
/// Regras que não se afrouxam:
///
/// - **só o que a pessoa disse**: a extração lê a mensagem da pessoa, nunca a
///   resposta da IA — o assistente não cria fato sobre ninguém;
/// - **pergunta não vira fato**: frase com “?” é ignorada;
/// - **nada é descartado em conflito**: quando o mesmo fato muda de valor
///   (“moro em São Paulo” → “moro em Curitiba”), o valor novo vira o oficial e
///   o anterior é guardado como nota de backup, com as duas versões no aviso;
/// - **valor igual não duplica**: repetir o mesmo fato não gera nota nova.
///
/// Dart puro: sem Flutter, sem rede, sem banco.
library;

import 'memoria.dart';

/// Origem gravada nas notas criadas pela extração automática.
const origemFatoAutomatico = 'fato-automatico';

/// Origem gravada nas notas que guardam a versão anterior de um fato.
const origemBackupDeFato = 'fato-backup';

class _RegraDeFato {
  const _RegraDeFato(this.chave, this.rotulo, this.tema, this.padrao,
      {this.importancia = 2});
  final String chave;
  final String rotulo;
  final String tema;
  final RegExp padrao;
  final int importancia;
}

final _regrasDeFato = <_RegraDeFato>[
  _RegraDeFato(
    'nome',
    'Nome',
    'pessoas',
    RegExp(
        r'\b(?:meu nome (?:e|é)|me chamo|pode me chamar de|meu nome:)\s+([^.,;!?\n]{2,60})',
        caseSensitive: false),
  ),
  _RegraDeFato(
    'cidade',
    'Cidade',
    'pessoas',
    RegExp(
        r'\b(?:eu\s+)?(?:moro|resido)\s+(?:em|no|na)\s+([^.,;!?\n]{2,60})',
        caseSensitive: false),
  ),
  _RegraDeFato(
    'aniversario',
    'Aniversário',
    'pessoas',
    RegExp(
        r'\b(?:meu|minha)\s+anivers[aá]rio\s+(?:e|é|fica)\s+(?:em\s+|no\s+dia\s+)?([^.,;!?\n]{2,60})',
        caseSensitive: false),
  ),
  _RegraDeFato(
    'profissao',
    'Profissão',
    'pessoas',
    RegExp(
        r'\b(?:eu\s+)?(?:trabalho\s+(?:como|de)|minha profissa?o (?:e|é))\s+([^.,;!?\n]{2,60})',
        caseSensitive: false),
  ),
  _RegraDeFato(
    'preferencia',
    'Preferência',
    'preferencias',
    RegExp(
        r'\b(?:(?:eu\s+)?prefiro|(?:minha|meu)\s+preferid[ao]\s+(?:e|é))\s+([^.,;!?\n]{2,80})',
        caseSensitive: false),
  ),
  _RegraDeFato(
    'lembrete',
    'Lembrete',
    'aprendizados',
    RegExp(
        r'\b(?:lembra|lembre|lembrar)\s+que\s+([^.!?\n]{3,120})',
        caseSensitive: false),
    importancia: 1,
  ),
];

/// Um fato curto extraído da fala da pessoa.
class FatoExtraido {
  const FatoExtraido({
    required this.chave,
    required this.rotulo,
    required this.valor,
    required this.tema,
    this.importancia = 2,
  });

  /// Chave estável do fato (`nome`, `cidade`, `lembrete-<hash>`…).
  final String chave;
  final String rotulo;
  final String valor;
  final String tema;
  final int importancia;
}

String _limparValor(String bruto) {
  var valor = bruto.trim();
  valor = valor.replaceAll(RegExp(r'[\s,.;:!?]+$'), '');
  valor = valor.replaceAll(RegExp(r'^(?:eu\s+|de\s+|que\s+)', caseSensitive: false), '');
  return valor.trim();
}

/// Extrai fatos da mensagem da pessoa. Só o que está escrito; nada inventado.
List<FatoExtraido> extrairFatosDaMensagem(String texto) {
  final limpo = texto.trim();
  if (limpo.length < 4 || limpo.contains('?')) return const [];
  final achados = <FatoExtraido>[];
  final chaves = <String>{};
  for (final regra in _regrasDeFato) {
    final achado = regra.padrao.firstMatch(limpo);
    if (achado == null) continue;
    final valor = _limparValor(achado.group(1) ?? '');
    if (valor.length < 2 || valor.length > 120) continue;
    var chave = regra.chave;
    if (chave == 'lembrete') {
      chave = 'lembrete-${hashConteudo(valor.toLowerCase())}';
    }
    // A chave mais específica fica; repetida na mesma frase não duplica.
    if (!chaves.add(chave)) continue;
    achados.add(FatoExtraido(
      chave: chave,
      rotulo: regra.rotulo,
      valor: valor,
      tema: regra.tema,
      importancia: regra.importancia,
    ));
  }
  return achados;
}

/// Título da nota oficial do fato: `Fato · Nome`.
String tituloDoFato(FatoExtraido fato) => 'Fato · ${fato.rotulo}';

/// Nota oficial de um fato, com extras que identificam a origem e a chave.
NotaMemoria notaDeFato(
  FatoExtraido fato,
  DateTime agora, {
  DateTime? criadaEm,
}) =>
    NotaMemoria(
      id: 'fato-${fato.chave}',
      titulo: tituloDoFato(fato),
      texto: fato.valor,
      tema: fato.tema,
      tags: ['fato', fato.chave],
      importancia: fato.importancia,
      criadaEm: criadaEm ?? agora,
      atualizadaEm: agora,
      extras: {
        'origem': origemFatoAutomatico,
        'chave': fato.chave,
        'valor': fato.valor,
      },
    );

/// O mesmo fato mudou de valor: as duas versões estão preservadas.
class ConflitoDeFato {
  const ConflitoDeFato({
    required this.chave,
    required this.anterior,
    required this.novo,
  });

  final String chave;
  final String anterior;
  final String novo;

  String get descricao => '${chave.replaceFirst('lembrete-', 'lembrete ')}: '
      '“$anterior” → “$novo”';
}

/// O que salvar depois de aplicar os fatos.
class ResultadoDosFatos {
  const ResultadoDosFatos({
    this.salvas = const [],
    this.conflitos = const [],
    this.ignorados = const [],
  });

  final List<NotaMemoria> salvas;
  final List<ConflitoDeFato> conflitos;

  /// Fatos que já estavam guardados com o mesmo valor.
  final List<FatoExtraido> ignorados;

  bool get vazio => salvas.isEmpty;
}

/// Aplica [fatos] às notas existentes.
///
/// - fato novo → cria a nota oficial;
/// - fato igual ao oficial → ignora (não duplica);
/// - fato diferente → nova oficial (mantém `criadaEm`, atualiza o resto) e o
///   valor antigo vira backup `Fato · X (versão anterior)`, sem apagar nada.
ResultadoDosFatos aplicarFatosExtraidos(
  List<NotaMemoria> notas,
  List<FatoExtraido> fatos, {
  DateTime? agora,
}) {
  final quando = agora ?? DateTime.now();
  final porId = {for (final nota in notas) nota.id: nota};
  final salvas = <NotaMemoria>[];
  final conflitos = <ConflitoDeFato>[];
  final ignorados = <FatoExtraido>[];

  for (final fato in fatos) {
    final idOficial = 'fato-${fato.chave}';
    final existente = porId[idOficial];
    if (existente == null) {
      final nova = notaDeFato(fato, quando);
      porId[nova.id] = nova;
      salvas.add(nova);
      continue;
    }
    final anterior =
        (existente.extras['valor'] ?? existente.texto).trim();
    if (anterior.toLowerCase() == fato.valor.trim().toLowerCase()) {
      ignorados.add(fato);
      continue;
    }
    conflitos.add(ConflitoDeFato(
      chave: fato.chave,
      anterior: anterior,
      novo: fato.valor,
    ));
    final backup = NotaMemoria(
      id: 'fato-backup-${fato.chave}-${hashConteudo('$anterior|${existente.id}')}',
      titulo: '${existente.titulo} (versão anterior)',
      texto: anterior,
      tema: existente.tema,
      tags: existente.tags,
      importancia: existente.importancia,
      criadaEm: existente.criadaEm,
      atualizadaEm: quando,
      extras: {
        'origem': origemBackupDeFato,
        'chave': fato.chave,
        'valor': anterior,
      },
    );
    final oficial = notaDeFato(fato, quando, criadaEm: existente.criadaEm);
    porId[backup.id] = backup;
    porId[oficial.id] = oficial;
    salvas.add(backup);
    salvas.add(oficial);
  }

  return ResultadoDosFatos(
    salvas: List.unmodifiable(salvas),
    conflitos: List.unmodifiable(conflitos),
    ignorados: List.unmodifiable(ignorados),
  );
}

/// Frase curta de aviso quando um fato mudou de valor (vazia sem conflito).
String avisoDeConflitoDeFatos(List<ConflitoDeFato> conflitos) {
  if (conflitos.isEmpty) return '';
  return 'Atualizei ${conflitos.length} '
      '${conflitos.length == 1 ? 'fato' : 'fatos'} e guardei a versão anterior. '
      '${conflitos.map((c) => c.descricao).join('; ')}.';
}
