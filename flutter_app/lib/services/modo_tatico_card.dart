import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/modo_tatico.dart';
import '../ui_common.dart';
import 'modo_tatico_store.dart';

/// Escolha do modo tático, no topo do mapa da voz.
///
/// O cartão mostra o que cada modo libera e o que bloqueia. Desde o bloco 173 o
/// filtro vale também para as ações do aparelho pedidas por voz (ligar,
/// mensagem, música, lanterna, apps), não só para telas e catálogo.
class ModoTaticoCard extends StatefulWidget {
  const ModoTaticoCard({
    super.key,
    this.inicial,
    this.aoMudar,
    this.store,
  });

  /// Modo já lido pela página; quando nulo, o cartão lê o armazenamento.
  final ModoTatico? inicial;

  /// Avisa a página para refazer o catálogo com o modo novo.
  final void Function(ModoTatico modo)? aoMudar;

  final ModoTaticoStore? store;

  @override
  State<ModoTaticoCard> createState() => _ModoTaticoCardState();
}

class _ModoTaticoCardState extends State<ModoTaticoCard> {
  late final ModoTaticoStore _store = widget.store ?? ModoTaticoStore();
  ModoTatico _modo = ModoTatico.livre;
  bool _lido = false;
  String _aviso = '';

  @override
  void initState() {
    super.initState();
    if (widget.inicial != null) {
      _modo = widget.inicial!;
      _lido = true;
    } else {
      unawaited(_ler());
    }
  }

  Future<void> _ler() async {
    final modo = await _store.carregar();
    if (!mounted) return;
    setState(() {
      _modo = modo;
      _lido = true;
    });
    widget.aoMudar?.call(modo);
  }

  Future<void> _escolher(ModoTatico modo) async {
    setState(() {
      _modo = modo;
      _aviso = 'Modo ${modo.nome} gravado. O catálogo abaixo já usa este filtro.';
    });
    final gravado = await _store.salvar(modo);
    if (!mounted) return;
    setState(() => _modo = gravado);
    widget.aoMudar?.call(gravado);
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final liberados = [
      for (final grupo in GrupoDeFerramentas.values)
        if (_modo.permite(grupo)) grupo.nome,
    ];

    return Container(
      key: const ValueKey('modo-tatico-card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cores.surfaceContainerHighest.withValues(alpha: .35),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cores.outlineVariant.withValues(alpha: .5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.tune_rounded, size: 20, color: cyan),
              const SizedBox(width: 9),
              const Expanded(
                child: Text('Modo tático',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Escolha o foco. O mapa abaixo, as telas abertas por voz e as ações '
            'do aparelho pedidas por voz (ligar, mensagem, música, lanterna) '
            'passam a respeitar o modo; o grupo Sistema fica sempre liberado '
            'para você poder voltar ao modo Livre.',
            style: TextStyle(fontSize: 10.5, color: muted, height: 1.4),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final modo in ModoTatico.values)
                ChoiceChip(
                  key: ValueKey('modo-tatico-${modo.name}'),
                  label: Text(modo.nome),
                  selected: _modo == modo,
                  onSelected: _lido ? (_) => _escolher(modo) : null,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _modo.resumo,
            key: const ValueKey('modo-tatico-resumo'),
            style: const TextStyle(fontSize: 11, height: 1.4),
          ),
          const SizedBox(height: 4),
          Text(
            'Liberado: ${liberados.join(', ')}.',
            key: const ValueKey('modo-tatico-liberado'),
            style: const TextStyle(fontSize: 10.5, color: muted, height: 1.4),
          ),
          if (_modo.bloqueados.isNotEmpty)
            Text(
              'Bloqueado neste modo: '
              '${_modo.bloqueados.map((g) => g.nome).join(', ')}.',
              key: const ValueKey('modo-tatico-bloqueado'),
              style: const TextStyle(
                  fontSize: 10.5, color: Color(0xFFFFC66D), height: 1.4),
            ),
          const SizedBox(height: 4),
          const Text(
            'Limite: o portão vale para a voz e para as rotinas que usam os '
            'mesmos executores. O toque direto nas telas do app continua fora '
            'dele; para esconder dados, o caminho segue sendo o PIN de coação.',
            key: ValueKey('modo-tatico-limite-acoes'),
            style: TextStyle(fontSize: 10, color: muted, height: 1.4),
          ),
          if (_aviso.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _aviso,
                key: const ValueKey('modo-tatico-aviso'),
                style: const TextStyle(
                    color: Color(0xFF54D6A0), fontSize: 10.5, height: 1.4),
              ),
            ),
        ],
      ),
    );
  }
}
