import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/entrada_audio.dart';
import 'entrada_audio_service.dart';
import '../core/texto_vivo.dart';

/// Escolha do microfone na tela de ativação.
///
/// “Automático” usa o acessório quando ele está conectado; escolher um tipo
/// fixa aquele microfone. Some a entrada escolhida, o automático assume — o
/// cartão mostra isso em vez de deixar o assistente surdo.
class EntradaAudioCard extends StatefulWidget {
  const EntradaAudioCard({
    super.key,
    this.gateway,
    this.estadoInicial,
    this.aoMudar,
  });

  /// Ponte com o Android; nula usa o canal do detector.
  final EntradaAudioGateway? gateway;

  /// Estado já carregado (teste); quando nulo, lê do Android.
  final MapaEntradaAudio? estadoInicial;

  /// Aviso para o chamador quando a escolha muda e é aplicada.
  final void Function(EntradaDeAudio? emUso)? aoMudar;

  @override
  State<EntradaAudioCard> createState() => _EntradaAudioCardState();
}

class _EntradaAudioCardState extends State<EntradaAudioCard> {
  late final EntradaAudioGateway _gateway =
      widget.gateway ?? EntradaAudioService();
  MapaEntradaAudio? _estado;
  bool _lido = false;
  bool _salvando = false;
  String _aviso = '';

  @override
  void initState() {
    super.initState();
    if (widget.estadoInicial != null) {
      _estado = widget.estadoInicial;
      _lido = true;
    } else {
      unawaited(_ler());
    }
  }

  Future<void> _ler() async {
    MapaEntradaAudio? lido;
    try {
      lido = await _gateway.ler();
    } catch (_) {
      lido = null;
    }
    if (!mounted) return;
    setState(() {
      _estado = lido;
      _lido = true;
      _aviso = lido == null
          ? 'O Android não informou as entradas de áudio neste aparelho.'
          : '';
    });
  }

  Future<void> _escolher(String tipo) async {
    if (_salvando) return;
    setState(() {
      _salvando = true;
      _aviso = '';
    });
    MapaEntradaAudio? novo;
    try {
      novo = await _gateway.escolher(tipo);
    } catch (_) {
      novo = null;
    }
    if (!mounted) return;
    setState(() {
      _salvando = false;
      if (novo == null) {
        _aviso = 'Não foi possível gravar a escolha no aparelho.';
        return;
      }
      _estado = novo;
      final emUso = novo.emUso;
      _aviso = emUso == null
          ? 'Nenhuma entrada de áudio foi informada; nada mudou.'
          : 'O detector voltou a ouvir pelo ${RoteadorDeEntrada.rotulo(emUso).toLowerCase()}.';
    });
    widget.aoMudar?.call(novo?.emUso);
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final estado = _estado;
    final disponiveis = estado?.disponiveis ?? const <EntradaDisponivel>[];
    final preferida = estado?.preferida ?? RoteadorDeEntrada.automatico;
    final opcoes = RoteadorDeEntrada.opcoes(disponiveis);

    return Container(
      key: const ValueKey('entrada-audio-card'),
      margin: const EdgeInsets.only(top: 10),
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
              Icon(Icons.mic_none_rounded, size: 18, color: cores.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(comPersona('De onde o JARVIS ouve'),
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Com fone ou Bluetooth conectado, o automático usa o acessório.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          if (!_lido)
            Text(
              'Lendo as entradas de áudio…',
              style: Theme.of(context).textTheme.bodySmall,
            )
          else ...[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  key: const ValueKey('entrada-audio-auto'),
                  label: const Text('Automático'),
                  selected: RoteadorDeEntrada.ehAutomatica(preferida),
                  onSelected: _salvando
                      ? null
                      : (_) => _escolher(RoteadorDeEntrada.automatico),
                ),
                for (final entrada in opcoes)
                  ChoiceChip(
                    key: ValueKey('entrada-audio-${entrada.name}'),
                    label: Text(RoteadorDeEntrada.rotulo(entrada)),
                    selected: !RoteadorDeEntrada.ehAutomatica(preferida) &&
                        RoteadorDeEntrada.porNome(preferida) == entrada,
                    onSelected: _salvando
                        ? null
                        : (_) => _escolher(RoteadorDeEntrada.nome(entrada)),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              RoteadorDeEntrada.resumo(
                  preferida: preferida, disponiveis: disponiveis),
              key: const ValueKey('entrada-audio-resumo'),
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: cores.onSurfaceVariant),
            ),
            if (disponiveis.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Sem lista de entradas: o sistema decide sozinho. '
                  'Nada foi trocado.',
                  key: const ValueKey('entrada-audio-vazio'),
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: cores.onSurfaceVariant),
                ),
              ),
          ],
          if (_aviso.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _aviso,
                key: const ValueKey('entrada-audio-aviso'),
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
