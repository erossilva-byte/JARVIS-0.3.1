import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart';

import '../core/cadastro_voz.dart';
import '../core/voz_motor.dart';
import './cadastro_voz_service.dart';
import '../ui_common.dart';

/// Tela de cadastro de voz do usuário.
class CadastroVozPage extends StatefulWidget {
  const CadastroVozPage({super.key});

  @override
  State<CadastroVozPage> createState() => _CadastroVozPageState();
}

class _CadastroVozPageState extends State<CadastroVozPage> {
  final CadastroVozService _servico = CadastroVozService();
  final AudioRecorder _gravador = AudioRecorder();
  final List<PerfilVoz> _perfis = [];
  PerfilVoz? _emCadastro;
  int _amostraAtual = 0;
  bool _carregando = true;
  bool _gravando = false;
  String? _erro;
  final List<String> _frasesGuiadas = const [
    'Olá JARVIS, bom dia',
    'Como está o tempo hoje',
    'Ligar a luz da sala',
    'Qual é a minha agenda',
    'Obrigado, até mais',
  ];

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _gravador.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    final perfis = await _servico.carregar();
    if (!mounted) return;
    setState(() {
      _perfis..clear()..addAll(perfis);
      _carregando = false;
    });
  }

  Future<void> _salvar() async {
    await _servico.salvar(_perfis);
  }

  void _iniciarCadastro() {
    final novo = PerfilVoz(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        nome: 'Minha voz');
    setState(() {
      _emCadastro = novo;
      _amostraAtual = 0;
      _erro = null;
    });
  }

  Future<void> _gravarAmostra() async {
    if (_emCadastro == null) return;
    if (_amostraAtual >= _frasesGuiadas.length) return;
    if (_gravando) return;

    final temPermissao = await _gravador.hasPermission();
    if (!temPermissao) {
      setState(() => _erro = 'Permissão de microfone negada.');
      return;
    }

    setState(() {
      _gravando = true;
      _erro = null;
    });

    final chunks = <int>[];
    StreamSubscription<Uint8List>? sub;
    try {
      final stream = await _gravador.startStream(const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
      ));
      sub = stream.listen((data) => chunks.addAll(data));
      // Grava por 4 segundos ou até o usuário parar; aqui usamos duração fixa.
      await Future.delayed(const Duration(seconds: 4));
      await _gravador.stop();
      await sub.cancel();

      final bytes = Uint8List.fromList(chunks);
      final samples = _pcm16ParaDouble(bytes);
      final analise = analisarVoz(samples, 16000);
      final qualidade = analise['qualidade'] as Map<String, dynamic>;
      if (qualidade['ok'] != true) {
        setState(() {
          _gravando = false;
          _erro = (qualidade['problemas'] as List?)?.join(' ') ??
              'Qualidade insuficiente.';
        });
        return;
      }
      final vetor = (analise['v'] as List).cast<double>();

      setState(() {
        _emCadastro = adicionarAmostraVetor(_emCadastro!, vetor);
        _amostraAtual++;
        _gravando = false;
      });
    } catch (e) {
      await _gravador.stop();
      await sub?.cancel();
      setState(() {
        _gravando = false;
        _erro = 'Falha ao gravar: $e';
      });
    }
  }

  List<double> _pcm16ParaDouble(Uint8List bytes) {
    final out = <double>[];
    final bd = ByteData.sublistView(bytes);
    for (var i = 0; i + 1 < bytes.length; i += 2) {
      final v = bd.getInt16(i, Endian.little);
      out.add(v / 32768.0);
    }
    return out;
  }

  void _concluir() {
    if (_emCadastro == null) return;
    final concluido = concluirCadastro(_emCadastro!);
    if (!cadastroVozValido(concluido)) return;
    setState(() {
      _perfis.add(concluido);
      _emCadastro = null;
      _amostraAtual = 0;
    });
    _salvar();
  }

  void _ativar(String id) {
    setState(() {
      final nova = ativarPerfilVoz(_perfis, id);
      _perfis
        ..clear()
        ..addAll(nova);
    });
    _salvar();
  }

  void _remover(String id) {
    setState(() {
      final nova = removerPerfilVoz(_perfis, id);
      _perfis
        ..clear()
        ..addAll(nova);
    });
    _salvar();
  }

  @override
  Widget build(BuildContext context) {
    final perfilAtivo = perfilVozAtivo(_perfis);
    if (_carregando) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Cadastro de voz')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(resumoCadastroVoz(_perfis),
              style: const TextStyle(fontSize: 13, height: 1.5)),
          const SizedBox(height: 16),
          if (_emCadastro == null) ...[
            FilledButton.icon(
              key: const ValueKey('cadastro-voz-iniciar'),
              onPressed: _iniciarCadastro,
              icon: const Icon(Icons.mic_rounded),
              label: const Text('Iniciar cadastro de voz'),
            ),
          ] else ...[
            Text(
              'Passo ${_amostraAtual + 1} de ${_frasesGuiadas.length}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: _amostraAtual / _frasesGuiadas.length,
            ),
            const SizedBox(height: 10),
            if (_amostraAtual < _frasesGuiadas.length) ...[
              Text('Diga em voz alta:',
                  style: TextStyle(color: muted, fontSize: 11)),
              const SizedBox(height: 4),
              Text('“${_frasesGuiadas[_amostraAtual]}”',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
            ] else ...[
              const Text('Todas as amostras foram gravadas.',
                  style: TextStyle(fontWeight: FontWeight.w500)),
            ],
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const ValueKey('cadastro-voz-gravar'),
              onPressed: (_gravando || _amostraAtual >= _frasesGuiadas.length)
                  ? null
                  : _gravarAmostra,
              icon: Icon(_gravando
                  ? Icons.fiber_manual_record_rounded
                  : Icons.mic_rounded),
              label: Text(_gravando ? 'Gravando...' : 'Gravar amostra'),
            ),
            const SizedBox(height: 8),
            Text(mensagemProgressoCadastro(_emCadastro!),
                style: TextStyle(color: muted, fontSize: 11)),
            if (_erro != null) ...[
              const SizedBox(height: 8),
              Text(_erro!, style: const TextStyle(color: Colors.red, fontSize: 11)),
            ],
            const SizedBox(height: 12),
            FilledButton(
              key: const ValueKey('cadastro-voz-concluir'),
              onPressed: (_amostraAtual >= _frasesGuiadas.length) ? _concluir : null,
              child: const Text('Concluir cadastro'),
            ),
          ],
          const SizedBox(height: 24),
          const Text('Perfis cadastrados',
              style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          if (_perfis.isEmpty)
            Text(mensagemSemPerfilVoz(),
                style: TextStyle(color: muted, fontSize: 11)),
          for (final p in _perfis)
            ListTile(
              title: Text(p.nome),
              subtitle: Text('${p.totalAmostras} amostras'),
              trailing: p.ativo
                  ? const Icon(Icons.check_circle, color: Colors.green)
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed: () => _ativar(p.id),
                          child: const Text('Ativar'),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _remover(p.id),
                        ),
                      ],
                    ),
            ),
          if (perfilAtivo != null) ...[
            const SizedBox(height: 8),
            Text('Perfil ativo: ${perfilAtivo.nome}',
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ],
      ),
    );
  }
}
