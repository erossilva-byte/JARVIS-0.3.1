import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/controle_pc.dart';
import '../core/pareamento.dart';
import '../ui_common.dart';
import 'controle_pc_service.dart';
import 'pareamento_page.dart';
import 'pareamento_store_prefs.dart';
import '../core/texto_vivo.dart';

/// Tela do controle do computador.
///
/// Só mostra ações depois de encontrar um pareamento com credencial de
/// controle. Sem pareamento, a tela explica o caminho em vez de exibir botão
/// que não faz nada; e nenhuma ação aparece como feita antes de o PC responder.
class ControlePcPage extends StatefulWidget {
  const ControlePcPage({
    super.key,
    this.registro,
    this.servico,
    this.carregarRegistro,
  });

  /// Injetáveis para teste; nulos leem o pareamento gravado no aparelho.
  final RegistroPareamento? registro;
  final ControlePcService? servico;
  final Future<RegistroPareamento?> Function()? carregarRegistro;

  @override
  State<ControlePcPage> createState() => _ControlePcPageState();
}

class _ControlePcPageState extends State<ControlePcPage> {
  RegistroPareamento? registro;
  bool carregando = true;
  bool aguardando = false;
  String? acaoEmCurso;
  RespostaDeControle? ultima;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() => carregando = true);
    RegistroPareamento? achado = widget.registro;
    try {
      if (achado == null) {
        final carregar = widget.carregarRegistro ??
            () async => (await abrirPareamentoStore()).carregar();
        achado = await carregar();
      }
    } catch (_) {
      achado = null;
    }
    if (!mounted) return;
    setState(() {
      registro = achado;
      carregando = false;
    });
  }

  CredencialDeControle? get _credencial => registro?.controle;

  ControlePcService? _servico() {
    final pronto = widget.servico;
    if (pronto != null) return pronto;
    final atual = registro;
    final credencial = _credencial;
    if (atual == null || credencial == null) return null;
    return ControlePcService(host: atual.ip, credencial: credencial);
  }

  Future<void> _abrirPareamento() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const PareamentoPage(),
    ));
    if (!mounted) return;
    await _carregar();
  }

  Future<void> _pedir(AcaoDoPc acao, {String argumento = ''}) async {
    if (acao.perigosa) {
      final decidiu = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('${acao.rotulo} no computador?',
              style: const TextStyle(fontSize: 15)),
          content: Text(
            '${acao.detalhe}\n\nO PC vai pedir confirmação na tela dele por '
            '$segundosDeConfirmacao segundos. Nada acontece sem alguém aceitar lá.',
            style: const TextStyle(fontSize: 12, height: 1.45),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(c).pop(false),
              child: const Text('Cancelar', style: TextStyle(fontSize: 11)),
            ),
            FilledButton(
              key: ValueKey('controle-pc-confirmar-${acao.chave}'),
              onPressed: () => Navigator.of(c).pop(true),
              child: const Text('Pedir ao PC', style: TextStyle(fontSize: 11)),
            ),
          ],
        ),
      );
      if (decidiu != true) return;
    }
    final servico = _servico();
    if (servico == null) return;
    setState(() {
      acaoEmCurso = acao.chave;
      aguardando = false;
      ultima = null;
    });
    final resposta = await servico.executar(
      acao,
      argumento: argumento,
      aoAguardar: () {
        if (!mounted) return;
        setState(() => aguardando = true);
      },
    );
    if (!mounted) return;
    setState(() {
      acaoEmCurso = null;
      aguardando = false;
      ultima = resposta;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Controle do Windows',
            style: TextStyle(fontSize: 15)),
      ),
      // Coluna (e não lista lazy): a tela é curta e os testes precisam ver os
      // cartões de baixo sem depender de rolagem.
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
          _cartao(
            titulo: 'ESTADO',
            child: _estado(),
          ),
          if (_credencial != null) ..._acoes(),
          if (ultima != null) _cartao(titulo: 'RESULTADO', child: _resultado()),
          _cartao(titulo: 'O QUE ESTA TELA FAZ', child: _limites()),
        ],
        ),
      ),
    );
  }

  Widget _estado() {
    if (carregando) {
      return const Text('Procurando o pareamento com o PC…',
          key: ValueKey('controle-pc-carregando'),
          style: TextStyle(fontSize: 11.5, height: 1.45));
    }
    final atual = registro;
    if (atual == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Nenhum PC pareado. O controle só existe depois do pareamento, '
            'porque é ele que entrega a credencial e o endereço do computador.',
            key: ValueKey('controle-pc-sem-pareamento'),
            style: TextStyle(fontSize: 11.5, height: 1.45),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            key: const ValueKey('controle-pc-abrir-pareamento'),
            onPressed: _abrirPareamento,
            icon: const Icon(Icons.devices_rounded, size: 18),
            label: const Text('Abrir pareamento', style: TextStyle(fontSize: 10)),
          ),
        ],
      );
    }
    if (_credencial == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            comPersona('O pareamento com ${atual.dispositivo} é só de leitura: o PC não ' 'entregou a credencial de controle. Pareie de novo, com o JARVIS ' 'do PC atualizado, para esta tela liberar as ações.'),
            key: const ValueKey('controle-pc-sem-credencial'),
            style: const TextStyle(fontSize: 11.5, height: 1.45),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            key: const ValueKey('controle-pc-abrir-pareamento'),
            onPressed: _abrirPareamento,
            icon: const Icon(Icons.devices_rounded, size: 18),
            label: const Text('Parear de novo', style: TextStyle(fontSize: 10)),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Controle pronto: ${atual.dispositivo} em ${atual.ip}, porta '
          '${_credencial!.porta}.',
          key: const ValueKey('controle-pc-estado'),
          style: const TextStyle(fontSize: 11.5, height: 1.45),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          key: const ValueKey('controle-pc-abrir-pareamento'),
          onPressed: _abrirPareamento,
          icon: const Icon(Icons.sync_rounded, size: 16),
          label: const Text('Ver pareamento', style: TextStyle(fontSize: 10)),
        ),
      ],
    );
  }

  List<Widget> _acoes() {
    final ocupado = acaoEmCurso != null;
    return [
      _cartao(
        titulo: 'AÇÕES AUTORIZADAS',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final acao in acoesDoPc) ...[
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '${acao.rotulo}${acao.perigosa ? ' · com confirmação no PC' : ''}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: acao.perigosa ? const Color(0xFFFFC66D) : null,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              if (acao.levaArgumento)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final valor in acao.valores)
                      OutlinedButton(
                        key: ValueKey('controle-pc-arg-${acao.chave}-$valor'),
                        onPressed: ocupado
                            ? null
                            : () => _pedir(acao, argumento: valor),
                        child: Text(acao.argumentos[valor]!,
                            style: const TextStyle(fontSize: 10)),
                      ),
                  ],
                )
              else
                FilledButton(
                  key: ValueKey('controle-pc-acao-${acao.chave}'),
                  onPressed: ocupado ? null : () => _pedir(acao),
                  child: Text(acao.rotulo, style: const TextStyle(fontSize: 10)),
                ),
              const SizedBox(height: 6),
              Text(acao.detalhe,
                  style: const TextStyle(
                      fontSize: 9.5, height: 1.35, color: muted)),
            ],
          ],
        ),
      ),
    ];
  }

  Widget _resultado() {
    final resposta = ultima!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (aguardando || resposta.pendente)
          Text(
            'Aguardando o computador: aceite o aviso na tela do PC.',
            key: const ValueKey('controle-pc-pendente'),
            style: const TextStyle(
                fontSize: 11, height: 1.4, color: Color(0xFFFFC66D)),
          ),
        Text(
          resposta.mensagem,
          key: const ValueKey('controle-pc-resultado'),
          style: TextStyle(
            fontSize: 11.5,
            height: 1.45,
            color: resposta.ok ? cyan : const Color(0xFFFFC66D),
          ),
        ),
      ],
    );
  }

  Widget _limites() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('· O celular pede; quem executa é o PC, pela lista fechada acima.',
              style: TextStyle(fontSize: 10.5, height: 1.4)),
          Text(
              '· Dormir e desligar só acontecem depois de alguém aceitar no computador.',
              style: TextStyle(fontSize: 10.5, height: 1.4)),
          Text('· Cada pedido vale uma vez e vence em $janelaDoControleSegundos s.',
              style: TextStyle(fontSize: 10.5, height: 1.4)),
          Text(comPersona('· O PC precisa estar ligado, com o JARVIS aberto e na mesma rede.'),
              style: TextStyle(fontSize: 10.5, height: 1.4)),
          Text(
            '· Canal HTTPS com o certificado do PC preso: o celular recusa quem '
            'apresentar outro certificado. Nenhuma ação '
            'fora da lista é aceita, e o pareamento pode ser esquecido a qualquer hora.',
            key: ValueKey('controle-pc-limites'),
            style: TextStyle(fontSize: 10.5, height: 1.4, color: muted),
          ),
        ],
      );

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
                style: const TextStyle(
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
