import 'package:material_ui/material_ui.dart';

import '../ui_common.dart';
import 'casa_inteligente_service.dart';

/// Configuração da casa inteligente (Home Assistant e ESP32).
class CasaInteligentePage extends StatefulWidget {
  const CasaInteligentePage({super.key, this.servico});

  final CasaInteligenteService? servico;

  @override
  State<CasaInteligentePage> createState() => _CasaInteligentePageState();
}

class _CasaInteligentePageState extends State<CasaInteligentePage> {
  late final CasaInteligenteService _servico =
      widget.servico ?? CasaInteligenteService();

  final _url = TextEditingController();
  final _token = TextEditingController();
  final _esp32 = TextEditingController();
  String _status = '';
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    final cfg = await _servico.carregarConfig();
    if (!mounted) return;
    setState(() {
      _url.text = cfg.url;
      _token.text = cfg.token;
      _esp32.text = cfg.dispositivoEsp32;
    });
  }

  Future<void> _salvar() async {
    setState(() {
      _ocupado = true;
      _status = '';
    });
    final ok = await _servico.salvarConfig(ConfiguracaoCasaInteligente(
      url: _url.text.trim(),
      token: _token.text.trim(),
      dispositivoEsp32: _esp32.text.trim(),
    ));
    if (!mounted) return;
    setState(() {
      _ocupado = false;
      _status = ok ? 'Configuração salva.' : 'Não foi possível salvar.';
    });
  }

  Future<void> _testar() async {
    setState(() {
      _ocupado = true;
      _status = '';
    });
    final r = await _servico.status();
    if (!mounted) return;
    setState(() {
      _ocupado = false;
      _status = r.mensagem;
    });
  }

  @override
  void dispose() {
    _url.dispose();
    _token.dispose();
    _esp32.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Casa inteligente')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Configure o Home Assistant (URL e token de longa duração) ou o IP '
            'de um ESP32. Depois, peça por voz: “liga a luz da sala”, '
            '“desliga a TV”, “status da casa”, “listar dispositivos”.',
            style: TextStyle(fontSize: 11.5, color: muted, height: 1.45),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _url,
            decoration: const InputDecoration(
              labelText: 'URL do Home Assistant',
              hintText: 'http://192.168.1.10:8123',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _token,
            decoration: const InputDecoration(
              labelText: 'Token de acesso (long-lived)',
            ),
            obscureText: true,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _esp32,
            decoration: const InputDecoration(
              labelText: 'IP do ESP32 (opcional)',
              hintText: '192.168.1.50',
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              FilledButton(
                onPressed: _ocupado ? null : _salvar,
                child: const Text('Salvar'),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: _ocupado ? null : _testar,
                child: const Text('Testar conexão'),
              ),
            ],
          ),
          if (_status.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(_status, style: const TextStyle(fontSize: 11.5)),
          ],
        ],
      ),
    );
  }
}