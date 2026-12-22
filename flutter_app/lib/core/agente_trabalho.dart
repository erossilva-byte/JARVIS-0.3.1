/// Agente de trabalho — interpreta pedidos, analisa tarefas e notificações.
///
/// Este arquivo não depende de Flutter, Android nem rede. Ele decide o que o
/// pedido quer dizer, qual tarefa é mais urgente e quais notificações merecem
/// atenção. A execução (gravar, abrir o e-mail, chamar o provedor de IA) fica
/// no serviço, e nada aqui afirma que uma ação externa aconteceu.
library;

import 'aparelho.dart';
import 'pesquisa_web.dart';
import 'tarefas.dart';
import 'texto_ptbr.dart';

/// O que um pedido de trabalho pede ao agente.
enum TipoPedidoTrabalho {
  criarTarefa,
  resumirImportantes,
  prepararEmail,
  pesquisarWeb,
  executarTrabalho,
}

/// Pedido interpretado, com os campos que faltam quando o texto está incompleto.
class PedidoDeTrabalho {
  const PedidoDeTrabalho({
    required this.tipo,
    required this.textoOriginal,
    this.titulo = '',
    this.notas = '',
    this.prazo,
    this.prioridade = PrioridadeTarefa.normal,
    this.destinatario = '',
    this.assunto = '',
    this.corpo = '',
    this.faltando = const [],
  });

  final TipoPedidoTrabalho tipo;
  final String textoOriginal;
  final String titulo;
  final String notas;
  final DateTime? prazo;
  final PrioridadeTarefa prioridade;
  final String destinatario;
  final String assunto;
  final String corpo;
  final List<String> faltando;

  bool get completo => faltando.isEmpty;
}

final _email = RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}');

String _semAcento(String texto) => semAcentoTexto(texto).toLowerCase();

String _limparEspacos(String texto) =>
    texto.replaceAll(RegExp(r'\s+'), ' ').trim();

String _limparTituloTarefa(String bruto) {
  var titulo = _limparEspacos(bruto);
  titulo = titulo
      .replaceAll(
          RegExp(r'(^|\s)(?:para\s+)?(?:hoje|amanh[aã])(?=\s|,|$)',
              caseSensitive: false),
          ' ')
      .replaceAll(
          RegExp(r'(^|\s)(?:[àa]s|as)\s*\d{1,2}(?::|h)\d{0,2}(?=\s|,|$)',
              caseSensitive: false),
          ' ')
      .replaceAll(
          RegExp(r'(^|\s)(?:prioridade\s+)?(?:alta|urgente|baixa|normal)(?=\s|,|$)',
              caseSensitive: false),
          ' ');
  titulo = _limparEspacos(titulo);
  titulo = titulo.replaceAll(RegExp(r'[\s,;:\-]+$'), '').trim();
  return titulo;
}

DateTime? _prazoDoTexto(String normalizado, DateTime agora) {
  int? hora;
  final achadoHora =
      RegExp(r'\b(?:[àa]s|as)\s*(\d{1,2})(?::|h)(\d{0,2})\b').firstMatch(normalizado);
  if (achadoHora != null) {
    final h = int.tryParse(achadoHora.group(1)!) ?? 9;
    final m = int.tryParse(achadoHora.group(2)!.isEmpty ? '0' : achadoHora.group(2)!) ?? 0;
    if (h >= 0 && h <= 23 && m >= 0 && m <= 59) hora = h * 60 + m;
  }
  DateTime comHora(DateTime dia, int padraoMinutos) {
    final minutos = hora ?? padraoMinutos;
    return DateTime(dia.year, dia.month, dia.day, minutos ~/ 60, minutos % 60);
  }

  if (RegExp(r'\bhoje\b').hasMatch(normalizado)) {
    return comHora(agora, 18 * 60);
  }
  if (RegExp(r'\bamanha\b').hasMatch(normalizado)) {
    final amanha = agora.add(const Duration(days: 1));
    return comHora(amanha, 9 * 60);
  }
  const dias = <String, int>{
    'segunda': DateTime.monday,
    'terca': DateTime.tuesday,
    'quarta': DateTime.wednesday,
    'quinta': DateTime.thursday,
    'sexta': DateTime.friday,
    'sabado': DateTime.saturday,
    'domingo': DateTime.sunday,
  };
  for (final entrada in dias.entries) {
    if (RegExp('\\b${entrada.key}\\b').hasMatch(normalizado)) {
      var diferenca = (entrada.value - agora.weekday + 7) % 7;
      if (diferenca == 0) diferenca = 7;
      final dia = agora.add(Duration(days: diferenca));
      return comHora(dia, 9 * 60);
    }
  }
  if (RegExp(r'\bdaqui a (\d{1,2}) dias?\b').hasMatch(normalizado)) {
    final n = int.parse(
        RegExp(r'\bdaqui a (\d{1,2}) dias?\b').firstMatch(normalizado)!.group(1)!);
    return comHora(agora.add(Duration(days: n)), 9 * 60);
  }
  return null;
}

