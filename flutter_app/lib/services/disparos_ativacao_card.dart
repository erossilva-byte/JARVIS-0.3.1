import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/registro_ativacao.dart';
import 'registro_ativacao_store.dart';

/// Cartão dos últimos disparos da palavra de ativação.
///
/// Mostra hora, palavra, conjunto armado e confiança — e diz "não informada"
/// quando o motor não manda nota. O botão de limpar apaga só o registro; não
/// mexe na escuta nem nas frases escolhidas.
class DisparosDaAtivacaoCard extends StatefulWidget {
  const DisparosDaAtivacaoCard({super.key, this.registro});

  final RegistroDaAtivacao? registro;

  @override
  State<DisparosDaAtivacaoCard> createState() => _DisparosDaAtivacaoCardState();
}

class _DisparosDaAtivacaoCardState extends State<DisparosDaAtivacaoCard> {
  late final RegistroDaAtivacao _registro =
      widget.registro ?? const RegistroDeAtivacaoStore();
  List<DisparoDaAtivacao> _disparos = const [];
  bool _carregado = false;

  @override
  void initState() {
    super.initState();
    unawaited(_carregar());
  }

  Future<void> _carregar() async {
    final lista = await _registro.carregar();
    if (!mounted) return;
    setState(() {
      _disparos = lista;
      _carregado = true;
    });
  }

  Future<void> _limpar() async {
    final ok = await _registro.limpar();
    if (!mounted) return;
    setState(() {
      if (ok) _disparos = const [];
    });
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey('disparos-card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: cores.surfaceContainerHighest.withValues(alpha: .45),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.history_rounded, size: 18, color: cores.primary),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Últimos disparos da palavra de ativação',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              if (_disparos.isNotEmpty)
                TextButton(
                  key: const ValueKey('disparos-limpar'),
                  onPressed: _limpar,
                  child: const Text('Limpar'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _carregado
                ? RegistroDeDisparos.resumo(_disparos)
                : 'Lendo o registro…',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (_disparos.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (var i = 0; i < _disparos.length; i++)
              Padding(
                key: ValueKey('disparo-$i'),
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _disparos[i].horaTexto,
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${_disparos[i].palavra} · '
                        '${_disparos[i].conjuntoTexto} · '
                        'confiança ${_disparos[i].confiancaTexto}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
