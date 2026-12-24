import 'package:material_ui/material_ui.dart';

import '../core/conta_google.dart';
import '../ui_common.dart';
import 'conta_google_service.dart';

/// Ajustes ▸ Conta Google (Fase 4).
///
/// Mostra o estado real da conexão, os escopos autorizados, o último erro e
/// os botões de conectar e desconectar. Sem o ID de cliente OAuth no APK a
/// tela explica o que falta em vez de fingir conexão.
class ContaGooglePage extends StatefulWidget {
  const ContaGooglePage({super.key, this.servico});

  final ContaGoogleService? servico;

  @override
  State<ContaGooglePage> createState() => _ContaGooglePageState();
}

class _ContaGooglePageState extends State<ContaGooglePage> {
  late final ContaGoogleService _servico =
      widget.servico ?? ContaGoogleService();

  ContaGoogleInfo _info = const ContaGoogleInfo();
  String _motivo = '';
  bool _configurado = false;
  bool _carregando = true;
  bool _ocupado = false;
  String _aviso = '';

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    final info = await _servico.estado();
    final configurado = await _servico.configurado();
    final motivo = await _servico.motivoIndisponivel();
    if (!mounted) return;
    setState(() {
      _info = info;
      _configurado = configurado;
      _motivo = motivo;
      _carregando = false;
    });
  }

  Future<void> _conectar() async {
    if (_ocupado) return;
    setState(() {
      _ocupado = true;
      _aviso = '';
    });
    final resposta = await _servico.iniciar();
    if (!mounted) return;
    setState(() {
      _ocupado = false;
      _aviso = resposta.ok
          ? 'Abrindo o consentimento do Google no navegador. Volte depois de autorizar.'
          : resposta.erro;
    });
    // Se o retorno já chegou (Activity recriada), tenta concluir.
    if (resposta.ok) {
      final pendente = await _servico.concluir();
      if (pendente.ok) await _carregar();
    }
  }

  Future<void> _desconectar() async {
    if (_ocupado) return;
    setState(() {
      _ocupado = true;
      _aviso = '';
    });
    final info = await _servico.desconectar();
    if (!mounted) return;
    setState(() {
      _ocupado = false;
      _info = info;
      _aviso = 'Conta desconectada: tokens revogados e cache local apagado.';
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: const Text('Conta Google',
                style: TextStyle(fontSize: 15))),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          const Eyebrow('FASE 4 · GMAIL, AGENDA E NOTÍCIAS'),
          const SizedBox(height: 8),
          const Text('Conta Google',
              style: TextStyle(fontSize: 27, fontWeight: FontWeight.w300)),
          const SizedBox(height: 7),
          const Text(
            'Conecte uma conta Google para o JARVIS ler seus e-mails '
            'importantes, sua agenda e suas tarefas. O envio de e-mail só '
            'acontece depois de confirmação explícita. Nada é enviado sem '
            'você mandar.',
            style: TextStyle(color: muted, fontSize: 11, height: 1.5),
          ),
          const SizedBox(height: 16),
          if (_carregando)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('Lendo estado da conta…',
                  style: TextStyle(color: muted, fontSize: 11)),
            )
          else ...[
            Container(
              key: const ValueKey('conta-google-estado'),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: panel,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: cyan.withValues(alpha: .22)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _info.conectada
                        ? 'Conectada: ${_info.email}'
                        : 'Não conectada',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  if (_info.ultimoErro.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Último erro: ${_info.ultimoErro}',
                      key: const ValueKey('conta-google-erro'),
                      style: const TextStyle(
                          color: Color(0xFFFFC66D), fontSize: 11),
                    ),
                  ],
                  if (!_info.conectada && _motivo.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      _motivo,
                      key: const ValueKey('conta-google-motivo'),
                      style: const TextStyle(color: muted, fontSize: 11),
                    ),
                  ],
                  if (_info.escopos.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Escopos autorizados: ${_info.escopos.join(', ')}',
                      key: const ValueKey('conta-google-escopos'),
                      style: const TextStyle(color: muted, fontSize: 10),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_configurado)
              FilledButton.icon(
                key: const ValueKey('conta-google-conectar'),
                onPressed: _ocupado ? null : _conectar,
                icon: const Icon(Icons.login_rounded),
                label: Text(_info.conectada ? 'Reconectar' : 'Conectar conta'),
              )
            else
              const Text(
                'Conectar fica indisponível até o ID de cliente OAuth ser '
                'configurado no APK (google_oauth_client_id).',
                key: ValueKey('conta-google-nao-configurada'),
                style: TextStyle(color: muted, fontSize: 11),
              ),
            if (_info.conectada) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const ValueKey('conta-google-desconectar'),
                onPressed: _ocupado ? null : _desconectar,
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Desconectar'),
              ),
              const SizedBox(height: 6),
              const Text(
                ContaGoogleRegras.textoDesconectar,
                key: ValueKey('conta-google-texto-desconectar'),
                style: TextStyle(color: muted, fontSize: 10),
              ),
            ],
            if (_aviso.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                _aviso,
                key: const ValueKey('conta-google-aviso'),
                style: const TextStyle(color: cyan, fontSize: 11),
              ),
            ],
          ],
        ]),
      );
}
