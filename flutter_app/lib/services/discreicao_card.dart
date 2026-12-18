import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/discreicao.dart';
import '../ui_common.dart';
import 'discreicao_store.dart';
import 'pilula_service.dart';

/// Quem aplica a mudança na pílula do topo; o cartão testa sem Android.
abstract interface class DiscreicaoGateway {
  /// Atualiza a pílula com o estado em vigor.
  ///
  /// Devolve `true` só quando o Android confirmou a atualização. Sem pílula
  /// ativa, devolve `false` — o cartão diz isso em vez de fingir o cinza.
  Future<bool> atualizarPilula();
}

/// Caminho real: usa a mesma instância da pílula que o app já mantém.
class PilulaDiscretaoGateway implements DiscreicaoGateway {
  const PilulaDiscretaoGateway();

  @override
  Future<bool> atualizarPilula() async {
    try {
      return await PilulaService.atual.atualizar();
    } catch (_) {
      return false;
    }
  }
}

/// O interruptor do modo discrição, na tela de segundo plano.
///
/// O cartão diz o que muda e o que não muda. Ele não promete camuflagem
/// completa: ícone, nome do app e notificação do serviço continuam iguais.
class DiscreicaoCard extends StatefulWidget {
  const DiscreicaoCard({
    super.key,
    this.store,
    this.gateway,
  });

  final DiscreicaoStore? store;
  final DiscreicaoGateway? gateway;

  @override
  State<DiscreicaoCard> createState() => _DiscreicaoCardState();
}

class _DiscreicaoCardState extends State<DiscreicaoCard> {
  late final DiscreicaoStore _store = widget.store ?? DiscreicaoStore();
  late final DiscreicaoGateway _gateway =
      widget.gateway ?? const PilulaDiscretaoGateway();

  bool _ativo = false;
  bool _lido = false;
  bool _salvando = false;
  String _aviso = '';

  @override
  void initState() {
    super.initState();
    unawaited(_ler());
  }

  Future<void> _ler() async {
    final ativo = await _store.carregar();
    if (!mounted) return;
    setState(() {
      _ativo = ativo;
      _lido = true;
    });
  }

  Future<void> _alternar(bool valor) async {
    if (_salvando) return;
    setState(() {
      _salvando = true;
      _aviso = '';
    });
    _ativo = await _store.salvar(valor);
    final pilula = await _gateway.atualizarPilula();
    if (!mounted) return;
    setState(() {
      _salvando = false;
      if (!pilula) {
        _aviso = 'Preferência gravada. A pílula não está ativa neste momento; '
            'o cinza vale na próxima vez que ela subir.';
      } else {
        _aviso = valor
            ? 'Modo discrição ligado. A voz ficou muda e a pílula está em cinza.'
            : 'Modo discrição desligado. A voz e a pílula voltaram ao normal.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;

    return Container(
      key: const ValueKey('discreicao-card'),
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: cores.surfaceContainerHighest.withValues(alpha: .30),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _ativo
              ? const Color(0xFF8A9AA5).withValues(alpha: .55)
              : cores.outlineVariant.withValues(alpha: .5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                _ativo
                    ? Icons.visibility_off_rounded
                    : Icons.visibility_rounded,
                size: 21,
                color: _ativo ? const Color(0xFF8A9AA5) : cores.primary,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  Discreicao.rotulo,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
              Switch(
                key: const ValueKey('discreicao-switch'),
                value: _ativo,
                onChanged: _lido && !_salvando ? _alternar : null,
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            Discreicao.resumo,
            key: const ValueKey('discreicao-resumo'),
            style: const TextStyle(fontSize: 11, height: 1.4),
          ),
          const SizedBox(height: 8),
          for (final efeito in Discreicao.efeitos)
            Padding(
              padding: const EdgeInsets.only(bottom: 4, right: 6),
              child: Text(
                '• $efeito',
                key: const ValueKey('discreicao-efeitos'),
                style: const TextStyle(fontSize: 10.5, height: 1.4),
              ),
            ),
          const SizedBox(height: 6),
          const Text(
            'O QUE ELE NÃO FAZ',
            style: TextStyle(
                color: Color(0xFFFFC66D),
                fontSize: 9.5,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          for (final limite in Discreicao.limites)
            Padding(
              padding: const EdgeInsets.only(bottom: 4, right: 6),
              child: Text(
                '• $limite',
                style:
                    const TextStyle(color: muted, fontSize: 10, height: 1.4),
              ),
            ),
          if (_aviso.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4, right: 6),
              child: Text(
                _aviso,
                key: const ValueKey('discreicao-aviso'),
                style: const TextStyle(
                    color: Color(0xFFFFC66D), fontSize: 10.5, height: 1.4),
              ),
            ),
        ],
      ),
    );
  }
}
