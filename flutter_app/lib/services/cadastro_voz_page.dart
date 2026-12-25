import 'package:material_ui/material_ui.dart';

import '../core/cadastro_voz.dart';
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
  final List<PerfilVoz> _perfis = [];
  PerfilVoz? _emCadastro;
  int _amostraAtual = 0;
  bool _carregando = true;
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
    final novo = PerfilVoz(id: DateTime.now().millisecondsSinceEpoch.toString(),
        nome: 'Minha voz');
    setState(() {
      _emCadastro = novo;
      _amostraAtual = 0;
    });
  }

  void _gravarAmostra() {
    if (_emCadastro == null) return;
    if (_amostraAtual >= _frasesGuiadas.length) return;
    final frase = _frasesGuiadas[_amostraAtual];
    setState(() {
      _emCadastro = adicionarAmostra(_emCadastro!, frase);
      _amostraAtual++;
    });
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
              'Amostra ${_amostraAtual + 1} de ${_frasesGuiadas.length}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            if (_amostraAtual < _frasesGuiadas.length)
              Text('Diga: "${_frasesGuiadas[_amostraAtual]}"',
                  style: const TextStyle(fontSize: 15)),
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const ValueKey('cadastro-voz-gravar'),
              onPressed: _gravarAmostra,
              icon: const Icon(Icons.fiber_manual_record_rounded),
              label: const Text('Gravar amostra'),
            ),
            const SizedBox(height: 8),
            Text(mensagemProgressoCadastro(_emCadastro!),
                style: TextStyle(color: muted, fontSize: 11)),
            const SizedBox(height: 12),
            FilledButton(
              key: const ValueKey('cadastro-voz-concluir'),
              onPressed: _concluir,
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