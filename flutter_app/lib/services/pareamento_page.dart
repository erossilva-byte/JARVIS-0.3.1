import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/anuncio.dart';
import '../core/pareamento.dart';
import '../core/certificado.dart';
import '../core/comando_remoto.dart';
import '../core/pedido_abrir.dart';
import '../ui_common.dart';
import 'abrir_tela.dart';
import 'aparelho_service.dart';
import 'certificado_store.dart';
import 'descoberta_service.dart';
import 'memoria_store.dart';
import 'pareamento_service.dart';
import 'rotinas_store.dart';
import 'sync_pc_service.dart';
import 'wake_on_lan_service.dart';
import 'pareamento_store_prefs.dart';
import 'qr_pareamento.dart';

/// Tela do pareamento com o PC.
///
/// O celular é quem mostra o código — o PC digita. A tela só declara “pareado”
/// quando o serviço recebeu a prova certa e guardou o token; antes disso ela
/// diz que está esperando.
class PareamentoPage extends StatefulWidget {
  const PareamentoPage({
    super.key,
    this.servico,
    this.enderecos,
    this.certificado,
    this.descoberta,
  });

  /// Injetáveis para teste; nulos usam o serviço e as interfaces reais.
  final PareamentoService? servico;
  final Future<List<String>> Function()? enderecos;
  final CertificadoDoCanal? certificado;
  final DescobertaService? descoberta;

  @override
  State<PareamentoPage> createState() => _PareamentoPageState();
}

class _PareamentoPageState extends State<PareamentoPage> {
  /// Porta mutável para o serviço de sync, criado quando há pareamento.
  final List<SyncPcService?> _syncHolder = <SyncPcService?>[null];

  late final PareamentoService servico = widget.servico ??
      PareamentoService(
        status: _statusDoAparelho,
        // Com o comando ligado, o celular anuncia o recurso ao PC; sem esta
        // função ele continua só de leitura, e o PC vê isso pela negociação.
        executarComando: _executarComando,
        onSync: (pacote) async {
          final s = _syncHolder[0];
          if (s == null) {
            return <String, Object?>{'ok': false, 'erro': 'sincronização não disponível'};
          }
          return s.tratarPacoteRecebido(pacote);
        },
      );
  late final Future<List<String>> Function() enderecos =
      widget.enderecos ?? PareamentoService.enderecosLocais;

  /// Anúncio na rede enquanto houver oferta aberta.
  late final DescobertaService _descoberta =
      widget.descoberta ?? DescobertaService();

  OfertaPareamento? oferta;
  List<String> ips = const [];
  String? erro;
  bool ocupado = false;
  Timer? _relogio;

  @override
  void initState() {
    super.initState();
    servico.aoMudar = () {
      if (mounted) setState(() {});
    };
    _carregarIps();
    _carregarRegistro();
    _carregarCertificado();
    _relogio = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (oferta != null && oferta!.expirou()) {
        setState(() => oferta = null);
      } else if (oferta != null) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _relogio?.cancel();
    _descoberta.parar();
    servico.aoMudar = null;
    if (widget.servico == null) {
      // Só o serviço criado por esta tela é encerrado com ela.
      unawaited(servico.fechar());
    }
    super.dispose();
  }

