import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/locutor.dart';
import 'locutor_service.dart';

/// Tela "Minha voz" — Fase 2, bloco 2B.
///
/// Consentimento explícito, cadastro em 3 frases com indicação de qualidade,
/// teste falado, limiar configurável e "Esquecer minha voz". O reconhecimento
/// é uma comparação por margem, não autenticação; em dúvida o JARVIS não
/// acorda. O vetor fica cifrado no aparelho e não entra em backup.
class MinhaVozPage extends StatefulWidget {
  const MinhaVozPage({super.key, this.gateway});

  final LocutorGateway? gateway;

  @override
  State<MinhaVozPage> createState() => _MinhaVozPageState();
}

class _MinhaVozPageState extends State<MinhaVozPage> {
  late final LocutorGateway _gateway = widget.gateway ?? LocutorService();

  LocutorEstado? _estado;
  bool _consentiu = false;
  bool _ocupado = false;
  String _mensagem = '';
  String _qualidade = '';
  TesteDeLocutor? _teste;
  double? _limiarLocal;

  @override
  void initState() {
    super.initState();
    unawaited(_ler());
  }

  Future<void> _ler() async {
    final estado = await _gateway.ler();
    if (!mounted) return;
    setState(() {
      _estado = estado;
      _limiarLocal = null;
    });
  }

