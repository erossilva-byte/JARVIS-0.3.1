import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/agenda.dart';
import '../core/conta_google.dart';
import '../ui_common.dart';
import 'agenda_store.dart';
import 'google_service.dart';
import 'sistema_android.dart';

/// Agenda e aprovação: ver, criar, editar e apagar compromissos locais e
/// conferir o registro de ações (o que foi lido, preparado, confirmado,
/// executado ou cancelado).
///
/// A agenda e os rascunhos funcionam sem conta: tudo fica no aparelho e o
/// e-mail abre no app de e-mail depois do “sim” na conversa. A conexão com
/// Gmail e Google Agenda é opcional, gratuita e com escopos mínimos; os
/// tokens ficam no cofre seguro do aparelho e nunca entram no backup.
class AgendaPage extends StatefulWidget {
  const AgendaPage({super.key, this.store, this.agora, this.google});

  /// Armazenamento pronto (teste). Sem ele, abre o do aparelho.
  final AgendaStore? store;

  /// Relógio injetável para teste.
  final DateTime Function()? agora;

  /// Conexão opcional com Gmail e Google Agenda; nulo usa a do aparelho.
  final GoogleService? google;

  @override
  State<AgendaPage> createState() => _AgendaPageState();
}

String _quandoParaCampo(DateTime quando) {
  String dois(int v) => v.toString().padLeft(2, '0');
  return '${dois(quando.day)}/${dois(quando.month)}/${quando.year} '
      '${dois(quando.hour)}:${dois(quando.minute)}';
}

/// Formulário de compromisso: os controladores vivem aqui e só são liberados
/// quando o diálogo sai de verdade da árvore.
class _DialogoCompromisso extends StatefulWidget {
  const _DialogoCompromisso({
    required this.store,
    required this.agora,
    this.existente,
  });

  final AgendaStore store;
  final DateTime Function() agora;
  final Compromisso? existente;

  @override
  State<_DialogoCompromisso> createState() => _DialogoCompromissoState();
}

class _DialogoCompromissoState extends State<_DialogoCompromisso> {
  late final TextEditingController _titulo =
      TextEditingController(text: widget.existente?.titulo ?? '');
  late final TextEditingController _quando = TextEditingController(
      text: widget.existente == null
          ? ''
          : _quandoParaCampo(widget.existente!.inicio));
  late final TextEditingController _pessoas = TextEditingController(
      text: widget.existente?.participantes.join(', ') ?? '');
  String? _erro;
  bool _salvando = false;

  @override
  void dispose() {
    _titulo.dispose();
    _quando.dispose();
    _pessoas.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    if (_salvando) return;
    final existente = widget.existente;
    final agora = widget.agora();
    final falada = interpretarDataHora(_quando.text, agora);
    if (falada == null) {
      setState(() => _erro =
          'Não entendi a data e a hora. Use, por exemplo: 24/12 15:00, amanhã 9h ou sexta 10h.');
      return;
    }
    setState(() {
      _salvando = true;
      _erro = null;
    });
    final listaPessoas = _pessoas.text
        .split(RegExp(r'[,;]'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
    final dados = Compromisso(
      id: existente?.id ?? '',
      titulo: _titulo.text,
      inicio: falada.inicio,
      duracaoMinutos:
          existente?.duracaoMinutos ?? duracaoPadraoCompromissoMinutos,
      participantes: listaPessoas,
      local: existente?.local ?? '',
      notas: existente?.notas ?? '',
      criadoEm: existente?.criadoEm ?? agora,
      atualizadoEm: agora,
    );
    final resultado = await widget.store.salvarCompromisso(dados);
    if (!mounted) return;
    if (!resultado.ok) {
      setState(() {
        _salvando = false;
        _erro = resultado.erro;
      });
      return;
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.existente == null
            ? 'Novo compromisso'
            : 'Editar compromisso'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              key: const ValueKey('agenda-campo-titulo'),
              controller: _titulo,
              decoration: const InputDecoration(labelText: 'Título'),
            ),
            TextField(
              key: const ValueKey('agenda-campo-quando'),
              controller: _quando,
              decoration: const InputDecoration(
                labelText: 'Quando',
                hintText: 'Ex.: 24/12 15:00, amanhã 9h ou sexta 10h',
              ),
            ),
            TextField(
              key: const ValueKey('agenda-campo-pessoas'),
              controller: _pessoas,
              decoration: const InputDecoration(
                labelText: 'Participantes (se houver)',
                hintText: 'Ex.: Maria, João',
              ),
            ),
            if (_erro != null) ...[
              const SizedBox(height: 10),
              Text(
                _erro!,
                key: const ValueKey('agenda-form-erro'),
                style: const TextStyle(color: Color(0xFFFF8A80), fontSize: 11),
              ),
            ],
          ]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const ValueKey('agenda-salvar'),
            onPressed: _salvando ? null : _salvar,
            child: const Text('Salvar'),
          ),
        ],
      );
}

