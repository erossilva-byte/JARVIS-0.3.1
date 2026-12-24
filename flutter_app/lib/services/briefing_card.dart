import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/briefing.dart';
import '../ui_common.dart';
import 'aparelho_service.dart';
import 'briefing_service.dart';
import 'conta_google_page.dart';
import 'fala_jarvis.dart';

/// Cartão do briefing na tela inicial (Fase 5).
///
/// Mostra o último resumo guardado (o mesmo que a abertura gerou), com a fala
/// curta, até três itens e os botões:
/// - “Ler o primeiro” fala o primeiro item;
/// - “Responder” aparece quando o primeiro item é e-mail com remetente e abre
///   a conta Google (rascunho/confirmação continuam lá);
/// - “Abrir no app” abre o Gmail ou a Agenda no Android, conforme a seção;
/// - “Silenciar hoje” silencia o aviso só pelo resto do dia e some com o
///   cartão.
///
/// Sem resumo guardado (ou com o aviso desligado/silenciado), o cartão não
/// aparece. Nada é inventado: o texto vem do cache gravado pelo serviço.
class BriefingCartao extends StatefulWidget {
  const BriefingCartao({
    super.key,
    this.servico,
    this.falar,
    this.agora,
    this.abrirApp,
  });

  final BriefingService? servico;
  final Future<void> Function(String texto)? falar;
  final DateTime Function()? agora;
  final Future<void> Function(String pacote)? abrirApp;

  @override
  State<BriefingCartao> createState() => _BriefingCartaoState();
}

class _BriefingCartaoState extends State<BriefingCartao> {
  late final BriefingService _servico = widget.servico ?? BriefingService();
  BriefingConfig _config = const BriefingConfig();
  Briefing? _briefing;
  bool _silenciado = false;
  bool _carregando = true;

  DateTime get _tempo => (widget.agora ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    unawaited(_carregar());
  }

  Future<void> _carregar() async {
    final loja = await _servico.store;
    final cfg = loja.lerConfig();
    final cache = loja.lerCache();
    final tempo = _tempo;
    final silenciado = cfg.silenciadoEm(tempo);
    if (!mounted) return;
    setState(() {
      _config = cfg;
      _silenciado = silenciado;
      _briefing = cache;
      _carregando = false;
    });
  }

  Future<void> _falar(String texto) async {
    try {
      if (widget.falar != null) {
        await widget.falar!(texto);
      } else {
        await FalaJarvis().falar(texto);
      }
    } catch (_) {
      // Sem canal de voz, o texto continua no cartão.
    }
  }

  Future<void> _lerPrimeiro(BriefingItem item) => _falar(falaDoPrimeiro(item));

  Future<void> _responder() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ContaGooglePage()),
    );
  }

  Future<void> _abrirNoApp(BriefingItem item) async {
    final pacote = switch (item.secao) {
      SecaoBriefing.agenda || SecaoBriefing.tarefas => 'com.google.android.calendar',
      _ => 'com.google.android.gm',
    };
    try {
      if (widget.abrirApp != null) {
        await widget.abrirApp!(pacote);
      } else {
        await AparelhoService().abrirApp(pacote);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(
        content: Text('Não consegui abrir o app neste aparelho.'),
      ));
    }
  }

  Future<void> _silenciarHoje() async {
    setState(() => _silenciado = true);
    try {
      await _servico.silenciarHoje(agora: _tempo);
    } catch (_) {
      // O cartão já sumiu; o ajuste fica para o próximo toque na tela.
    }
  }

  @override
  Widget build(BuildContext context) {
    final briefing = _briefing;
    if (_carregando ||
        _silenciado ||
        briefing == null ||
        briefing.vazio ||
        !_config.avisarAoAbrir) {
      return const SizedBox.shrink();
    }
    final itens = briefing.itens.take(3).toList();
    final primeiro = briefing.itens.first;
    final podeResponder = primeiro.secao == SecaoBriefing.emails &&
        primeiro.remetente.isNotEmpty;
    return Material(
      key: const ValueKey('briefing-cartao'),
      color: panel,
      borderRadius: BorderRadius.circular(15),
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.summarize_rounded, color: cyan, size: 18),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('RESUMO DO DIA',
                    style: TextStyle(
                        fontSize: 9,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w700)),
              ),
              Text(
                briefing.doCache ? 'CACHE' : 'AGORA',
                style: TextStyle(
                    fontSize: 8,
                    letterSpacing: 1,
                    color: cyan.withValues(alpha: .8)),
              ),
            ]),
            const SizedBox(height: 8),
            Text(
              falaCurta(briefing),
              key: const ValueKey('briefing-fala'),
              style: const TextStyle(fontSize: 11, height: 1.45),
            ),
            const SizedBox(height: 8),
            for (final item in itens)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '• ${item.titulo}',
                  style: const TextStyle(color: muted, fontSize: 10),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            if (briefing.avisos.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                briefing.avisos.first,
                key: const ValueKey('briefing-aviso'),
                style: const TextStyle(
                    color: Color(0xFFFFC66D), fontSize: 10),
              ),
            ],
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              FilledButton.tonalIcon(
                key: const ValueKey('briefing-falar'),
                onPressed: () => _lerPrimeiro(primeiro),
                icon: const Icon(Icons.volume_up_rounded, size: 15),
                label: const Text('Ler o primeiro',
                    style: TextStyle(fontSize: 10.5)),
              ),
              if (podeResponder)
                OutlinedButton.icon(
                  key: const ValueKey('briefing-responder'),
                  onPressed: _responder,
                  icon: const Icon(Icons.reply_rounded, size: 15),
                  label: const Text('Responder',
                      style: TextStyle(fontSize: 10.5)),
                ),
              OutlinedButton.icon(
                key: const ValueKey('briefing-abrir'),
                onPressed: () => _abrirNoApp(primeiro),
                icon: const Icon(Icons.open_in_new_rounded, size: 15),
                label: const Text('Abrir no app',
                    style: TextStyle(fontSize: 10.5)),
              ),
              TextButton(
                key: const ValueKey('briefing-silenciar'),
                onPressed: _silenciarHoje,
                child: const Text('Silenciar hoje',
                    style: TextStyle(fontSize: 10.5)),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