/// Interpreta um pedido em português do Brasil.
///
/// A ordem importa: e-mail antes de tarefa para “marcar tarefa de enviar
/// e-mail” continuar sendo tarefa, e resumo antes de e-mail para “verificar
/// e-mails importantes” não virar um envio.
PedidoDeTrabalho interpretarPedidoDeTrabalho(String texto, {DateTime? agora}) {
  final original = texto.trim();
  final base = _semAcento(original);
  final quando = agora ?? DateTime.now();

  final comandaTarefa = RegExp(
          r'\b(?:marcar|marca|criar|crie|adicionar|adiciona|anotar|anota|lembrar)\s+(?:uma\s+)?(?:tarefa|lembrete)\b')
      .hasMatch(base);

  // 1. Verificar notificações, e-mails importantes ou a agenda de hoje.
  final pedeResumo = RegExp(
          r'\b(verificar|verifica|veja|ver|resumir|resume|resumo|quais|mostrar|mostra)\b')
      .hasMatch(base) &&
      RegExp(r'\b(notificac|notificacoes|email|e-mails|importante|importantes|tarefas|agenda|hoje)\b')
          .hasMatch(base) &&
      !RegExp(r'\b(enviar|envie|manda|mande|preparar|prepare|escrever|escreve)\b')
          .hasMatch(base) &&
      !comandaTarefa;
  if (pedeResumo) {
    return PedidoDeTrabalho(
      tipo: TipoPedidoTrabalho.resumirImportantes,
      textoOriginal: original,
    );
  }

  // 2. Preparar e-mail (com destinatário, assunto e corpo).
  final pedeEmail = !comandaTarefa &&
      RegExp(r'\b(enviar|envie|manda|mande|preparar|prepare|escrever|escreve|compor)\b')
          .hasMatch(base) &&
      RegExp(r'\b(e-?mail|email|correio)\b').hasMatch(base);
  if (pedeEmail) {
    final faltando = <String>[];
    final achado = _email.firstMatch(original);
    final destinatario = achado?.group(0) ?? '';
    if (destinatario.isEmpty) faltando.add('destinatário');
    var resto = original;
    if (achado != null) {
      resto = original.replaceRange(achado.start, achado.end, ' ').trim();
    }
    var assunto = '';
    var corpo = '';
    final assuntoMatch = RegExp(
            r'\bassunto\s*[:\-]?\s*(.+?)(?=\s+(?:texto|corpo|mensagem|conte[uú]do|dizendo|falando)\b|$)',
            caseSensitive: false)
        .firstMatch(resto);
    if (assuntoMatch != null) {
      assunto = _limparEspacos(assuntoMatch.group(1)!);
      resto = resto.replaceRange(assuntoMatch.start, assuntoMatch.end, ' ').trim();
    }
    final corpoMatch = RegExp(
            r'\b(?:texto|corpo|mensagem|conte[uú]do|dizendo|falando)\s*[:\-]?\s*(.+)$',
            caseSensitive: false, dotAll: true)
        .firstMatch(resto);
    if (corpoMatch != null) {
      corpo = corpoMatch.group(1)!.trim();
    } else {
      // “envie um e-mail para x@y dizendo bom dia” sem a palavra “texto”.
      final semComando = resto
          .replaceAll(
              RegExp(
                  r'^\s*(?:por favor\s+)?(?:enviar|envie|manda|mande|preparar|prepare|escrever|escreve|compor)\s+(?:um\s+)?(?:e-?mail|email|correio)\s*(?:para|pra|pro|ao|a)?\s*',
                  caseSensitive: false),
              '')
          .trim();
      if (semComando.isNotEmpty) corpo = semComando;
    }
    assunto = assunto.replaceAll(RegExp(r'^[\s,;:\-]+'), '').trim();
    corpo = corpo.replaceAll(RegExp(r'^[\s,;:\-]+'), '').trim();
    if (assunto.isEmpty) faltando.add('assunto');
    if (corpo.isEmpty) faltando.add('corpo');
    return PedidoDeTrabalho(
      tipo: TipoPedidoTrabalho.prepararEmail,
      textoOriginal: original,
      destinatario: destinatario,
      assunto: assunto,
      corpo: corpo,
      titulo: assunto,
      faltando: faltando,
    );
  }

  // 3. Marcar/criar tarefa.
  final tarefaMatch = RegExp(
          r'\b(?:marcar|marca|criar|crie|adicionar|adiciona|anotar|anota|lembrar)\s+(?:uma\s+)?(?:tarefa|lembrete)\b\s*[:\-]?\s*(.*)$',
          caseSensitive: false, dotAll: true)
      .firstMatch(original);
  if (tarefaMatch != null) {
    final bruto = tarefaMatch.group(1) ?? '';
    final titulo = _limparTituloTarefa(bruto);
    final faltando = <String>[];
    if (titulo.isEmpty) faltando.add('título da tarefa');
    var prioridade = PrioridadeTarefa.normal;
    if (RegExp(r'\b(urgente|prioridade\s+alta|alta|importante)\b').hasMatch(base)) {
      prioridade = PrioridadeTarefa.alta;
    } else if (RegExp(r'\bprioridade\s+baixa\b|\bbaixa\b').hasMatch(base)) {
      prioridade = PrioridadeTarefa.baixa;
    }
    return PedidoDeTrabalho(
      tipo: TipoPedidoTrabalho.criarTarefa,
      textoOriginal: original,
      titulo: titulo,
      notas: original,
      prazo: _prazoDoTexto(base, quando),
      prioridade: prioridade,
      faltando: faltando,
    );
  }

  // 4. Pesquisa na internet: busca, lê as páginas e responde com fontes.
  final pesquisa = pedidoDePesquisa(original);
  if (pesquisa != null) {
    return PedidoDeTrabalho(
      tipo: TipoPedidoTrabalho.pesquisarWeb,
      textoOriginal: original,
      titulo: pesquisa.consulta,
      notas: pesquisa.textoOriginal,
    );
  }

  // 5. Qualquer outro pedido é trabalho para o agente/Hermes.
  return PedidoDeTrabalho(
    tipo: TipoPedidoTrabalho.executarTrabalho,
    textoOriginal: original,
    titulo: original,
    faltando: original.isEmpty ? const ['pedido'] : const [],
  );
}