/// Janela de login pelo fluxo de dispositivo: mostra o código, abre o site do
/// Google e espera a autorização. Fecha sozinha quando conecta.
class _DialogoLoginGoogle extends StatefulWidget {
  const _DialogoLoginGoogle({required this.google});

  final GoogleService google;

  @override
  State<_DialogoLoginGoogle> createState() => _DialogoLoginGoogleState();
}

class _DialogoLoginGoogleState extends State<_DialogoLoginGoogle> {
  SolicitacaoDispositivo? _solicitacao;
  String? _erro;
  String? _avisoAbertura;
  bool _copiou = false;
  bool _cancelado = false;

  @override
  void initState() {
    super.initState();
    unawaited(_iniciar());
  }

  @override
  void dispose() {
    _cancelado = true;
    super.dispose();
  }

  Future<void> _iniciar() async {
    try {
      final solicitacao = await widget.google.iniciarLogin();
      if (!mounted || _cancelado) return;
      setState(() => _solicitacao = solicitacao);
      await widget.google.aguardarLogin(
        solicitacao,
        ativo: () => mounted && !_cancelado,
      );
      if (!mounted || _cancelado) return;
      Navigator.pop(context, true);
    } on GoogleErro catch (falha) {
      if (!mounted || _cancelado) return;
      setState(() => _erro = falha.mensagem);
    } catch (_) {
      if (!mounted || _cancelado) return;
      setState(() =>
          _erro = 'Não foi possível conectar ao Google agora. Tente de novo.');
    }
  }

  Future<void> _abrirNavegador() async {
    final url = _solicitacao?.urlVerificacao;
    if (url == null) return;
    final abriu = await SistemaAndroid.abrirUrl(url);
    if (!mounted) return;
    setState(() => _avisoAbertura = abriu
        ? null
        : 'Não consegui abrir o navegador. Copie o endereço e abra você mesmo.');
  }

  Future<void> _copiarCodigo() async {
    final codigo = _solicitacao?.userCode;
    if (codigo == null) return;
    await Clipboard.setData(ClipboardData(text: codigo));
    if (!mounted) return;
    setState(() => _copiou = true);
  }

  @override
  Widget build(BuildContext context) {
    final solicitacao = _solicitacao;
    return AlertDialog(
      title: const Text('Conectar Google'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (solicitacao == null && _erro == null) ...[
            const SizedBox(height: 6),
            const CircularProgressIndicator(),
            const SizedBox(height: 10),
            Text('Gerando código…',
                style: TextStyle(color: muted, fontSize: 11)),
          ],
          if (solicitacao != null) ...[
            const Text(
              '1. Abra o endereço no navegador. 2. Entre na sua conta Google. '
              '3. Digite este código:',
              style: TextStyle(fontSize: 11.5, height: 1.4),
            ),
            const SizedBox(height: 10),
            SelectableText(
              solicitacao.userCode,
              key: const ValueKey('google-codigo'),
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 6),
            SelectableText(
              solicitacao.urlVerificacao,
              key: const ValueKey('google-url'),
              style: TextStyle(color: muted, fontSize: 11),
            ),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 6, children: [
              FilledButton(
                key: const ValueKey('google-abrir'),
                onPressed: () => unawaited(_abrirNavegador()),
                child: const Text('Abrir navegador'),
              ),
              OutlinedButton(
                key: const ValueKey('google-copiar-codigo'),
                onPressed: () => unawaited(_copiarCodigo()),
                child: Text(_copiou ? 'Copiado' : 'Copiar código'),
              ),
            ]),
            if (_avisoAbertura != null) ...[
              const SizedBox(height: 6),
              Text(
                _avisoAbertura!,
                key: const ValueKey('google-aviso-abrir'),
                style:
                    const TextStyle(color: Color(0xFFFF8A80), fontSize: 10.5),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'Aguardando você autorizar… assim que autorizar, esta janela '
              'fecha sozinha. O JARVIS não vê sua senha.',
              key: const ValueKey('google-aguardando'),
              style: TextStyle(color: muted, fontSize: 10.5, height: 1.4),
            ),
          ],
          if (_erro != null) ...[
            const SizedBox(height: 6),
            Text(
              _erro!,
              key: const ValueKey('google-erro'),
              style: const TextStyle(color: Color(0xFFFF8A80), fontSize: 11),
            ),
          ],
        ]),
      ),
      actions: [
        TextButton(
          key: const ValueKey('google-cancelar'),
          onPressed: () {
            _cancelado = true;
            Navigator.pop(context, false);
          },
          child: Text(_erro == null ? 'Cancelar' : 'Fechar'),
        ),
      ],
    );
  }
}

