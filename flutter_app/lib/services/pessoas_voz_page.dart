import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/locutor.dart';
import 'pessoas_voz_service.dart';

/// Voz opcional de uma pessoa — Fase 2, bloco 2C.
///
/// Cadastra 3 frases com consentimento explícito e permite remover a voz.
/// O vetor fica cifrado no aparelho (lado Kotlin), fora do JSON das fichas e
/// do backup. Quando há voz cadastrada e "identificar pessoas" está ligado, o
/// cartão de disparos mostra o nome de quem falou; em dúvida, "desconhecida".
class VozDaPessoaPage extends StatefulWidget {
  const VozDaPessoaPage({
    super.key,
    required this.pessoaId,
    required this.nome,
    this.gateway,
  });

  final String pessoaId;
  final String nome;
  final PessoasVozGateway? gateway;

  @override
  State<VozDaPessoaPage> createState() => _VozDaPessoaPageState();
}

class _VozDaPessoaPageState extends State<VozDaPessoaPage> {
  late final PessoasVozGateway _gateway = widget.gateway ?? PessoasVozService();

  EstadoVozDasPessoas? _estado;
  bool _consentiu = false;
  bool _ocupado = false;
  String _qualidade = '';
  String _mensagem = '';

  @override
  void initState() {
    super.initState();
    unawaited(_ler());
  }

  Future<void> _ler() async {
    final estado = await _gateway.ler();
    if (!mounted) return;
    setState(() => _estado = estado);
  }

  void _avisar(String texto) {
    if (!mounted) return;
    setState(() => _mensagem = texto);
  }

  Future<void> _capturarFrase() async {
    if (_ocupado || !_consentiu) return;
    final estado = _estado;
    if (estado == null || !estado.disponivel) return;
    setState(() {
      _ocupado = true;
      _qualidade = '';
      _mensagem = '';
    });
    final captura = await _gateway.capturarFrase();
    if (!mounted) return;
    if (!captura.ok) {
      setState(() {
        _ocupado = false;
        _qualidade = '';
      });
      _avisar(captura.motivo.isEmpty
          ? 'Não ouvi a voz. Tente de novo.'
          : captura.motivo);
      return;
    }
    final qualidade = 'Frase ${captura.frases} de ${estado.frasesCadastro} · '
        'RMS ${captura.rms.toStringAsFixed(3)} · '
        '${(captura.duracaoMs / 1000).toStringAsFixed(1)} s';
    if (captura.frases < estado.frasesCadastro) {
      setState(() {
        _ocupado = false;
        _qualidade = qualidade;
      });
      return;
    }
    final resultado = await _gateway.cadastrar(widget.pessoaId);
    if (!mounted) return;
    setState(() {
      _ocupado = false;
      _qualidade = qualidade;
      _estado = resultado.estado ?? _estado;
    });
    _avisar(resultado.ok
        ? 'Voz de ${widget.nome} cadastrada no aparelho. O vetor fica cifrado.'
        : (resultado.motivo.isEmpty
            ? 'Não foi possível cadastrar a voz.'
            : resultado.motivo));
  }

  Future<void> _remover() async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    final resultado = await _gateway.remover(widget.pessoaId);
    if (!mounted) return;
    setState(() {
      _ocupado = false;
      _estado = resultado.estado ?? _estado;
      _qualidade = '';
    });
    _avisar(resultado.ok
        ? 'Voz de ${widget.nome} removida do aparelho.'
        : (resultado.motivo.isEmpty
            ? 'Não foi possível remover a voz.'
            : resultado.motivo));
  }

  Future<void> _cancelar() async {
    await _gateway.cancelarCadastro();
    if (!mounted) return;
    setState(() => _qualidade = '');
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final estado = _estado;
    final disponivel = estado?.disponivel ?? false;
    final temVoz = estado?.temVoz(widget.pessoaId) ?? false;
    final passo = estado?.frasesCadastro ?? RegraLocutor.frasesCadastro;

    return Scaffold(
      appBar: AppBar(title: Text('Voz de ${widget.nome}')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Container(
            key: const ValueKey('pessoa-voz-cabecalho'),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: cores.surfaceContainerHighest.withValues(alpha: .35),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Voz opcional desta pessoa',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text(
                  RegraLocutor.avisoNaoAutenticacao,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: cores.onSurfaceVariant, height: 1.45),
                ),
                const SizedBox(height: 8),
                Text(
                  estado == null
                      ? 'Lendo o estado da voz no aparelho…'
                      : disponivel
                          ? (temVoz
                              ? 'Voz cadastrada no aparelho, cifrada e fora do backup.'
                              : 'Nenhuma voz cadastrada para esta pessoa.')
                          : (estado.motivo.isEmpty
                              ? 'Reconhecimento de locutor indisponível neste aparelho.'
                              : estado.motivo),
                  key: const ValueKey('pessoa-voz-estado'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          CheckboxListTile(
            key: const ValueKey('pessoa-voz-consentimento'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _consentiu,
            onChanged: _ocupado
                ? null
                : (valor) => setState(() => _consentiu = valor ?? false),
            title: Text(
              'Tenho o consentimento de ${widget.nome} para guardar uma '
              'impressão numérica da voz dela neste aparelho, cifrada, e apagar '
              'quando eu quiser.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Text(
            'O cadastro pede $passo frases curtas, cada uma com cerca de '
            '${(RegraLocutor.duracaoFraseMs / 1000).toStringAsFixed(1)} s. '
            'O áudio não fica em disco; só o vetor cifrado no aparelho.',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: cores.onSurfaceVariant, height: 1.45),
          ),
          if (_qualidade.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(_qualidade,
                key: const ValueKey('pessoa-voz-qualidade'),
                style: Theme.of(context).textTheme.bodySmall),
          ],
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton.icon(
              key: const ValueKey('pessoa-voz-cadastrar'),
              onPressed: (_consentiu && disponivel && !_ocupado)
                  ? _capturarFrase
                  : null,
              icon: const Icon(Icons.mic_rounded, size: 18),
              label: Text(temVoz
                  ? 'Gravar as frases outra vez'
                  : 'Gravar frases ($passo)'),
            ),
            OutlinedButton(
              key: const ValueKey('pessoa-voz-cancelar'),
              onPressed: _ocupado ? null : _cancelar,
              child: const Text('Cancelar cadastro'),
            ),
            if (temVoz)
              OutlinedButton.icon(
                key: const ValueKey('pessoa-voz-remover'),
                onPressed: _ocupado ? null : () => unawaited(_remover()),
                icon: const Icon(Icons.delete_forever_rounded, size: 18),
                label: const Text('Remover voz'),
              ),
          ]),
          const SizedBox(height: 12),
          Text(
            'Com "identificar pessoas" desligado nas configurações de escuta, '
            'nenhum nome aparece nos disparos, mesmo com vozes cadastradas.',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: cores.onSurfaceVariant),
          ),
          if (_mensagem.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(_mensagem,
                key: const ValueKey('pessoa-voz-mensagem'),
                style: Theme.of(context).textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}