/// Pedido explícito que a voz pode mandar para o agente de trabalho.
bool ehPedidoDeAgenteDeTrabalho(String texto) {
  final base = _semAcento(texto);
  if (RegExp(r'\b(marcar|marca|criar|crie|adicionar|adiciona|anotar|anota)\s+(uma\s+)?(tarefa|lembrete)\b')
      .hasMatch(base)) {
    return true;
  }
  if (RegExp(r'\b(verificar|verifica|resumir|resume|quais)\b')
          .hasMatch(base) &&
      RegExp(r'\b(notificac|notificacoes|email|e-mails|importantes|tarefas importantes)\b')
          .hasMatch(base)) {
    return true;
  }
  if (RegExp(r'\b(enviar|envie|manda|mande|preparar|prepare|escrever|escreve)\b')
          .hasMatch(base) &&
      RegExp(r'\b(e-?mail|email|correio)\b').hasMatch(base)) {
    return true;
  }
  if (pedidoDePesquisa(texto) != null) return true;
  return false;
}

/// Análise local de uma tarefa: urgência, motivos e próximo passo.
class AnaliseTarefa {
  const AnaliseTarefa({
    required this.nivel,
    required this.motivos,
    required this.proximoPasso,
  });

  final PrioridadeTarefa nivel;
  final List<String> motivos;
  final String proximoPasso;

  String get resumo => '${nivel.rotulo}: ${motivos.join('; ')}. $proximoPasso';
}

