// Teste puro do briefing da Fase 5: configuração, estado do dia, classificação
// de e-mail importante, resumo extrativo, montagem, fala curta e cache.
// Rodar: dart --enable-asserts tool/briefing_test.dart
import 'dart:convert';

import '../lib/core/agenda_google.dart';
import '../lib/core/briefing.dart';
import '../lib/core/clima.dart';
import '../lib/core/gmail.dart';
import '../lib/core/noticias_manchetes.dart';

void main() {
  var erros = 0;
  void check(bool cond, String msg) {
    if (!cond) {
      erros++;
      print('FALHA: $msg');
    }
  }

  // --- Configuração: padrão e JSON --------------------------------------
  const padrao = BriefingConfig();
  check(padrao.avisarAoAbrir, 'aviso ao abrir ligado por padrão');
  check(padrao.emails && padrao.agenda && padrao.tarefas, 'três seções de conta');
  check(padrao.noticias && padrao.clima, 'notícias e clima ligados');
  check(padrao.hora == 7 && padrao.minuto == 0, 'hora padrão 07:00');
  check(padrao.horarioAviso == '07:00', 'horário formatado');
  check(padrao.secoesAtivas.length == 5, 'cinco seções ativas');
  check(!padrao.silenciadoEm(DateTime(2026, 12, 24, 8)), 'sem silêncio por padrão');

  final outra = BriefingConfig.deJson(jsonEncode({
    'avisarAoAbrir': false,
    'emails': false,
    'noticias': false,
    'hora': 9,
    'minuto': 30,
    'vips': ['chefe@empresa.com', '  ', 'mãe'],
    'palavrasChave': ['contrato', 'boleto'],
    'silenciadoAteMs': 1000,
  }));
  check(!outra.avisarAoAbrir, 'JSON desliga aviso');
  check(!outra.emails && !outra.noticias, 'JSON desliga seções pedidas');
  check(outra.hora == 9 && outra.minuto == 30, 'JSON guarda horário');
  check(outra.vips.length == 2 && outra.vips[0] == 'chefe@empresa.com',
      'VIPs sem item vazio');
  check(outra.palavrasChave.length == 2, 'palavras-chave lidas');
  check(outra.horarioAviso == '09:30', 'horário do JSON');

  // JSON inválido volta ao padrão sem quebrar.
  final quebrado = BriefingConfig.deJson('{não é json');
  check(quebrado.avisarAoAbrir && quebrado.hora == 7, 'JSON inválido usa padrão');
  final horaRuim = BriefingConfig.deJson({'hora': 99, 'minuto': -1});
  check(horaRuim.hora == 7 && horaRuim.minuto == 0, 'hora fora da faixa usa padrão');

  // --- Exibição: horário, desligado e silêncio ---------------------------
  final antes = DateTime(2026, 12, 24, 6, 59);
  final depois = DateTime(2026, 12, 24, 7, 1);
  check(!padrao.exibivelEm(antes), 'antes das 07:00 não exibe');
  check(padrao.exibivelEm(depois), 'depois das 07:00 exibe');
  check(!padrao.copiarCom(avisarAoAbrir: false).exibivelEm(depois),
      'desligado não exibe');
  check(
      !const BriefingConfig(
              emails: false,
              agenda: false,
              tarefas: false,
              noticias: false,
              clima: false)
          .exibivelEm(depois),
      'sem nenhuma seção ativa não exibe');
  final silenciado = padrao.silenciarHoje(DateTime(2026, 12, 24, 10));
  final fimDoSilencio = DateTime.fromMillisecondsSinceEpoch(
      silenciado.silenciadoAteMs);
  check(fimDoSilencio.day == 25 && fimDoSilencio.hour == 0,
      'silenciar hoje vale até a meia-noite');
  check(!silenciado.exibivelEm(DateTime(2026, 12, 24, 23, 59)),
      'silenciado não exibe hoje');
  check(silenciado.exibivelEm(DateTime(2026, 12, 25, 8)),
      'volta a exibir amanhã');
  check(silenciado.proximaExibicao(DateTime(2026, 12, 24, 10)).day == 25,
      'próxima exibição depois do silêncio');
  check(
      !padrao
          .copiarCom(hora: 8, minuto: 30)
          .exibivelEm(DateTime(2026, 12, 24, 8)),
      'horário personalizado vale');

  // --- Estado do dia: não repetir no mesmo dia ---------------------------
  const estadoVazio = BriefingEstado();
  final dia1 = DateTime(2026, 12, 24, 8);
  final marcado = estadoVazio
      .marcarVistos(['email:1', 'noticia:a'], agora: dia1, ultimoResumoMs: 123);
  check(marcado.jaVisto('email:1', dia1), 'marcou item como visto hoje');
  check(!marcado.jaVisto('email:2', dia1), 'item novo não está visto');
  check(marcado.ultimoResumoMs == 123, 'guarda horário do último resumo');
  final amanha = dia1.add(const Duration(days: 1));
  check(!marcado.jaVisto('email:1', amanha), 'no dia seguinte pode repetir');
  final virouDia = marcado.marcarVistos(['tarefa:x'], agora: amanha);
  check(virouDia.itensVistos.length == 1 && virouDia.dia == '2026-12-25',
      'mudança de dia limpa a lista');
  final deNovo = marcado.marcarVistos(['email:1'], agora: dia1, ultimoResumoMs: 456);
  check(deNovo.itensVistos.length == 2, 'não duplica id');
  check(deNovo.ultimoResumoMs == 456, 'atualiza último resumo');
  final estadoJson = BriefingEstado.deJson(jsonEncode(deNovo.paraJson()));
  check(estadoJson.itensVistos.length == 2 && estadoJson.dia == '2026-12-24',
      'estado sobrevive ao JSON');

  // --- Classificação de e-mail importante --------------------------------
  const normal = MensagemGmail(
      id: 'n1', de: 'loja@promo.com', assunto: 'Oferta da semana', resumo: 'só hoje');
  check(!emailImportante(normal), 'promoção comum não é importante');
  const importante = MensagemGmail(
      id: 'i1', de: 'a@b.com', assunto: 'Nota', importante: true);
  check(emailImportante(importante), 'IMPORTANT conta');
  const estrela = MensagemGmail(
      id: 'e1', de: 'a@b.com', assunto: 'Nota', estrela: true);
  check(emailImportante(estrela), 'estrela conta');
  check(
      emailImportante(normal, vips: const ['chefe@empresa.com'])
          ? false
          : emailImportante(
              const MensagemGmail(
                  id: 'v1', de: 'Chefe <chefe@empresa.com>', assunto: 'Oi'),
              vips: const ['chefe@empresa.com']),
      'VIP no remetente conta');
  check(
      emailImportante(
          const MensagemGmail(
              id: 'p1', de: 'x@y.com', assunto: 'Contrato novo assinado'),
          palavrasChave: const ['contrato']),
      'palavra-chave no assunto conta');
  check(
      emailImportante(
          const MensagemGmail(
              id: 'p2', de: 'x@y.com', assunto: 'Oi', resumo: 'segue o boleto'),
          palavrasChave: const ['BOLETO']),
      'palavra-chave no resumo ignora caixa');
  check(
      !emailImportante(
          const MensagemGmail(id: 'p3', de: 'x@y.com', assunto: 'Oi'),
          palavrasChave: const ['boleto']),
      'sem correspondência não é importante');

  // --- Resumo extrativo local --------------------------------------------
  check(resumoExtrativo('<b>Olá</b>  mundo &nbsp; novo') == 'Olá mundo novo',
      'limpa HTML e espaços');
  final longo = resumoExtrativo('um texto bem comprido para o cartão', limite: 12);
  check(longo == 'um texto…', 'corta resumo em palavra inteira');
  check(resumoExtrativo('curto') == 'curto', 'resumo curto fica igual');

  // --- Itens por seção ----------------------------------------------------
  final cfg = const BriefingConfig();
  final emails = itensDeEmails([
    const MensagemGmail(
        id: '1',
        de: 'Ana <ana@empresa.com>',
        assunto: 'Fatura de dezembro',
        resumo: 'Sua fatura fechou em 120 reais.',
        importante: true),
    normal,
  ], cfg);
  check(emails.length == 1 && emails.first.titulo == 'Fatura de dezembro',
      'só o importante vira item');
  check(emails.first.remetente == 'Ana <ana@empresa.com>',
      'guardou remetente para responder');
  check(emails.first.id == 'email:1', 'id estável do e-mail');
  final vips = itensDeEmails([normal], cfg.copiarCom(vips: const ['naoexiste']));
  check(vips.isEmpty, 'VIP inexistente não entra');
  final comVip =
      itensDeEmails([normal], cfg.copiarCom(vips: const ['loja@promo.com']));
  check(comVip.length == 1, 'VIP configurado entra');

  final agora = DateTime(2026, 12, 24, 9);
  int ms(DateTime d) => d.millisecondsSinceEpoch;
  final eventos = itensDeAgenda([
    EventoGoogle(id: 'b', titulo: 'Almoço', inicioMs: ms(DateTime(2026, 12, 25, 12))),
    EventoGoogle(id: 'a', titulo: 'Reunião', inicioMs: ms(DateTime(2026, 12, 24, 14)), local: 'Sala 1'),
    EventoGoogle(id: 'c', titulo: 'Viagem', inicioMs: ms(DateTime(2027, 1, 20, 8))),
  ], cfg, agora);
  check(eventos.length == 2, 'ignora evento fora de 7 dias');
  check(eventos.first.titulo == 'Hoje 14:00 — Reunião', 'ordena e formata hoje');
  check(eventos[1].titulo == 'Amanhã 12:00 — Almoço', 'formata amanhã');
  check(eventos.first.detalhe == 'Sala 1', 'guarda local do evento');

  final tarefas = itensDeTarefas([
    const TarefaGoogle(id: 't1', titulo: 'Pagar conta'),
    const TarefaGoogle(id: 't2', titulo: 'Feito', concluida: true),
    const TarefaGoogle(id: 't3', titulo: 'Ligar para o zelador'),
  ], cfg);
  check(tarefas.length == 2 && tarefas.first.titulo == 'Pagar conta',
      'só tarefas pendentes');
  check(tarefas[1].id == 'tarefa:t3', 'id da tarefa');

  final manchetes = itensDeNoticias([
    const Manchete(
        titulo: 'Nova ponte', fonte: 'G1', url: 'https://exemplo/1'),
    const Manchete(titulo: 'Nova Ponte!', fonte: 'Outro', url: 'https://x/2'),
    const Manchete(titulo: 'Mercado sobe', fonte: 'Folha', url: 'https://x/3'),
  ], cfg);
  check(manchetes.length == 3, 'três manchetes entram');
  check(manchetes.first.fonte == 'G1' && manchetes.first.temUrl,
      'manchete com fonte e link');

  const clima = ClimaAgora(temperatura: 24, codigo: 0);
  final itemClima = itemDeClima(clima, 'São Paulo');
  check(itemClima != null && itemClima.titulo.contains('24 °C'),
      'clima vira item');
  check(itemClima!.detalhe == 'São Paulo', 'clima guarda lugar');
  check(itemDeClima(const ClimaAgora(temperatura: 999), 'x') == null,
      'clima inválido não vira item');

  // --- Montagem, seções desligadas e sem conta ---------------------------
  final completo = montarBriefing(
    config: cfg,
    agora: agora,
    emails: [
      const MensagemGmail(id: '1', de: 'Ana', assunto: 'Fatura', importante: true),
    ],
    eventos: [
      EventoGoogle(id: 'a', titulo: 'Reunião', inicioMs: ms(DateTime(2026, 12, 24, 14))),
    ],
    tarefas: [const TarefaGoogle(id: 't1', titulo: 'Pagar conta')],
    manchetes: [const Manchete(titulo: 'Nova ponte', fonte: 'G1', url: 'u')],
    clima: clima,
    lugar: 'São Paulo',
  );
  check(completo.total == 5, 'montou as cinco seções');
  check(completo.quantidade(SecaoBriefing.emails) == 1, 'conta e-mails');
  final fala = falaCurta(completo);
  check(fala.startsWith('Resumo do dia:'), 'fala começa com resumo do dia');
  check(fala.contains('1 e-mail importante'), 'singular de e-mail');
  check(fala.contains('1 compromisso'), 'compromisso na fala');
  check(fala.contains('1 tarefa pendente'), 'tarefa na fala');
  check(fala.contains('1 manchete'), 'manchete na fala');
  check(fala.contains('24 °C') && fala.contains('em São Paulo'),
      'clima com lugar na fala');

  final soNoticias = montarBriefing(
    config: cfg.copiarCom(
        emails: false, agenda: false, tarefas: false, clima: false),
    agora: agora,
    emails: [const MensagemGmail(id: '1', assunto: 'X', importante: true)],
    manchetes: [const Manchete(titulo: 'Nova ponte', fonte: 'G1', url: 'u')],
  );
  check(soNoticias.total == 1 && soNoticias.quantidade(SecaoBriefing.emails) == 0,
      'seção desligada não entra');

  final semConta = montarBriefing(
    config: cfg,
    agora: agora,
    semConta: true,
    manchetes: [const Manchete(titulo: 'Nova ponte', fonte: 'G1', url: 'u')],
  );
  check(semConta.semConta, 'marca sem conta');
  check(semConta.avisos.first.contains('Conta Google não conectada'),
      'avisa que falta conectar');
  check(semConta.total == 1, 'notícia continua sem conta');
  final semContaSoNoticias = montarBriefing(
    config: cfg.copiarCom(emails: false, agenda: false, tarefas: false),
    agora: agora,
    semConta: true,
  );
  check(semContaSoNoticias.avisos.isEmpty,
      'sem seção de conta não avisa falta de conta');

  final vazio = montarBriefing(config: cfg, agora: agora);
  check(vazio.vazio, 'briefing vazio');
  check(falaCurta(vazio).contains('Sem novidades'), 'fala honesta quando vazio');
  final vazioComAviso = montarBriefing(
    config: cfg,
    agora: agora,
    semConta: true,
  );
  check(falaCurta(vazioComAviso).contains('Conta Google não conectada'),
      'fala vazia inclui aviso');

  check(falaDoPrimeiro(emails.first).contains('Fatura de dezembro'),
      'ler o primeiro diz o título');
  check(textoDaNotificacao(completo).startsWith('• '),
      'notificação lista itens');
  final muitos = Briefing(
    geradoEmMs: agora.millisecondsSinceEpoch,
    itens: [
      for (var i = 0; i < 5; i++)
        BriefingItem(
          id: 'noticia:$i',
          secao: SecaoBriefing.noticias,
          titulo: 'Manchete $i',
        ),
    ],
  );
  check(textoDaNotificacao(muitos).contains('mais'),
      'notificação resume o excesso');

  // --- Novos hoje e cache -------------------------------------------------
  final estadoInicial = const BriefingEstado();
  check(itensNovosHoje(completo, estadoInicial, agora).length == 5,
      'tudo é novo no primeiro briefing');
  final estadoComFatura = estadoInicial
      .marcarVistos(['email:1'], agora: agora);
  final novos = itensNovosHoje(completo, estadoComFatura, agora);
  check(novos.length == 4 && novos.every((i) => i.id != 'email:1'),
      'e-mail já visto não repete');

  final cache = Briefing.deJson(jsonEncode(completo.paraJson()));
  check(cache != null && cache.total == 5, 'briefing sobrevive ao JSON');
  check(cache!.validoEm(agora.millisecondsSinceEpoch + 10 * 60 * 1000),
      'cache de 10 minutos é válido');
  check(!cache.validoEm(agora.millisecondsSinceEpoch + 31 * 60 * 1000),
      'cache de 31 minutos venceu');
  check(!cache.validoEm(agora.millisecondsSinceEpoch - 1000),
      'cache do futuro não é válido');
  check(!vazio.validoEm(agora.millisecondsSinceEpoch),
      'briefing vazio não é cache válido');
  check(Briefing.deJson('nada') == null, 'JSON inválido de cache vira nulo');

  // Chaves de preferência fixas.
  check(chaveBriefingConfig == 'jarvis.briefing.config.v1', 'chave da config');
  check(chaveBriefingEstado == 'jarvis.briefing.estado.v1', 'chave do estado');
  check(chaveBriefingCache == 'jarvis.briefing.cache.v1', 'chave do cache');
  check(briefingTimeoutFonte.inSeconds == 6, 'timeout de 6 s por fonte');
  check(briefingTimeoutTotal.inSeconds == 12, 'timeout total de 12 s');
  check(briefingValidadeCache.inMinutes == 30, 'cache de 30 min');

  if (erros == 0) {
    print('OK: briefing — configuração, estado do dia, classificação, resumo '
        'extrativo, fala curta e cache (Fase 5).');
  } else {
    print('FALHOU: $erros problema(s).');
  }
}
