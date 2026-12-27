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
  final TextEditingController _nome = TextEditingController();
  final List<PerfilVoz> _perfis = [];
  PerfilVoz? _emCadastro;
  bool _reforcando = false;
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
    _nome.dispose();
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
    final nome = _nome.text.trim().isEmpty ? 'Minha voz' : _nome.text.trim();
    final existente = perfilVozPorNome(_perfis, nome);
    if (existente != null) {
      // Mesmo nome: complementa o perfil existente em vez de criar outro.
      setState(() {
        _emCadastro = existente;
        _reforcando = true;
        _amostraAtual = 0;
        _erro = 'Já existe o perfil “${existente.nome}”. As novas amostras serão adicionadas a ele.';
      });
      return;
    }
    if (_perfis.length >= maximoPerfisVoz) {
      setState(() => _erro =
          'Limite de $maximoPerfisVoz perfis de voz. Apague algum antes de criar outro.');
      return;
    }
    final novo = PerfilVoz(
        id: DateTime.now().millisecondsSinceEpoch.toString(), nome: nome);
    setState(() {
      _emCadastro = novo;
      _reforcando = false;
      _amostraAtual = 0;
      _erro = null;
    });
  }

  void _iniciarReforco(PerfilVoz perfil) {
    if (_gravando) return;
    setState(() {
      _emCadastro = perfil;
      _reforcando = true;
      _amostraAtual = 0;
      _erro = null;
      _nome.text = perfil.nome;
    });
  }

  void _cancelarCadastro() {
    setState(() {
      _emCadastro = null;
      _reforcando = false;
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

      final atualizado = adicionarAmostraVetor(_emCadastro!, vetor);
      if (atualizado.vetores.length == _emCadastro!.vetores.length) {
        setState(() {
          _gravando = false;
          _erro = 'Limite de $maximoAmostrasCadastroVoz amostras por perfil. '
              'Apague o perfil ou use outro nome para uma voz nova.';
        });
        return;
      }
      setState(() {
        _emCadastro = atualizado;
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
    if (!cadastroVozValido(concluido)) {
      setState(() => _erro =
          'Grave pelo menos $minimoAmostrasCadastroVoz amostras de boa qualidade.');
      return;
    }
    // A voz nova não pode ficar parecida com o perfil de outra pessoa: isso
    // confundiria a identificação. Avisa e não salva sem o usuário decidir.
    final conflito = diagnosticarCadastroPerfilVoz(
      _perfis,
      concluido.vetor ?? const <double>[],
      ignorarId: concluido.id,
    );
    final estado = conflito['estado']?.toString() ?? 'livre';
    if (estado == 'compativel' || estado == 'ambiguo' || estado == 'parecido') {
      final nomes = (conflito['conflitos'] as List? ?? const [])
          .map((c) => (c as Map)['nome']?.toString() ?? '?')
          .where((n) => n.isNotEmpty && n != '?')
          .join(', ');
      setState(() {
        _erro = 'A voz gravada ficou parecida com o perfil de '
            '${nomes.isEmpty ? 'outra pessoa' : nomes}. Se for a mesma pessoa, '
            'toque em + no perfil dela para adicionar amostras; se for outra, '
            'grave de novo em local mais silencioso.';
      });
      return;
    }
    final existente = perfilVozPorId(_perfis, concluido.id);
    setState(() {
      if (existente == null) {
        _perfis.add(concluido);
      } else {
        final i = _perfis.indexWhere((p) => p.id == concluido.id);
        _perfis[i] = concluido;
      }
      _emCadastro = null;
      _reforcando = false;
      _amostraAtual = 0;
      _erro = null;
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
            TextField(
              key: const ValueKey('cadastro-voz-nome'),
              controller: _nome,
              maxLength: 40,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nome da pessoa ou do perfil de voz',
                hintText: 'Ex.: Minha voz, Ana, João',
                helperText: 'Use um nome diferente para cada pessoa. O mesmo nome adiciona amostras ao perfil existente.',
                helperMaxLines: 2,
                border: OutlineInputBorder(),
              ),
            ),
            FilledButton.icon(
              key: const ValueKey('cadastro-voz-iniciar'),
              onPressed: _iniciarCadastro,
              icon: const Icon(Icons.mic_rounded),
              label: const Text('Novo perfil de voz'),
            ),
          ] else ...[
            Text(
              '${_reforcando ? 'Adicionando amostras a “${_emCadastro!.nome}” — ' : ''}'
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
              child: Text(_reforcando ? 'Concluir amostras' : 'Concluir cadastro'),
            ),
            const SizedBox(height: 8),
            TextButton(
              key: const ValueKey('cadastro-voz-cancelar'),
              onPressed: _gravando ? null : _cancelarCadastro,
              child: const Text('Cancelar'),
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
              subtitle: Text(
                  '${p.totalAmostras} amostras${p.ativo ? ' · ativo' : ''}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (p.ativo)
                    const Icon(Icons.check_circle, color: Colors.green),
                  IconButton(
                    tooltip: 'Adicionar amostras a este perfil',
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: _gravando ? null : () => _iniciarReforco(p),
                  ),
                  if (!p.ativo)
                    TextButton(
                      onPressed: _gravando ? null : () => _ativar(p.id),
                      child: const Text('Ativar'),
                    ),
                  IconButton(
                    tooltip: 'Apagar perfil',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: _gravando ? null : () => _remover(p.id),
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
