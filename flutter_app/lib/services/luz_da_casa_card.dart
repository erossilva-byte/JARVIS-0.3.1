import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/luz_da_casa.dart';
import '../ui_common.dart';
import 'luz_da_casa_store.dart';
import '../core/texto_vivo.dart';

/// Escolha de “a luz”, na página do aparelho.
///
/// Sem escolha, a primeira vez que a pessoa pede “liga a luz” o JARVIS
/// pergunta; aqui dá para mudar depois. A lâmpada é Shelly por HTTP local — a
/// tela diz que Hue e Tuya não são suportados.
class LuzDaCasaCard extends StatefulWidget {
  const LuzDaCasaCard({super.key, this.store, this.aoMudar});

  final LuzDaCasaStore? store;
  final void Function(EscolhaDeLuz escolha)? aoMudar;

  @override
  State<LuzDaCasaCard> createState() => _LuzDaCasaCardState();
}

class _LuzDaCasaCardState extends State<LuzDaCasaCard> {
  late final LuzDaCasaStore _store = widget.store ?? LuzDaCasaStore();
  final campoHost = TextEditingController();

  EscolhaDeLuz _escolha = EscolhaDeLuz.perguntar;
  bool _lido = false;
  String _aviso = '';

  @override
  void initState() {
    super.initState();
    unawaited(_ler());
  }

  @override
  void dispose() {
    campoHost.dispose();
    super.dispose();
  }

  Future<void> _ler() async {
    final escolha = await _store.carregarEscolha();
    final host = await _store.carregarHost();
    if (!mounted) return;
    setState(() {
      _escolha = escolha;
      campoHost.text = host;
      _lido = true;
    });
    widget.aoMudar?.call(escolha);
  }

  Future<void> _escolher(EscolhaDeLuz escolha) async {
    final gravada = await _store.salvarEscolha(escolha);
    if (!mounted) return;
    setState(() {
      _escolha = gravada;
      _aviso = escolha == EscolhaDeLuz.perguntar
          ? comPersona('O JARVIS volta a perguntar na próxima vez.')
          : 'Escolha gravada: ${escolha.rotulo}.';
    });
    widget.aoMudar?.call(gravada);
  }

  Future<void> _salvarHost() async {
    final host = await _store.salvarHost(campoHost.text);
    if (!mounted) return;
    setState(() {
      campoHost.text = host;
      _aviso = host.isEmpty
          ? 'Endereço da lâmpada apagado.'
          : enderecoDaShelly(host, ligar: true) == null
              ? 'Endereço inválido: use o IP local da Shelly, como 192.168.0.50.'
              : 'Endereço da Shelly gravado: $host.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('luz-da-casa-card'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: panel.withValues(alpha: .55),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cyan.withValues(alpha: .18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.lightbulb_outline, size: 20, color: cyan),
              const SizedBox(width: 9),
              const Expanded(
                child: Text('Luz da casa',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            comPersona('Quando você diz “liga a luz”, o JARVIS usa esta escolha. Na ' 'primeira vez ele pergunta e memoriza; nada acende sozinho.'),
            style: TextStyle(fontSize: 10.5, color: muted, height: 1.4),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final escolha in EscolhaDeLuz.values)
                ChoiceChip(
                  key: ValueKey('luz-escolha-${escolha.chave}'),
                  label: Text(escolha.rotulo),
                  selected: _escolha == escolha,
                  onSelected: _lido ? (_) => _escolher(escolha) : null,
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('luz-host'),
            controller: campoHost,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'Endereço da Shelly (IP local)',
              hintText: '192.168.0.50',
              isDense: true,
            ),
          ),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Só lâmpada Shelly na rede local. Hue e Tuya não são '
                  'suportados; sem resposta da Shelly, nada é dado como aceso.',
                  style: TextStyle(fontSize: 9.5, color: muted, height: 1.35),
                ),
              ),
              TextButton(
                key: const ValueKey('luz-salvar-host'),
                onPressed: _lido ? _salvarHost : null,
                child: const Text('Salvar', style: TextStyle(fontSize: 10)),
              ),
            ],
          ),
          if (_aviso.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                _aviso,
                key: const ValueKey('luz-aviso'),
                style: const TextStyle(
                    fontSize: 10.5, color: Color(0xFF54D6A0), height: 1.4),
              ),
            ),
        ],
      ),
    );
  }
}
