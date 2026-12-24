import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/medicao_escuta.dart';
import 'medicao_escuta_store.dart';

/// Cartão de métricas da escuta — Fase 2, bloco 2F.
///
/// Mostra os números locais (p50/p95 até a transcrição, recusa do locutor,
/// reciclagens do detector, enganos marcados) e permite marcar o último
/// disparo como engano ou limpar a medição. Nenhum áudio ou texto falado é
/// guardado.
class DiagnosticoEscutaCard extends StatefulWidget {
  const DiagnosticoEscutaCard({super.key, this.store});

  final MedicaoEscutaStore? store;

  @override
  State<DiagnosticoEscutaCard> createState() => _DiagnosticoEscutaCardState();
}

class _DiagnosticoEscutaCardState extends State<DiagnosticoEscutaCard> {
  late final MedicaoEscutaStore _store =
      widget.store ?? MedicaoEscutaStore();
  MedicaoDaEscuta _medicao = MedicaoDaEscuta.vazia;
  bool _lido = false;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    unawaited(_ler());
  }

  Future<void> _ler() async {
    final medicao = await _store.carregar();
    if (!mounted) return;
    setState(() {
      _medicao = medicao;
      _lido = true;
    });
  }

  Future<void> _marcarEngano() async {
    if (_salvando) return;
    setState(() => _salvando = true);
    final nova = await _store.marcarUltimoComoEngano();
    if (!mounted) return;
    setState(() {
      _medicao = nova;
      _salvando = false;
    });
  }

  Future<void> _limpar() async {
    await _store.limpar();
    if (!mounted) return;
    setState(() => _medicao = MedicaoDaEscuta.vazia);
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final resumo = _medicao.resumo();
    final temAmostra = _medicao.amostras.isNotEmpty;

    return Container(
      key: const ValueKey('diagnostico-escuta-card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: cores.surfaceContainerHighest.withValues(alpha: .45),
        border: Border.all(color: cores.outlineVariant.withValues(alpha: .6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.insights_rounded, size: 20, color: cores.primary),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Métricas da escuta',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              if (temAmostra)
                TextButton(
                  key: const ValueKey('diagnostico-escuta-limpar'),
                  onPressed: _salvando ? null : _limpar,
                  child: const Text('Limpar'),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _lido
                ? resumo.resumoTexto
                : 'Lendo as métricas gravadas no aparelho…',
            key: const ValueKey('diagnostico-escuta-resumo'),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.45),
          ),
          if (_lido && temAmostra) ...[
            const SizedBox(height: 8),
            Text(
              'Até a transcrição: p50 ${resumo.p50Texto} · p95 '
              '${resumo.p95Texto} · recusa do locutor '
              '${resumo.taxaDeRecusaTexto} · reciclagens '
              '${resumo.reciclagens} · enganos ${resumo.enganos}',
              key: const ValueKey('diagnostico-escuta-numeros'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const ValueKey('diagnostico-escuta-engano'),
              onPressed: _salvando ? null : _marcarEngano,
              icon: const Icon(Icons.flag_outlined, size: 18),
              label: const Text('Marcar último disparo como engano'),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            'Só números e horários ficam gravados. Nenhum áudio ou texto '
            'falado entra nesta medição.',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: cores.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
