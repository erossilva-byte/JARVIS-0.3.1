import 'package:material_ui/material_ui.dart';

import '../core/modelos_locais.dart';
import '../ui_common.dart';
import 'modelos_locais_service.dart';

class ModelosLocaisPage extends StatefulWidget {
  const ModelosLocaisPage({super.key, this.servico});

  final ModelosLocaisService? servico;

  @override
  State<ModelosLocaisPage> createState() => _ModelosLocaisPageState();
}

class _ModelosLocaisPageState extends State<ModelosLocaisPage> {
  late final ModelosLocaisService _servico =
      widget.servico ?? ModelosLocaisService();

  List<ModeloLocal> _modelos = const [];
  bool _ocupado = false;
  String _status = '';
  final _caminhoImportar = TextEditingController();
  final _urlDownload = TextEditingController();
  final _nomeDownload = TextEditingController();
  final _promptTeste = TextEditingController(text: promptTesteModeloLocal);
  String? _resultadoTeste;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _caminhoImportar.dispose();
    _urlDownload.dispose();
    _nomeDownload.dispose();
    _promptTeste.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    setState(() => _ocupado = true);
    try {
      final lista = await _servico.listar();
      if (!mounted) return;
      setState(() {
        _modelos = lista;
        _ocupado = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        _status = 'Erro ao listar: $e';
      });
    }
  }

  Future<void> _importar() async {
    setState(() {
      _ocupado = true;
      _status = '';
    });
    try {
      final m = await _servico.importar(_caminhoImportar.text.trim());
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        _status = 'Modelo “${m.nome}” importado (${m.tamanhoLegivel}).';
      });
      _caminhoImportar.clear();
      await _carregar();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        _status = e.toString().replaceFirst('Bad state: ', '');
      });
    }
  }

  Future<void> _baixar() async {
    setState(() {
      _ocupado = true;
      _status = '';
    });
    try {
      final m = await _servico.baixar(
        url: _urlDownload.text.trim(),
        nome: _nomeDownload.text.trim().isEmpty ? null : _nomeDownload.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        _status = 'Modelo “${m.nome}” baixado (${m.tamanhoLegivel}).';
      });
      _urlDownload.clear();
      _nomeDownload.clear();
      await _carregar();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        _status = e.toString().replaceFirst('Bad state: ', '');
      });
    }
  }

  Future<void> _apagar(ModeloLocal m) async {
    setState(() {
      _ocupado = true;
      _status = '';
    });
    try {
      await _servico.apagar(m.id);
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        _status = 'Modelo “${m.nome}” apagado.';
      });
      await _carregar();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        _status = e.toString().replaceFirst('Bad state: ', '');
      });
    }
  }

  Future<void> _testar() async {
    if (_modelos.isEmpty) {
      setState(() => _status = 'Importe ou baixe um modelo antes de testar.');
      return;
    }
    setState(() {
      _ocupado = true;
      _resultadoTeste = null;
      _status = '';
    });
    try {
      final r = await _servico.gerar(prompt: _promptTeste.text.trim());
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        _resultadoTeste = r;
        _status = 'Inferência concluída.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        _status = 'Falha na inferência: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Modelos locais')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Modelos GGUF rodam no aparelho, sem internet e sem provedor. '
            'Importe um arquivo .gguf do aparelho ou baixe de uma URL. A '
            'inferência exige suporte nativo (llama.cpp) e pode não funcionar '
            'em todos os aparelhos.',
            style: TextStyle(fontSize: 11.5, color: muted, height: 1.45),
          ),
          const SizedBox(height: 16),
          const Eyebrow('MODELOS INSTALADOS'),
          const SizedBox(height: 8),
          if (_ocupado && _modelos.isEmpty)
            const Center(child: CircularProgressIndicator())
          else if (_modelos.isEmpty)
            Text('Nenhum modelo instalado.',
                style: TextStyle(color: muted, fontSize: 11.5))
          else
            for (final m in _modelos)
              ListTile(
                title: Text(m.nome, style: const TextStyle(fontSize: 12)),
                subtitle: Text('${m.tamanhoLegivel} · ${m.id}',
                    style: TextStyle(color: muted, fontSize: 10.5)),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: _ocupado ? null : () => _apagar(m),
                ),
              ),
          const SizedBox(height: 16),
          const Eyebrow('IMPORTAR ARQUIVO'),
          const SizedBox(height: 8),
          TextField(
            controller: _caminhoImportar,
            decoration: const InputDecoration(
              labelText: 'Caminho do arquivo .gguf',
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _ocupado ? null : _importar,
            child: const Text('Importar'),
          ),
          const SizedBox(height: 16),
          const Eyebrow('BAIXAR DE URL'),
          const SizedBox(height: 8),
          TextField(
            controller: _urlDownload,
            decoration: const InputDecoration(labelText: 'URL do modelo .gguf'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _nomeDownload,
            decoration: const InputDecoration(
                labelText: 'Nome (opcional)'),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _ocupado ? null : _baixar,
            child: const Text('Baixar'),
          ),
          const SizedBox(height: 16),
          const Eyebrow('TESTAR INFERÊNCIA'),
          const SizedBox(height: 8),
          TextField(
            controller: _promptTeste,
            decoration: const InputDecoration(labelText: 'Prompt de teste'),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _ocupado ? null : _testar,
            child: const Text('Gerar resposta'),
          ),
          if (_resultadoTeste != null) ...[
            const SizedBox(height: 8),
            SelectableText(_resultadoTeste!,
                style: const TextStyle(fontSize: 11.5, height: 1.45)),
          ],
          if (_status.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(_status, style: const TextStyle(fontSize: 11.5)),
          ],
        ],
      ),
    );
  }
}