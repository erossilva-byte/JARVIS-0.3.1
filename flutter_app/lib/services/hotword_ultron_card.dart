import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/confirmacao_ativacao.dart';
import '../core/hotword_por_modo.dart';
import '../core/persona.dart';
import 'hotword_modo_service.dart';
import '../core/texto_vivo.dart';

/// A seção do ULTRON na tela de ativação.
///
/// Mostra o conjunto próprio do ULTRON (as três linhas), se ele está **armado
/// agora** ou **em espera**, e por quê. Não há botão de ligar: o conjunto segue
/// o modo em vigor, e trocar de modo já rearma o detector. Fingir um interruptor
/// aqui prometeria uma escuta que o modo não permite.
///
/// Quando o modo é ULTRON mas as linhas dele nunca foram gravadas no aparelho, o
/// detector cai para o conjunto do JARVIS. Nesse caso a seção avisa, em vermelho,
/// que "Jarvis" ainda acorda — em vez de mostrar "armado" e enganar.
class HotwordUltronCard extends StatefulWidget {
  const HotwordUltronCard({
    super.key,
    this.persona,
    this.conjuntoUltronGravado,
  });

  /// Persona em vigor; quando nula, lê `PersonaAtiva.atual`.
  final Persona? persona;

  /// Conjunto do ULTRON já gravado? Quando nulo, lê das preferências.
  final bool? conjuntoUltronGravado;

  @override
  State<HotwordUltronCard> createState() => _HotwordUltronCardState();
}

class _HotwordUltronCardState extends State<HotwordUltronCard> {
  bool _gravado = true;
  bool _lido = false;

  @override
  void initState() {
    super.initState();
    if (widget.conjuntoUltronGravado != null) {
      _gravado = widget.conjuntoUltronGravado!;
      _lido = true;
    } else {
      unawaited(_ler());
    }
  }

  Future<void> _ler() async {
    final gravado = await HotwordModoService().conjuntoUltronGravado();
    if (!mounted) return;
    setState(() {
      _gravado = gravado;
      _lido = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final emVigor = widget.persona ?? PersonaAtiva.atual;
    final conjunto = HotwordDoModo.conjunto(Persona.ultron);
    final armado = HotwordDoModo.armadoAgora(emVigor, Persona.ultron);
    final queda = _lido &&
        HotwordDoModo.quedaParaJarvis(emVigor, conjuntoUltronGravado: _gravado);
    final cor = Color(Persona.ultron.cor);
    final estado = queda
        ? HotwordDoModo.estadoComQueda(emVigor,
            conjuntoUltronGravado: _gravado)
        : HotwordDoModo.estadoDoConjunto(emVigor, Persona.ultron);

    return Container(
      key: const ValueKey('hotword-ultron-card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: cores.surfaceContainerHighest.withValues(alpha: .45),
        border: Border.all(
          color: (queda || armado ? cor : cores.outlineVariant)
              .withValues(alpha: .6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.bolt_rounded, size: 20, color: cor),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Palavra de ativação do ULTRON',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Container(
                key: const ValueKey('hotword-ultron-estado'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (queda || armado ? cor : cores.outline)
                      .withValues(alpha: .18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  estado,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: queda || armado ? cor : cores.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            queda
                ? 'O detector está ouvindo o ${HotwordDoModo.conjuntoArmado(emVigor, conjuntoUltronGravado: _gravado)}.'
                : HotwordDoModo.motivoDoEstado(emVigor, Persona.ultron),
            key: const ValueKey('hotword-ultron-motivo'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (queda) ...[
            const SizedBox(height: 10),
            Container(
              key: const ValueKey('hotword-ultron-queda'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: cor.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: cor.withValues(alpha: .55)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.warning_amber_rounded, size: 18, color: cor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      HotwordDoModo.avisoDeQueda(emVigor,
                          conjuntoUltronGravado: _gravado),
                      style: const TextStyle(fontSize: 12, height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          for (final variante in conjunto.variantes)
            Padding(
              key: ValueKey('hotword-ultron-${variante.id}'),
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    armado && !queda
                        ? Icons.hearing_rounded
                        : Icons.bedtime_rounded,
                    size: 15,
                    color: armado && !queda ? cor : cores.outline,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${variante.frase} — ${variante.dica}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Text(
            HotwordDoModo.resumoDoConjunto(Persona.ultron),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          Text(
            ConfirmacaoDaAtivacao.descricao(Persona.ultron),
            key: const ValueKey('hotword-ultron-confirmacao'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          Text(
            comPersona('Um conjunto por vez: no ULTRON, “Jarvis” não acorda. O conjunto ' 'do JARVIS continua guardado para a volta.'),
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
