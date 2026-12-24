import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/registro_ativacao.dart';
import 'identificar_pessoas_store.dart';
import 'registro_ativacao_store.dart';

/// Cartão dos últimos disparos da palavra de ativação.
///
/// Mostra hora, palavra, conjunto armado e confiança — e diz "não informada"
/// quando o motor não manda nota. O botão de limpar apaga só o registro; não
/// mexe na escuta nem nas frases escolhidas.
class DisparosDaAtivacaoCard extends StatefulWidget {
  const DisparosDaAtivacaoCard({
    super.key,
    this.registro,
    this.identificarStore,
  });

  final RegistroDaAtivacao? registro;

  /// Fase 2 (2C): interruptor "identificar pessoas". Sem ele explícito, usa a
  /// preferência local `jarvis.pessoas.identificarVoz`.
  final IdentificarPessoasStore? identificarStore;

  @override
  State<DisparosDaAtivacaoCard> createState() => _DisparosDaAtivacaoCardState();
}

class _DisparosDaAtivacaoCardState extends State<DisparosDaAtivacaoCard> {
  late final RegistroDaAtivacao _registro =
      widget.registro ?? const RegistroDeAtivacaoStore();
  late final IdentificarPessoasStore _identificar =
      widget.identificarStore ?? const IdentificarPessoasStore();
  List<DisparoDaAtivacao> _disparos = const [];
  bool _carregado = false;
  bool _identificarLigado = true;

  @override
  void initState() {
    super.initState();
    unawaited(_carregar());
  }

  Future<void> _alternarIdentificar(bool ligado) async {
    setState(() => _identificarLigado = ligado);
    await _definir(ligado);
  }

  Future<void> _definir(bool ligado) async {
    await _identificar.definir(ligado);
  }

  Future<void> _carregar() async {
    final lista = await _registro.carregar();
    final ligado = await _identificar.carregar();
    if (!mounted) return;
    setState(() {
      _disparos = lista;
      _identificarLigado = ligado;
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

  /// "Quem falou" só aparece com o interruptor ligado e com nome no registro.
  String _mostrarQuemFalou(DisparoDaAtivacao disparo) {
    if (!_identificarLigado) return '';
    if (disparo.locutor.trim().isEmpty) return '';
    return ' · ${disparo.quemFalouTexto}';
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
          const SizedBox(height: 6),
          Material(
            color: Colors.transparent,
            child: SwitchListTile(
            key: const ValueKey('disparos-identificar-pessoas'),
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: _identificarLigado,
            onChanged: (valor) => unawaited(_alternarIdentificar(valor)),
            title: Text(
              'Identificar pessoas: ${_identificarLigado ? "ligado" : "desligado"}',
              style: const TextStyle(fontSize: 12.5),
            ),
            subtitle: const Text(
              'Mostra o locutor quando há voz cadastrada na ficha. Desligado, '
              'nenhum nome aparece.',
              style: TextStyle(fontSize: 10.5, height: 1.35),
            ),
          ),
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
                        'confiança ${_disparos[i].confiancaTexto}'
                        '${_mostrarQuemFalou(_disparos[i])}',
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