class _AgendaPageState extends State<AgendaPage> {
  AgendaStore? _store;
  List<Compromisso> _compromissos = const [];
  List<RegistroAcao> _acoes = const [];
  bool _carregando = true;
  String? _erro;

  late final GoogleService _google =
      widget.google ?? GoogleService(agora: widget.agora);
  final TextEditingController _clienteCtrl = TextEditingController();
  ConexaoGoogle? _contaGoogle;
  String? _erroCliente;
  bool _processandoGoogle = false;

  DateTime _agora() => (widget.agora ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _clienteCtrl.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    await _google.configuracao.preparar();
    final conta = await _google.conexao();
    try {
      final store = widget.store ?? await AgendaStore.abrir();
      _store = store;
      final lista = store.listar();
      final acoes = store.acoes();
      if (!mounted) return;
      setState(() {
        _compromissos = lista;
        _acoes = acoes;
        _contaGoogle = conta;
        if (_clienteCtrl.text.trim().isEmpty && _google.temClienteId) {
          _clienteCtrl.text = _google.clienteId;
        }
        _carregando = false;
        _erro = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _contaGoogle = conta;
        _carregando = false;
        _erro = 'Não foi possível abrir a agenda neste aparelho.';
      });
    }
  }

  Future<void> _abrirLink(String url) async {
    final abriu = await SistemaAndroid.abrirUrl(url);
    if (abriu || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Não consegui abrir o navegador. O endereço é: $url')));
  }

  Future<void> _conectarGoogle() async {
    if (_processandoGoogle) return;
    if (!_google.temClienteId) {
      final erro = erroDeClienteId(_clienteCtrl.text);
      if (erro != null) {
        setState(() => _erroCliente = erro);
        return;
      }
      final salvou =
          await _google.configuracao.salvarClienteId(_clienteCtrl.text);
      if (!salvou) {
        if (!mounted) return;
        setState(() => _erroCliente =
            'Não consegui salvar o ID do cliente neste aparelho.');
        return;
      }
    }
    if (!mounted) return;
    setState(() {
      _erroCliente = null;
      _processandoGoogle = true;
    });
    final conectou = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DialogoLoginGoogle(google: _google),
    );
    if (!mounted) return;
    await _carregar();
    if (!mounted) return;
    setState(() => _processandoGoogle = false);
    if (conectou == true) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Conta Google conectada. A agenda e os e-mails agora usam o Google.')));
    }
  }

  Future<void> _desconectarGoogle() async {
    if (_processandoGoogle) return;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogo) => AlertDialog(
        title: const Text('Desconectar o Google?'),
        content: const Text(
            'Os tokens serão apagados deste aparelho e o acesso será revogado. '
            'A agenda e os rascunhos voltam a ficar só neste aparelho.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogo, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const ValueKey('google-confirmar-desconectar'),
            onPressed: () => Navigator.pop(dialogo, true),
            child: const Text('Desconectar'),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;
    setState(() => _processandoGoogle = true);
    String? erro;
    var avisou = true;
    try {
      avisou = await _google.revogar();
    } on GoogleErro catch (falha) {
      erro = falha.mensagem;
    } catch (_) {
      erro = 'Não foi possível desconectar o Google agora. Tente de novo.';
    }
    final loja = _store;
    if (loja != null && erro == null) {
      await loja.registrar(
        tipo: 'google',
        descricao: 'Conexão com o Google desconectada pela tela.',
        situacao: situacaoCancelada,
      );
    }
    if (!mounted) return;
    await _carregar();
    if (!mounted) return;
    setState(() => _processandoGoogle = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(erro ??
          (avisou
              ? 'Google desconectado. Tokens apagados e acesso revogado.'
              : 'Conexão removida deste aparelho. Não consegui avisar o '
                  'Google agora; você pode revogar o acesso também na sua '
                  'Conta Google.')),
    ));
  }

  Future<void> _abrirFormulario({Compromisso? existente}) async {
    final store = _store;
    if (store == null) return;
    final salvou = await showDialog<bool>(
      context: context,
      builder: (_) => _DialogoCompromisso(
        store: store,
        agora: _agora,
        existente: existente,
      ),
    );
    if (salvou != true || !mounted) return;
    await _carregar();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(existente == null
              ? 'Compromisso salvo.'
              : 'Compromisso atualizado.')),
    );
  }

  Future<void> _apagar(Compromisso c) async {
    final store = _store;
    if (store == null) return;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogo) => AlertDialog(
        title: const Text('Apagar compromisso?'),
        content: Text('“${c.titulo}” '
            '(${descreverQuando(c.inicio, referencia: _agora())}) '
            'será removido deste aparelho. Não dá para desfazer.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogo, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const ValueKey('agenda-confirmar-apagar'),
            onPressed: () => Navigator.pop(dialogo, true),
            child: const Text('Apagar'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;
    await store.cancelar(c.id);
    await store.registrar(
      tipo: 'compromisso',
      descricao: 'Compromisso apagado pela tela: ${c.titulo}',
      situacao: situacaoCancelada,
    );
    if (!mounted) return;
    await _carregar();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Compromisso apagado.')));
  }

  String _horaCurta(DateTime quando) {
    String dois(int v) => v.toString().padLeft(2, '0');
    return '${dois(quando.day)}/${dois(quando.month)} '
        '${dois(quando.hour)}:${dois(quando.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final agora = _agora();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Agenda e aprovação', style: TextStyle(fontSize: 15)),
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(
          'Os compromissos ficam só neste aparelho. Pela conversa, o JARVIS '
          'prepara e só cria, remarca ou cancela depois do seu “sim”. '
          'E-mails abrem no app de e-mail com o rascunho pronto para você '
          'revisar e enviar — o JARVIS não envia sozinho. Com a conta Google '
          'conectada, ele só envia ou move um e-mail para a lixeira depois do '
          'seu “sim”.',
          key: const ValueKey('agenda-explicacao'),
          style: TextStyle(color: muted, fontSize: 11, height: 1.5),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          key: const ValueKey('agenda-novo'),
          onPressed: _carregando ? null : () => _abrirFormulario(),
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('Novo compromisso'),
        ),
        const SizedBox(height: 14),
        if (_carregando)
          const Center(child: CircularProgressIndicator())
        else if (_erro != null)
          Text(
            _erro!,
            key: const ValueKey('agenda-erro'),
            style: const TextStyle(fontSize: 12, color: Color(0xFFFF8A80)),
          )
        else ...[
          if (_compromissos.isEmpty)
            Text(
              'Nenhum compromisso ainda.',
              key: const ValueKey('agenda-vazia'),
              style: TextStyle(fontSize: 11, color: muted),
            )
          else
            for (final c in _compromissos)
              Container(
                key: ValueKey('compromisso-${c.id}'),
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: panel,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: cyan.withValues(alpha: .12)),
                ),
                child: Row(children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.titulo,
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text(
                          descreverQuando(c.inicio, referencia: agora),
                          style: TextStyle(fontSize: 10.5, color: muted),
                        ),
                        if (c.participantes.isNotEmpty)
                          Text(
                            'Com: ${c.participantes.join(', ')}',
                            style: TextStyle(fontSize: 10.5, color: muted),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: ValueKey('compromisso-editar-${c.id}'),
                    tooltip: 'Editar',
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    onPressed: () => _abrirFormulario(existente: c),
                  ),
                  IconButton(
                    key: ValueKey('compromisso-apagar-${c.id}'),
                    tooltip: 'Apagar',
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    onPressed: () => _apagar(c),
                  ),
                ]),
              ),
          const SizedBox(height: 16),
          const Eyebrow('REGISTRO DE AÇÕES'),
          const SizedBox(height: 4),
          Text(
            'Fica guardado o que foi lido, preparado, confirmado, executado '
            'ou cancelado — inclusive “sim” e “não” dados na conversa.',
            key: const ValueKey('agenda-registro-explicacao'),
            style: TextStyle(fontSize: 10.5, color: muted, height: 1.45),
          ),
          const SizedBox(height: 8),
          if (_acoes.isEmpty)
            Text(
              'Nenhuma ação registrada ainda.',
              key: const ValueKey('agenda-registro-vazio'),
              style: TextStyle(fontSize: 11, color: muted),
            )
          else
            for (final r in _acoes.take(30))
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(
                  '[${_horaCurta(r.quando)}] ${r.rotuloSituacao} · '
                  '${r.descricao}',
                  key: ValueKey('agenda-registro-${r.id}'),
                  style: TextStyle(fontSize: 10.5, color: muted, height: 1.35),
                ),
              ),
        ],
        const SizedBox(height: 18),
        const Eyebrow('CONEXÃO OPCIONAL COM O GOOGLE'),
        const SizedBox(height: 4),
        Container(
          key: const ValueKey('google-conexao'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: panel,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: cyan.withValues(alpha: .12)),
          ),
          child: _contaGoogle != null
              ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    'Conectada como ${_contaGoogle!.email.trim().isEmpty ? 'conta Google' : _contaGoogle!.email}.',
                    key: const ValueKey('google-estado'),
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Permissões mínimas: $descricaoEscoposGoogle '
                    'Nada é enviado nem apagado sem o seu “sim”.',
                    style: TextStyle(fontSize: 10.5, color: muted, height: 1.4),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const ValueKey('google-desconectar'),
                    onPressed: _processandoGoogle ? null : _desconectarGoogle,
                    icon: const Icon(Icons.link_off_rounded, size: 18),
                    label: const Text('Desconectar e revogar'),
                  ),
                ])
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text(
                    'Não conectada. A agenda e os rascunhos continuam funcionando '
                    'só neste aparelho, sem conta.',
                    key: ValueKey('google-estado'),
                    style: TextStyle(fontSize: 11.5, height: 1.4),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Conectar é opcional e grátis: o login é feito no navegador '
                    'do aparelho. Com a conta, o JARVIS lê e resume e-mails, cria '
                    'rascunhos no Gmail, envia ou move para a lixeira só depois '
                    'do seu “sim” e vê e muda eventos do Google Agenda. '
                    'Permissões mínimas: $descricaoEscoposGoogle',
                    style: TextStyle(fontSize: 10.5, color: muted, height: 1.4),
                  ),
                  if (!_google.temClienteId) ...[
                    const SizedBox(height: 8),
                    TextField(
                      key: const ValueKey('google-cliente-id'),
                      controller: _clienteCtrl,
                      decoration: const InputDecoration(
                        labelText: 'ID do cliente OAuth (grátis)',
                        hintText: '123-abc.apps.googleusercontent.com',
                      ),
                    ),
                    const SizedBox(height: 2),
                    TextButton(
                      key: const ValueKey('google-ajuda'),
                      onPressed: () => unawaited(_abrirLink(urlConsoleGoogle)),
                      child: const Text('Onde obter o ID (grátis)'),
                    ),
                  ],
                  if (_erroCliente != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      _erroCliente!,
                      key: const ValueKey('google-cliente-erro'),
                      style: const TextStyle(
                          color: Color(0xFFFF8A80), fontSize: 11),
                    ),
                  ],
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    key: const ValueKey('google-conectar'),
                    onPressed: _processandoGoogle ? null : _conectarGoogle,
                    icon: const Icon(Icons.link_rounded, size: 18),
                    label: const Text('Conectar Google (opcional)'),
                  ),
                ]),
        ),
      ]),
    );
  }
}