AnaliseTarefa analisarContextoTarefa(Tarefa tarefa, {DateTime? agora}) {
  final quando = agora ?? DateTime.now();
  if (tarefa.feita) {
    return const AnaliseTarefa(
      nivel: PrioridadeTarefa.baixa,
      motivos: ['Tarefa concluída'],
      proximoPasso: 'Nada a fazer.',
    );
  }
  final motivos = <String>[];
  var nivel = tarefa.prioridade;
  final prazo = tarefa.prazo;
  if (prazo != null) {
    final diferenca = prazo.difference(quando);
    if (diferenca.isNegative) {
      nivel = PrioridadeTarefa.alta;
      final horas = -diferenca.inHours;
      motivos.add(horas >= 24
          ? 'Atrasada há ${horas ~/ 24} dia(s)'
          : 'Atrasada há ${horas < 1 ? 'menos de 1 hora' : '$horas hora(s)'}');
    } else if (diferenca.inHours <= 24) {
      nivel = PrioridadeTarefa.alta;
      final horas = diferenca.inHours;
      motivos.add(horas < 1
          ? 'Vence em menos de 1 hora'
          : 'Vence em $horas hora(s)');
    } else if (diferenca.inDays <= 7) {
      if (nivel != PrioridadeTarefa.alta) nivel = PrioridadeTarefa.normal;
      motivos.add('Vence em ${diferenca.inDays} dia(s)');
    } else {
      motivos.add('Prazo em ${prazo.day.toString().padLeft(2, '0')}/'
          '${prazo.month.toString().padLeft(2, '0')}');
    }
  } else {
    motivos.add('Sem prazo definido');
  }
  if (tarefa.prioridade == PrioridadeTarefa.alta) {
    motivos.add('Prioridade alta marcada');
  }
  String passo;
  if (prazo != null && prazo.isBefore(quando)) {
    passo = 'Conclua agora ou mude o prazo para não perder de vista.';
  } else if (prazo == null) {
    passo = 'Defina um prazo e comece pela primeira ação concreta.';
  } else if (nivel == PrioridadeTarefa.alta) {
    passo = 'Faça esta tarefa antes das outras com prazo.';
  } else if (nivel == PrioridadeTarefa.baixa) {
    passo = 'Deixe para depois das tarefas de alta prioridade.';
  } else {
    passo = 'Avance um passo hoje ou reagende se algo mudou.';
  }
  return AnaliseTarefa(nivel: nivel, motivos: motivos, proximoPasso: passo);
}

/// Notificação que merece atenção, com o motivo da escolha.
class NotificacaoImportante {
  const NotificacaoImportante({
    required this.original,
    required this.motivo,
    required this.prioridade,
  });

  final NotificacaoAparelho original;
  final String motivo;
  final PrioridadeTarefa prioridade;

  String get resumo {
    final titulo = original.titulo.trim();
    final texto = original.texto.trim();
    final corpo = titulo.isEmpty ? texto : (texto.isEmpty ? titulo : '$titulo — $texto');
    return '${original.app}: $corpo';
  }
}

const _termosImportantes = <String, int>{
  'urgente': 3,
  'urgencia': 3,
  'prazo': 2,
  'atrasad': 3,
  'vence': 2,
  'vencimento': 2,
  'hoje': 2,
  'amanha': 1,
  'pagamento': 2,
  'fatura': 2,
  'boleto': 2,
  'contrato': 2,
  'cliente': 2,
  'reuniao': 2,
  'aprovad': 2,
  'assinatura': 2,
  'entrevista': 2,
  'prova': 2,
  'falha': 2,
  'erro': 1,
  'seguranca': 2,
  'senha': 2,
  'cancelad': 2,
  'importante': 2,
};

const _termosRuido = <String>[
  'promocao',
  'promoção',
  'cupom',
  'desconto',
  'oferta',
  'frete gratis',
  'frete grátis',
  'curtida',
  'curtiu',
  'seguiu voce',
  'seguiu você',
  'novo seguidor',
];

/// Separa o que importa do ruído, sem IA e sem rede.
List<NotificacaoImportante> notificacoesImportantes(
  List<NotificacaoAparelho> lista, {
  int limite = 6,
}) {
  final achadas = <({int pontos, DateTime hora, NotificacaoImportante item})>[];
  for (final n in lista) {
    final titulo = n.titulo.toLowerCase();
    final texto = n.texto.toLowerCase();
    final bruto = '$titulo $texto';
    final normalizado = _semAcento(bruto);
    if (_termosRuido.any((r) => bruto.contains(r) || normalizado.contains(_semAcento(r)))) {
      continue;
    }
    var pontos = 0;
    final motivos = <String>[];
    for (final entrada in _termosImportantes.entries) {
      if (normalizado.contains(entrada.key) || bruto.contains(entrada.key)) {
        pontos += entrada.value;
        if (!motivos.contains(entrada.key)) motivos.add(entrada.key);
      }
    }
    final app = n.app.toLowerCase();
    final pacote = n.pacote.toLowerCase();
    final ehEmail = app.contains('gmail') ||
        app.contains('email') ||
        app.contains('e-mail') ||
        app.contains('outlook') ||
        pacote.contains('google.android.gm') ||
        pacote.contains('email');
    if (ehEmail && pontos > 0) {
      pontos += 1;
      motivos.insert(0, 'e-mail');
    } else if (!ehEmail && pontos < 2) {
      continue;
    }
    if (pontos == 0) continue;
    final prioridade = pontos >= 4
        ? PrioridadeTarefa.alta
        : (pontos >= 2 ? PrioridadeTarefa.normal : PrioridadeTarefa.baixa);
    final motivo = motivos.isEmpty ? 'assunto importante' : motivos.take(3).join(', ');
    achadas.add((
      pontos: pontos,
      hora: n.hora,
      item: NotificacaoImportante(
          original: n, motivo: motivo, prioridade: prioridade),
    ));
  }
  achadas.sort((a, b) {
    final porPontos = b.pontos.compareTo(a.pontos);
    return porPontos != 0 ? porPontos : b.hora.compareTo(a.hora);
  });
  final quantos = limite < 1 ? 1 : limite;
  return achadas.take(quantos).map((e) => e.item).toList();
}