  void _avisar(String texto) {
    if (!mounted) return;
    setState(() => _mensagem = texto);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(texto)));
  }

  Future<void> _alternarLigado(bool ligado) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    final estado = await _gateway.definirLigado(ligado);
    if (!mounted) return;
    setState(() {
      _estado = estado;
      _ocupado = false;
    });
  }

  Future<void> _capturarFrase() async {
    if (_ocupado || !_consentiu) return;
    final atual = _estado;
    if (atual == null || !atual.disponivel) return;
    setState(() {
      _ocupado = true;
      _qualidade = '';
    });
    final captura = await _gateway.capturarFrase();
    if (!mounted) return;
    if (!captura.ok) {
      setState(() {
        _ocupado = false;
        _qualidade = '';
      });
      _avisar(captura.motivo.isEmpty
          ? 'Não ouvi sua voz. Tente de novo.'
          : captura.motivo);
      return;
    }
    final qualidade =
        'Frase ${captura.frases} de ${atual.frasesCadastro} · '
        'RMS ${captura.rms.toStringAsFixed(3)} · '
        '${(captura.duracaoMs / 1000).toStringAsFixed(1)} s';
    if (captura.frases < atual.frasesCadastro) {
      setState(() {
        _ocupado = false;
        _qualidade = qualidade;
      });
      return;
    }
    // Terceira frase válida: salva o perfil de uma vez.
    final estado = await _gateway.cadastrar();
    if (!mounted) return;
    setState(() {
      _estado = estado;
      _ocupado = false;
      _qualidade = qualidade;
      _teste = null;
    });
    _avisar(estado.temPerfil
        ? 'Voz cadastrada no aparelho. O vetor fica cifrado.'
        : (estado.motivo.isEmpty
            ? 'Não foi possível cadastrar a voz.'
            : estado.motivo));
  }

  Future<void> _cancelarCadastro() async {
    await _gateway.cancelarCadastro();
    if (!mounted) return;
    setState(() => _qualidade = '');
    await _ler();
  }

  Future<void> _testar() async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    final teste = await _gateway.testar();
    if (!mounted) return;
    setState(() {
      _ocupado = false;
      _teste = teste;
      _estado = teste.estado;
    });
  }

  Future<void> _gravarLimiar(double valor) async {
    final seguro = RegraLocutor.seguroLimiar(valor);
    setState(() => _ocupado = true);
    final estado = await _gateway.definirLimiar(seguro);
    if (!mounted) return;
    setState(() {
      _ocupado = false;
      _estado = estado;
      _limiarLocal = null;
    });
  }

  Future<void> _esquecer() async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    final estado = await _gateway.esquecer();
    if (!mounted) return;
    setState(() {
      _ocupado = false;
      _estado = estado.copiarCom(temPerfil: false);
      _teste = null;
      _qualidade = '';
    });
    _avisar(RegraLocutor.textoEsquecer);
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final estado = _estado;
    final ligado = estado?.ligado ?? false;
    final disponivel = estado?.disponivel ?? false;
    final temPerfil = estado?.temPerfil ?? false;
    final limiar = _limiarLocal ??
        estado?.limiar ??
        RegraLocutor.limiarPadrao;
    final passo = estado?.frasesCadastro ?? RegraLocutor.frasesCadastro;

    return Scaffold(
      appBar: AppBar(title: const Text('Minha voz')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Container(
            key: const ValueKey('minha-voz-cabecalho'),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: cores.surfaceContainerHighest.withValues(alpha: .35),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.graphic_eq_rounded, color: cores.primary),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text('Reconhecimento de locutor local',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    Switch(
                      key: const ValueKey('minha-voz-ligar'),
                      value: ligado,
                      onChanged: (_ocupado || !disponivel)
                          ? null
                          : (valor) => unawaited(_alternarLigado(valor)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  RegraLocutor.avisoNaoAutenticacao,
                  key: const ValueKey('minha-voz-aviso'),
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: cores.onSurfaceVariant, height: 1.45),
                ),
                const SizedBox(height: 8),
                Text(
                  estado == null
                      ? 'Lendo o estado do locutor no aparelho…'
                      : RegraLocutor.textoEstado(
                          disponivel: estado.disponivel,
                          temPerfil: estado.temPerfil,
                          ligado: estado.ligado,
                          motivo: estado.motivo,
                        ),
                  key: const ValueKey('minha-voz-estado'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (temPerfil)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Minha voz cadastrada no aparelho.',
                      key: const ValueKey('minha-voz-perfil'),
                      style: TextStyle(
                          color: cores.primary, fontWeight: FontWeight.w600),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cores.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Consentimento e cadastro',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                CheckboxListTile(
                  key: const ValueKey('minha-voz-consentimento'),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _consentiu,
                  onChanged: _ocupado
                      ? null
                      : (valor) =>
                          setState(() => _consentiu = valor ?? false),
                  title: Text(
                    RegraLocutor.consentimento,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                Text(
                  'O cadastro pede $passo frases curtas, cada uma com cerca de '
                  '${(RegraLocutor.duracaoFraseMs / 1000).toStringAsFixed(1)} s. '
                  'O vetor é guardado cifrado no aparelho; o áudio não fica em '
                  'disco.',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: cores.onSurfaceVariant, height: 1.45),
                ),
                if (_qualidade.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(_qualidade,
                      key: const ValueKey('minha-voz-qualidade'),
                      style: Theme.of(context).textTheme.bodySmall),
                ],
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  FilledButton.icon(
                    key: const ValueKey('minha-voz-cadastrar'),
                    onPressed: (_consentiu && disponivel && !_ocupado)
                        ? _capturarFrase
                        : null,
                    icon: const Icon(Icons.mic_rounded, size: 18),
                    label: Text(temPerfil
                        ? 'Gravar minhas frases outra vez'
                        : 'Gravar frases (3)'),
                  ),
                  if (_qualidade.isNotEmpty || _consentiu)
                    OutlinedButton(
                      key: const ValueKey('minha-voz-cancelar'),
                      onPressed: _ocupado ? null : _cancelarCadastro,
                      child: const Text('Cancelar cadastro'),
                    ),
                ]),
                const SizedBox(height: 8),
                Text(
                  'O JARVIS continua ouvindo com o modelo KWS em inglês; o '
                  'locutor não troca o idioma nem promete acerto total.',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: cores.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cores.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Teste e limiar',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(
                  'Fale agora: “Jarvis”. O teste compara a sua voz com o perfil '
                  'guardado e mostra a similaridade.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: Text(
                      'Limiar: ${limiar.toStringAsFixed(2)} '
                      '(margem ±${RegraLocutor.margemMinima.toStringAsFixed(2)})',
                      key: const ValueKey('minha-voz-limiar-valor'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  OutlinedButton.icon(
                    key: const ValueKey('minha-voz-testar'),
                    onPressed: (temPerfil && ligado && !_ocupado)
                        ? _testar
                        : null,
                    icon: const Icon(Icons.hearing_rounded, size: 18),
                    label: const Text('Testar'),
                  ),
                ]),
                Slider(
                  key: const ValueKey('minha-voz-limiar'),
                  value: limiar,
                  min: estado?.limiarMinimo ?? RegraLocutor.limiarMinimo,
                  max: estado?.limiarMaximo ?? RegraLocutor.limiarMaximo,
                  divisions: (((estado?.limiarMaximo ??
                              RegraLocutor.limiarMaximo) -
                          (estado?.limiarMinimo ?? RegraLocutor.limiarMinimo)) /
                          RegraLocutor.passoLimiar)
                      .round(),
                  label: limiar.toStringAsFixed(2),
                  onChanged: _ocupado
                      ? null
                      : (valor) =>
                          setState(() => _limiarLocal = valor),
                  onChangeEnd: (valor) => unawaited(_gravarLimiar(valor)),
                ),
                Text(
                  'Mais limiar = mais exigente. Abaixo do limiar menos a margem '
                  'o resultado é “diferente”; dentro da margem é inconclusivo — '
                  'e o JARVIS não acorda.',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: cores.onSurfaceVariant, height: 1.45),
                ),
                if (_teste != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    RegraLocutor.descricaoResultado(
                      _teste!.resultado,
                      similaridade: _teste!.similaridade,
                      limiar: estado?.limiar ?? RegraLocutor.limiarPadrao,
                    ),
                    key: const ValueKey('minha-voz-resultado'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (_teste!.motivo.isNotEmpty)
                    Text(
                      _teste!.motivo,
                      style: TextStyle(color: cores.error, fontSize: 12),
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            key: const ValueKey('minha-voz-esquecer'),
            onPressed: (temPerfil && !_ocupado && estado != null)
                ? () => unawaited(_esquecer())
                : null,
            icon: const Icon(Icons.delete_forever_rounded, size: 18),
            label: const Text('Esquecer minha voz'),
          ),
          const SizedBox(height: 8),
          Text(
            RegraLocutor.textoEsquecer,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: cores.onSurfaceVariant),
          ),
          if (_mensagem.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              _mensagem,
              key: const ValueKey('minha-voz-mensagem'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}