  /// Status enviado ao PC pareado: só leitura do aparelho, sem inventar campo
  /// que o canal do Android não devolveu.
  Future<Map<String, Object?>> _statusDoAparelho() async {
    final dados = <String, Object?>{};
    try {
      final aparelho = AparelhoService();
      final info = await aparelho.infoDispositivo();
      if (info.bateria != null) dados['bateria'] = info.bateria;
      dados['carregando'] = info.carregando;
      if (info.memoriaTotalMb != null) {
        dados['ramTotal'] = info.memoriaTotalMb! * 1024 * 1024;
      }
      if (info.memoriaLivreMb != null) {
        dados['ramLivre'] = info.memoriaLivreMb! * 1024 * 1024;
      }
      if (info.armazenamentoTotalGb != null) {
        dados['discoTotal'] = (info.armazenamentoTotalGb! * 1073741824).round();
      }
      if (info.armazenamentoLivreGb != null) {
        dados['discoLivre'] = (info.armazenamentoLivreGb! * 1073741824).round();
      }
      if (info.uptimeMin != null) dados['uptimeMin'] = info.uptimeMin;
      if ((info.rede ?? '').isNotEmpty) dados['conexao'] = info.redeRotulo;
    } catch (_) {
      // Canal do aparelho ausente (teste, outra plataforma): o PC fica sem
      // esses campos em vez de receber número inventado.
    }
    try {
      final estado = await AparelhoService().status();
      final sistema = [
        estado.modelo,
        if (estado.android.isNotEmpty) 'Android ${estado.android}',
      ].where((parte) => parte.isNotEmpty).join(' · ');
      if (sistema.isNotEmpty) dados['sistema'] = sistema;
    } catch (_) {
      // idem: sem modelo, o campo não vai.
    }
    return dados;
  }

  /// Comando vindo do PC pareado. Só faz o que está em `acoesRemotas`.
  ///
  /// Erro aqui vira `ok: false` na resposta do canal, com o motivo — o celular
  /// nunca responde “ok” para uma ação que não fez.
  Future<Object?> _executarComando(EnvelopeDeComando comando) async {
    switch (comando.acao) {
      case 'abrir_tela':
        final tela = TelaJarvis.porChave(comando.tela);
        if (tela == null) throw StateError('Tela desconhecida: ${comando.tela}.');
        final resultado = await AbrirTela.abrir(tela);
        if (!resultado.ok) throw StateError(resultado.mensagem);
        return 'abri ${tela.rotulo} no celular';
      case 'abrir_conversa':
        final resultado = await AbrirTela.abrir(TelaJarvis.conversa);
        if (!resultado.ok) throw StateError(resultado.mensagem);
        return 'abri a conversa no celular';
      case 'iniciar_escuta':
        final estado = await jarvisKwsController.start();
        if (!estado.ok || !estado.listening) {
          throw StateError(estado.error.isNotEmpty
              ? estado.error
              : 'O detector de palavra não confirmou a escuta neste aparelho.');
        }
        return 'escuta iniciada no celular';
      default:
        throw StateError('Este celular não sabe “${comando.acao}”.');
    }
  }

  /// Recupera o pareamento gravado: sem isso o PC “sumia” ao fechar a tela e
  /// a tela de controle não teria como pedir ações depois.
  /// Carrega (ou gera) o certificado do canal e o entrega ao serviço.
  ///
  /// Sem certificado o serviço nem sobe: o canal deixou de ter HTTP puro. Se a
  /// pasta do app não estiver disponível, o serviço gera um em memória e a tela
  /// avisa que o PC vai ver um código novo a cada abertura.
  Future<void> _carregarCertificado() async {
    if (widget.certificado != null) {
      servico.certificado = widget.certificado;
      if (mounted) setState(() {});
      return;
    }
    try {
      final guardado = await CertificadoStore.abrir();
      servico.certificado =
          await guardado.abrirOuGerar(nome: 'JARVIS no celular');
    } catch (_) {
      // Sem pasta do app: o canal continua, com certificado só em memória.
    }
    if (mounted) setState(() {});
  }

  /// Diz à rede que este celular está com pareamento aberto.
  Future<void> _anunciar() async {
    final cert = servico.certificado;
    if (cert == null) return;
    await _descoberta.anunciar(AnuncioDePareamento(
      nome: servico.nome,
      porta: servico.portaAtual,
      impressao: cert.impressao,
      versao: servico.versao,
    ));
  }

  Future<void> _carregarRegistro() async {
    try {
      servico.store ??= await abrirPareamentoStore();
      await servico.restaurar();
      if (servico.registro != null) {
        final memoriaStore = await MemoriaStore.abrir();
        final rotinasStore = await RotinasStore.abrir();
        _syncHolder[0] = SyncPcService(
          memoriaStore: memoriaStore,
          rotinasStore: rotinasStore,
          segredo: servico.registro!.token,
        );
      }
    } catch (_) {
      // Sem armazenamento, o pareamento vale só enquanto a tela estiver aberta.
    }
    if (mounted) setState(() {});
  }

