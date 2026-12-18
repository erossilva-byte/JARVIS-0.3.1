import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/continuidade_resposta.dart';
import 'continuidade_resposta_store.dart';
import 'fala_jarvis.dart';

/// O resto da resposta interrompida, na tela de segundo plano.
///
/// Aparece só quando há um pendente válido. “Continuar de onde parou” fala as
/// partes que faltam, uma por vez; “Descartar” apaga. Sem voz, o pendente fica
/// guardado e o cartão explica — nada é apagado por uma falha de síntese.
class ContinuidadeRespostaCard extends StatefulWidget {
  const ContinuidadeRespostaCard({
    super.key,
    this.pendente,
    this.store,
    this.falar,
    this.agora,
  });

  /// Pendente já carregado; quando nulo, lê do armazenamento.
  final RespostaPendente? pendente;

  final ContinuidadeRespostaStore? store;

  /// Como falar um trecho; nulo usa a fala do JARVIS (plano de voz incluído).
  final Future<bool> Function(String texto)? falar;

  /// Hora usada no resumo; nula usa o relógio do aparelho.
  final DateTime? agora;

  @override
  State<ContinuidadeRespostaCard> createState() =>
      _ContinuidadeRespostaCardState();
}

class _ContinuidadeRespostaCardState extends State<ContinuidadeRespostaCard> {
  late final ContinuidadeRespostaStore _store =
      widget.store ?? ContinuidadeRespostaStore();
  RespostaPendente? _pendente;
  bool _lido = false;
  bool _falando = false;
  String _aviso = '';

  @override
  void initState() {
    super.initState();
    if (widget.pendente != null) {
      _pendente = widget.pendente;
      _lido = true;
    } else {
      unawaited(_ler());
    }
  }

  Future<void> _ler() async {
    try {
      final pendente = await _store.carregar();
      if (!mounted) return;
      setState(() {
        _pendente = pendente;
        _lido = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _lido = true);
    }
  }

  Future<void> _continuar() async {
    final pendente = _pendente;
    if (pendente == null || _falando) return;
    final partes = ContinuidadeDaResposta.partesPendentes(pendente);
    setState(() {
      _falando = true;
      _aviso = '';
    });
    for (final parte in partes) {
      final falou = await _falar(parte);
      if (!mounted) return;
      if (!falou) {
        setState(() {
          _falando = false;
          _aviso = 'A voz do aparelho não respondeu. O resto continua guardado.';
        });
        return;
      }
    }
    try {
      await _store.limpar();
    } catch (_) {
      // Sem armazenamento o cartão ainda pode fechar a lista na tela.
    }
    if (!mounted) return;
    setState(() {
      _falando = false;
      _pendente = null;
      _aviso = 'O resto da resposta foi falado.';
    });
  }

  Future<bool> _falar(String texto) async {
    final falar = widget.falar;
    if (falar != null) return falar(texto);
    try {
      return await FalaJarvis().falar(texto);
    } catch (_) {
      return false;
    }
  }

  Future<void> _descartar() async {
    setState(() {
      _pendente = null;
      _aviso = 'Resto descartado.';
    });
    try {
      await _store.limpar();
    } catch (_) {
      // Sem armazenamento nada a apagar.
    }
  }

  @override
  Widget build(BuildContext context) {
    final pendente = _pendente;
    if (!_lido || pendente == null) return const SizedBox.shrink();
    final cores = Theme.of(context).colorScheme;
    final agora = widget.agora ?? DateTime.now();

    return Container(
      key: const ValueKey('continuidade-resposta-card'),
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: cores.surfaceContainerHighest.withValues(alpha: .35),
        border: Border.all(color: cores.outlineVariant.withValues(alpha: .5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.play_circle_outline_rounded,
                  size: 18, color: cores.primary),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Resposta interrompida',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            ContinuidadeDaResposta.resumo(pendente, agora: agora),
            key: const ValueKey('continuidade-resumo'),
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: cores.onSurfaceVariant),
          ),
          const SizedBox(height: 6),
          Text(
            pendente.amostra,
            key: const ValueKey('continuidade-texto'),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: [
            FilledButton.icon(
              key: const ValueKey('continuidade-continuar'),
              onPressed: _falando ? null : _continuar,
              icon: _falando
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.volume_up_rounded, size: 17),
              label: Text(_falando ? 'Falando…' : 'Continuar de onde parou',
                  style: const TextStyle(fontSize: 10)),
            ),
            TextButton(
              key: const ValueKey('continuidade-descartar'),
              onPressed: _falando ? null : _descartar,
              child: const Text('Descartar', style: TextStyle(fontSize: 10)),
            ),
          ]),
          if (_aviso.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _aviso,
                key: const ValueKey('continuidade-aviso'),
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: cores.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );
  }
}