class TarefaComAnalise {
  const TarefaComAnalise(this.tarefa, this.analise);
  final Tarefa tarefa;
  final AnaliseTarefa analise;
}

/// Retrato do trabalho pendente: tarefas priorizadas e notificações importantes.
class ResumoDeTrabalho {
  const ResumoDeTrabalho({
    required this.tarefas,
    required this.notificacoes,
    required this.totalPendentes,
    required this.atrasadas,
    required this.agora,
  });

  final List<TarefaComAnalise> tarefas;
  final List<NotificacaoImportante> notificacoes;
  final int totalPendentes;
  final int atrasadas;
  final DateTime agora;

  bool get vazio => tarefas.isEmpty && notificacoes.isEmpty;
}

int _peso(PrioridadeTarefa p) => switch (p) {
      PrioridadeTarefa.alta => 0,
      PrioridadeTarefa.normal => 1,
      PrioridadeTarefa.baixa => 2,
    };

ResumoDeTrabalho resumoDeTrabalho(
  List<Tarefa> tarefas,
  List<NotificacaoAparelho> notificacoes, {
  DateTime? agora,
  int limiteTarefas = 5,
  int limiteNotificacoes = 5,
}) {
  final quando = agora ?? DateTime.now();
  final pendentes = tarefas.where((t) => !t.feita).toList();
  final analisadas = [
    for (final t in pendentes) TarefaComAnalise(t, analisarContextoTarefa(t, agora: quando))
  ];
  analisadas.sort((a, b) {
    final porNivel = _peso(a.analise.nivel).compareTo(_peso(b.analise.nivel));
    if (porNivel != 0) return porNivel;
    final pa = a.tarefa.prazo;
    final pb = b.tarefa.prazo;
    if (pa != null && pb != null) return pa.compareTo(pb);
    if (pa != null) return -1;
    if (pb != null) return 1;
    return b.tarefa.criadaEm.compareTo(a.tarefa.criadaEm);
  });
  final limite = limiteTarefas < 1 ? 1 : limiteTarefas;
  return ResumoDeTrabalho(
    tarefas: analisadas.take(limite).toList(),
    notificacoes:
        notificacoesImportantes(notificacoes, limite: limiteNotificacoes),
    totalPendentes: pendentes.length,
    atrasadas: pendentes.where((t) => t.atrasada(quando)).length,
    agora: quando,
  );
}

/// Texto curto do resumo, para a conversa, a voz e a tela.
String textoResumoDeTrabalho(ResumoDeTrabalho resumo) {
  final partes = <String>[];
  if (resumo.totalPendentes == 0) {
    partes.add('Nenhuma tarefa pendente.');
  } else {
    final atraso = resumo.atrasadas > 0
        ? ' ${resumo.atrasadas} atrasada(s).'
        : '';
    partes.add('${resumo.totalPendentes} tarefa(s) pendente(s).$atraso');
    for (final item in resumo.tarefas.take(3)) {
      partes.add('• ${item.tarefa.titulo}: ${item.analise.motivos.first}. '
          '${item.analise.proximoPasso}');
    }
  }
  if (resumo.notificacoes.isEmpty) {
    partes.add('Nenhuma notificação importante entre as lidas.');
  } else {
    partes.add('${resumo.notificacoes.length} notificação(ões) importante(s):');
    for (final n in resumo.notificacoes.take(3)) {
      partes.add('• ${n.resumo} (${n.motivo})');
    }
  }
  return partes.join('\n');
}
