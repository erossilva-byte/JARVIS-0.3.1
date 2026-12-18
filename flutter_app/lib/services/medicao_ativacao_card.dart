import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/medicao_ativacao.dart';
import '../core/persona.dart';
import 'aparelho_do_teste_store.dart';
import 'medicao_ativacao_store.dart';

/// A medição de 50 falas, na tela de ativação.
///
/// O aceite da Fase 6 pede 50 falas por modo, com TV ligada. O app não sabe
/// quando a pessoa falou e o detector não acordou — só quem tentou sabe. Por
/// isso a medição é manual: um toque em **acordou** ou **não acordou** depois de
/// cada tentativa, e a taxa sai daí.
///
/// O cartão não promete o que não mede: falso positivo fica no registro de
/// disparos, e a tela diz isso.
class MedicaoAtivacaoCard extends StatefulWidget {
  const MedicaoAtivacaoCard({
    super.key,
    this.persona,
    this.store,
  });

  /// Persona em vigor; quando nula, lê `PersonaAtiva.atual`.
  final Persona? persona;

  /// Armazenamento injetável no teste.
  final MedicaoAtivacaoStore? store;

  @override
  State<MedicaoAtivacaoCard> createState() => _MedicaoAtivacaoCardState();
}

class _MedicaoAtivacaoCardState extends State<MedicaoAtivacaoCard> {
  late final MedicaoAtivacaoStore _store =
      widget.store ?? MedicaoAtivacaoStore();
  MedicaoDaAtivacao _medicao = MedicaoDaAtivacao.vazia;
  bool _lido = false;
  bool _salvando = false;

  /// Nome deste aparelho no teste em dois celulares (bloco 167).
  String _aparelho = '';

  @override
  void initState() {
    super.initState();
    unawaited(_ler());
  }

  Future<void> _ler() async {
    final medicao = await _store.carregar();
    final aparelho = await AparelhoDoTesteStore().carregar();
    if (!mounted) return;
    setState(() {
      _medicao = medicao;
      _aparelho = aparelho;
      _lido = true;
    });
  }

  Future<void> _registrar(bool acordou) async {
    if (_salvando) return;
    setState(() => _salvando = true);
    final persona = widget.persona ?? PersonaAtiva.atual;
    final nova =
        await _store.registrar(persona, acordou, aparelho: _aparelho);
    if (!mounted) return;
    setState(() {
      _medicao = nova;
      _salvando = false;
    });
  }

  Future<void> _limpar() async {
    await _store.limpar();
    if (!mounted) return;
    setState(() => _medicao = MedicaoDaAtivacao.vazia);
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final persona = widget.persona ?? PersonaAtiva.atual;
    final cor = Color(persona.cor);
    final progresso = _medicao.totalDe(persona) / MedicaoDaAtivacao.alvo;

    return Container(
      key: const ValueKey('medicao-ativacao-card'),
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
              Icon(Icons.science_rounded, size: 20, color: cor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Medir a palavra do ${persona.curto}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              if (_medicao.totalDe(persona) > 0)
                TextButton(
                  key: const ValueKey('medicao-limpar'),
                  onPressed: _salvando ? null : _limpar,
                  child: const Text('Recomeçar'),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Faça 50 tentativas por modo, com a TV ligada, e diga se o detector '
            'acordou. O app não adivinha o que você falou: quem sabe é você.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          LinearProgressIndicator(
            value: _lido ? progresso.clamp(0.0, 1.0) : 0,
            minHeight: 6,
            color: cor,
            backgroundColor: cores.outlineVariant.withValues(alpha: .4),
          ),
          const SizedBox(height: 8),
          Text(
            _medicao.resumoDe(persona),
            key: const ValueKey('medicao-resumo'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (_aparelho.isNotEmpty)
            Text(
              'Aparelho: $_aparelho',
              key: const ValueKey('medicao-aparelho'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  key: const ValueKey('medicao-acertou'),
                  onPressed: _lido && !_salvando ? () => _registrar(true) : null,
                  icon: const Icon(Icons.hearing_rounded, size: 18),
                  label: const Text('Acordou'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey('medicao-falhou'),
                  onPressed: _lido && !_salvando ? () => _registrar(false) : null,
                  icon: const Icon(Icons.volume_off_rounded, size: 18),
                  label: const Text('Não acordou'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Falso positivo não entra nesta conta: ele aparece no registro de '
            'disparos, quando o detector acorda sem ninguém chamar.',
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