  Future<void> _carregarIps() async {
    try {
      final lista = await enderecos();
      if (!mounted) return;
      setState(() => ips = lista);
    } catch (_) {
      if (!mounted) return;
      setState(() => ips = const []);
    }
  }

  Future<void> _abrir() async {
    setState(() {
      ocupado = true;
      erro = null;
    });
    try {
      final nova = await servico.abrirOferta();
      if (!mounted) return;
      setState(() {
        oferta = nova;
        ocupado = false;
      });
      await _anunciar();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        ocupado = false;
        erro = 'Não consegui abrir o canal nesta rede. Confira se o Wi-Fi está ligado. '
            '(${e.runtimeType})';
      });
    }
  }

  Future<void> _encerrar() async {
    _descoberta.parar();
    await servico.fechar();
    if (!mounted) return;
    setState(() => oferta = null);
  }

  Future<void> _esquecer() async {
    servico.esquecer();
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _ligarPc() async {
    final mac = servico.registro?.mac;
    if (mac == null || mac.isEmpty) {
      if (mounted) setState(() => erro = 'Este PC não informou o MAC para Wake-on-LAN.');
      return;
    }
    try {
      final ok = await WakeOnLanService().ligarPc(mac);
      if (!mounted) return;
      setState(() => erro = ok ? null : 'Não foi possível enviar o pacote Wake-on-LAN.');
    } catch (e) {
      if (mounted) setState(() => erro = 'Falha ao ligar o PC: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: const Text('Pareamento com o PC',
              style: TextStyle(fontSize: 15))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _cartao(
            titulo: 'ESTADO',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  servico.pareado
                      ? 'Pareado com ${servico.registro!.dispositivo}.'
                      : oferta == null
                          ? 'Nenhum PC pareado. Abra o pareamento para mostrar o código.'
                          : 'Esperando o PC digitar o código.',
                  key: const ValueKey('pareamento-estado'),
                  style: const TextStyle(fontSize: 11.5, height: 1.45),
                ),
                if (erro != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(erro!,
                        key: const ValueKey('pareamento-erro'),
                        style: const TextStyle(
                            fontSize: 10.5,
                            height: 1.4,
                            color: Color(0xFFFFC66D))),
                  ),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  FilledButton.icon(
                    key: const ValueKey('pareamento-abrir'),
                    onPressed: ocupado ? null : _abrir,
                    icon: const Icon(Icons.wifi_tethering_rounded, size: 18),
                    label: Text(oferta == null ? 'Abrir pareamento' : 'Gerar novo código',
                        style: const TextStyle(fontSize: 10)),
                  ),
                  if (oferta != null)
                    OutlinedButton(
                      key: const ValueKey('pareamento-encerrar'),
                      onPressed: _encerrar,
                      child: const Text('Fechar canal',
                          style: TextStyle(fontSize: 10)),
                    ),
                  if (servico.pareado)
                    OutlinedButton(
                      key: const ValueKey('pareamento-esquecer'),
                      onPressed: _esquecer,
                      child: const Text('Esquecer este PC',
                          style: TextStyle(fontSize: 10)),
                    ),
                  if (servico.pareado && servico.registro?.mac != null && servico.registro!.mac!.isNotEmpty)
                    FilledButton.icon(
                      key: const ValueKey('pareamento-ligar-pc'),
                      onPressed: _ligarPc,
                      icon: const Icon(Icons.power_settings_new_rounded, size: 18),
                      label: const Text('Ligar PC',
                          style: TextStyle(fontSize: 10)),
                    ),
                ]),
              ],
            ),
          ),
          if (oferta != null)
            _cartao(
              titulo: 'CÓDIGO PARA DIGITAR NO PC',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    formatarCodigoPareamento(oferta!.codigo),
                    key: const ValueKey('pareamento-codigo'),
                    style: TextStyle(
                        fontSize: 34,
                        letterSpacing: 6,
                        fontWeight: FontWeight.w500,
                        color: cyan),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Vale por ${oferta!.segundosRestantes()} s · '
                    '${oferta!.tentativasRestantes} tentativa(s).',
                    key: const ValueKey('pareamento-validade'),
                    style: TextStyle(fontSize: 10.5, color: muted),
                  ),
                  if (servico.codigoCurto.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Canal seguro: ${servico.codigoCurto}',
                      key: const ValueKey('pareamento-canal-seguro'),
                      style: TextStyle(
                          fontSize: 11, letterSpacing: 1, color: cyan),
                    ),
                    Text(
                      'O JARVIS do PC mostra o mesmo código ao parear. Se o '
                      'código for outro, não aceite.',
                      style: TextStyle(fontSize: 10, color: muted, height: 1.35),
                    ),
                  ],
                  if (ips.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Center(
                      child: QrPareamento(
                        dados: QrPareamento.payload(
                          host: ips.first,
                          porta: servico.portaAtual,
                          codigo: oferta!.codigo,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'No PC, toque em “Ler o QR do celular” e aponte a câmera '
                      'para este código. Se preferir, digite o endereço e o '
                      'código acima.',
                      key: ValueKey('pareamento-qr-dica'),
                      style: TextStyle(fontSize: 10.5, color: muted, height: 1.4),
                    ),
                  ],
                ],
              ),
            ),
          _cartao(
            titulo: 'ENDEREÇO DESTE CELULAR',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (ips.isEmpty)
                  const Text(
                    'Nenhum endereço IPv4 de rede local encontrado. Confira se o Wi-Fi está ligado.',
                    key: ValueKey('pareamento-enderecos'),
                    style: TextStyle(fontSize: 10.5, height: 1.4),
                  )
                else
                  for (final ip in ips)
                    Text('$ip:${servico.portaAtual}',
                        key: ValueKey('pareamento-endereco-$ip'),
                        style: TextStyle(
                            fontSize: 12, height: 1.5, color: cyan)),
                const SizedBox(height: 8),
                Text(
                  'O JARVIS do PC encontra este celular sozinho enquanto o pareamento '
                  'está aberto; digitar o endereço continua funcionando. Nada disso '
                  'sai da rede local.',
                  style: TextStyle(fontSize: 10.5, color: muted, height: 1.4),
                ),
              ],
            ),
          ),
          _cartao(
            titulo: 'O QUE ESTE CANAL FAZ',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('· O PC lê o status do celular (bateria, memória, disco, rede).',
                    style: TextStyle(fontSize: 10.5, height: 1.4)),
                Text(
                    '· O PC também entrega uma credencial para o celular pedir ações '
                    'a ele, sempre por uma lista fechada — ver “Controle do Windows”.',
                    style: TextStyle(fontSize: 10.5, height: 1.4)),
                Text('· O código de 6 dígitos vale uma vez e expira em 2 minutos.',
                    style: TextStyle(fontSize: 10.5, height: 1.4)),
                Text('· Cinco erros fecham a oferta; o token pode ser revogado a qualquer hora.',
                    style: TextStyle(fontSize: 10.5, height: 1.4)),
                Text(
                    '· Canal HTTPS com certificado próprio: o token e o código não viajam mais legíveis na rede.',
                    style: TextStyle(fontSize: 10.5, height: 1.4)),
                Text(
                    '· O PC confere a impressão do certificado mostrada aqui (o código curto) antes de confiar no canal.',
                    style: TextStyle(fontSize: 10.5, height: 1.4)),
                Text(
                    '· Enquanto o pareamento está aberto, o celular se anuncia na rede local para o PC achar o endereço sem digitar.',
                    style: TextStyle(fontSize: 10.5, height: 1.4)),
                Text('· Ainda é rede local de confiança: não há autoridade certificadora, e quem estiver na mesma rede pode tentar se anunciar.',
                    key: ValueKey('pareamento-limites'),
                    style: TextStyle(fontSize: 10.5, height: 1.4, color: muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _cartao({required String titulo, required Widget child}) => Container(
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
            Text(titulo,
                style: TextStyle(
                    fontSize: 9.5,
                    letterSpacing: 1.3,
                    color: cyan,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            child,
          ],
        ),
      );
}
