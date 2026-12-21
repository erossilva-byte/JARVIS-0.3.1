import 'package:material_ui/material_ui.dart';

import '../core/agente_trabalho.dart';
import '../core/tarefas.dart';
import '../ui_common.dart';
import 'agenda_service.dart';
import 'agente_trabalho_service.dart';
import 'aparelho_service.dart';
import 'hermes_page.dart';
import 'tarefas_store.dart';

/// Central do agente de trabalho: pede em texto, marca tarefas, vê o que é
/// importante, prepara e-mail e manda trabalho difícil para o Hermes.
///
/// O agente não lê a caixa de entrada inteira nem envia e-mail sozinho. Ele lê
/// as notificações autorizadas no Android (inclusive as do Gmail) e abre o app
/// de e-mail com o rascunho pronto; a pessoa confere e confirma o envio.
class AgenteTrabalhoPage extends StatefulWidget {
  const AgenteTrabalhoPage({
    super.key,
    this.store,
    this.aparelho,
    this.agenda,
    this.responder,
  });

  final TarefasStore? store;
  final AparelhoService? aparelho;
  final AgendaService? agenda;
  final Future<String> Function(List<Map<String, String>> mensagens)? responder;

  @override
  State<AgenteTrabalhoPage> createState() => _AgenteTrabalhoPageState();
}

class _AgenteTrabalhoPageState extends State<AgenteTrabalhoPage> {
  final _pedido = TextEditingController();
  final _tituloTarefa = TextEditingController();
  final _emailPara = TextEditingController();
  final _emailAssunto = TextEditingController();
  final _emailCorpo = TextEditingController();

  AgenteTrabalhoService? _servico;
  ResumoDeTrabalho? _resumo;
  bool _carregando = true;
  bool _executando = false;
  bool _notificacoesDisponiveis = false;
  String _avisoNotificacoes = '';
  String _erro = '';
  String _mensagem = '';
  bool _mensagemOk = true;
  PrioridadeTarefa _prioridade = PrioridadeTarefa.normal;
  String _prazoTarefa = 'sem';

  @override
  void initState() {
    super.initState();
    _preparar();
  }

  @override
  void dispose() {
    _pedido.dispose();
    _tituloTarefa.dispose();
    _emailPara.dispose();
    _emailAssunto.dispose();
    _emailCorpo.dispose();
    super.dispose();
  }

  Future<void> _preparar() async {
    try {
      final store = widget.store ?? await TarefasStore.abrir();
      _servico = AgenteTrabalhoService(
        store: store,
        aparelho: widget.aparelho,
        agenda: widget.agenda,
        responder: widget.responder,
      );
      await _atualizar();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _carregando = false;
        _erro = 'Não foi possível abrir as tarefas deste aparelho.';
      });
    }
  }

  Future<void> _atualizar() async {
    final servico = _servico;
    if (servico == null) return;
    if (mounted) setState(() => _carregando = true);
    try {
      final dados = await servico.carregarTrabalho();
      if (!mounted) return;
      setState(() {
        _resumo = dados.resumo;
        _notificacoesDisponiveis = dados.notificacoesDisponiveis;
        _avisoNotificacoes = dados.aviso;
        _carregando = false;
        _erro = '';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _carregando = false;
        _erro = 'Não foi possível carregar o trabalho de agora.';
      });
    }
  }

  void _mostrar(ResultadoAgenteTrabalho resultado) {
    if (!mounted) return;
    setState(() {
      _mensagem = resultado.mensagem;
      _mensagemOk = resultado.ok;
    });
  }

  Future<void> _executarPedido() async {
    final servico = _servico;
    if (servico == null || _executando) return;
    final texto = _pedido.text.trim();
    if (texto.isEmpty) {
      setState(() {
        _mensagem = 'Escreva o que você quer que o agente faça.';
        _mensagemOk = false;
      });
      return;
    }
    setState(() {
      _executando = true;
      _mensagem = '';
    });
    final resultado = await servico.executarPedido(texto);
    if (!mounted) return;
    setState(() => _executando = false);
    _mostrar(resultado);
    await _atualizar();
  }

  Future<void> _salvarTarefa() async {
    final servico = _servico;
    if (servico == null) return;
    final agora = DateTime.now();
    DateTime? prazo;
    if (_prazoTarefa == 'hoje') {
      prazo = DateTime(agora.year, agora.month, agora.day, 18);
    } else if (_prazoTarefa == 'amanha') {
      final dia = agora.add(const Duration(days: 1));
      prazo = DateTime(dia.year, dia.month, dia.day, 9);
    }
    final resultado = await servico.criarTarefa(
      titulo: _tituloTarefa.text,
      prazo: prazo,
      prioridade: _prioridade,
    );
    if (resultado.ok) _tituloTarefa.clear();
    _mostrar(resultado);
    await _atualizar();
  }

  Future<void> _alternarTarefa(Tarefa tarefa) async {
    final servico = _servico;
    if (servico == null) return;
    final resultado =
        await servico.alternarTarefa(tarefa, !tarefa.feita);
    _mostrar(resultado);
    await _atualizar();
  }

  Future<void> _prepararEmail() async {
    final servico = _servico;
    if (servico == null) return;
    final resultado = await servico.prepararEmail(
      destinatario: _emailPara.text,
      assunto: _emailAssunto.text,
      corpo: _emailCorpo.text,
    );
    _mostrar(resultado);
  }

  Future<void> _abrirHermes() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => HermesPage(textoInicial: _pedido.text),
    ));
    await _atualizar();
  }

  Widget _bloco(String titulo, List<Widget> filhos) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cyan.withValues(alpha: .12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Eyebrow(titulo),
          const SizedBox(height: 8),
          ...filhos,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final resumo = _resumo;
    final corTexto = Theme.of(context).colorScheme.onSurface;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Agente de trabalho', style: TextStyle(fontSize: 15)),
        actions: [
          IconButton(
            key: const ValueKey('agente-atualizar'),
            onPressed: _carregando ? null : _atualizar,
            icon: const Icon(Icons.refresh_rounded, size: 20),
            tooltip: 'Atualizar',
          ),
        ],
      ),
      body: _carregando && resumo == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'O agente marca e analisa tarefas, mostra notificações e '
                  'e-mails importantes, pesquisa na internet e responde com as '
                  'fontes lidas, prepara o e-mail para você confirmar e executa '
                  'trabalhos difíceis com o provedor de IA.',
                  style: TextStyle(fontSize: 11, color: muted, height: 1.35),
                ),
                const SizedBox(height: 12),
                if (_erro.isNotEmpty) ...[
                  Text(_erro,
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFFFF8A80))),
                  const SizedBox(height: 8),
                ],
                _bloco('PEDIDO PARA O AGENTE', [
                  TextField(
                    key: const ValueKey('agente-pedido'),
                    controller: _pedido,
                    maxLines: 3,
                    style: const TextStyle(fontSize: 12),
                    decoration: const InputDecoration(
                      hintText: 'Ex.: marcar tarefa: enviar relatório amanhã às '
                          '10h, prioridade alta',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(
                      child: FilledButton.icon(
                        key: const ValueKey('agente-executar-pedido'),
                        onPressed: _executando ? null : _executarPedido,
                        icon: _executando
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.auto_awesome_rounded, size: 18),
                        label: Text(_executando
                            ? 'Executando...'
                            : 'Executar pedido'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      key: const ValueKey('agente-abrir-hermes'),
                      onPressed: _abrirHermes,
                      child: const Text('Hermes'),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  Text(
                    'Exemplos: “marcar tarefa: ligar para o cliente hoje às '
                    '15h, urgente”; “verificar notificações e tarefas '
                    'importantes”; “pesquise sobre energia solar no Brasil e '
                    'mostre as fontes”; “enviar e-mail para ana@empresa.com '
                    'assunto: Proposta texto: Segue a proposta revisada.”',
                    style: TextStyle(fontSize: 10, color: muted, height: 1.3),
                  ),
                ]),
                if (_mensagem.isNotEmpty)
                  Container(
                    key: const ValueKey('agente-mensagem'),
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: (_mensagemOk ? cyan : const Color(0xFFFF8A80))
                          .withValues(alpha: .08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: (_mensagemOk
                                  ? cyan
                                  : const Color(0xFFFF8A80))
                              .withValues(alpha: .30)),
                    ),
                    child: SelectableText(
                      _mensagem,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: _mensagemOk ? corTexto : const Color(0xFFFF8A80),
                      ),
                    ),
                  ),
                _bloco('TAREFAS IMPORTANTES', [
                  if (resumo == null || resumo.totalPendentes == 0)
                    Text('Nenhuma tarefa pendente.',
                        style: TextStyle(fontSize: 11, color: muted))
                  else ...[
                    Text(
                      '${resumo.totalPendentes} pendente(s)'
                      '${resumo.atrasadas > 0 ? ' · ${resumo.atrasadas} atrasada(s)' : ''}',
                      style: TextStyle(fontSize: 11, color: muted),
                    ),
                    const SizedBox(height: 6),
                    for (final item in resumo.tarefas)
                      Container(
                        key: ValueKey('agente-tarefa-${item.tarefa.id}'),
                        margin: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Checkbox(
                              key: ValueKey(
                                  'agente-tarefa-feita-${item.tarefa.id}'),
                              value: item.tarefa.feita,
                              onChanged: (_) => _alternarTarefa(item.tarefa),
                            ),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.tarefa.titulo,
                                      style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${item.analise.resumo} '
                                      '(${item.tarefa.prazoRotulo})',
                                      style: TextStyle(
                                          fontSize: 10,
                                          color: muted,
                                          height: 1.3),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ]),
                _bloco('NOTIFICAÇÕES E E-MAILS IMPORTANTES', [
                  if (!_notificacoesDisponiveis)
                    Text(
                      _avisoNotificacoes.isNotEmpty
                          ? _avisoNotificacoes
                          : 'Sem acesso às notificações. Autorize a leitura em '
                              'Aparelho para o agente ver e-mails e avisos '
                              'importantes que aparecem na barra.',
                      style: TextStyle(
                          fontSize: 11, color: muted, height: 1.35),
                    )
                  else if (resumo == null || resumo.notificacoes.isEmpty)
                    Text(
                      'Nenhuma notificação importante entre as lidas.',
                      style: TextStyle(fontSize: 11, color: muted),
                    )
                  else
                    for (final n in resumo.notificacoes)
                      Container(
                        key: ValueKey(
                            'agente-notificacao-${n.original.hora.millisecondsSinceEpoch}-${n.resumo.hashCode}'),
                        margin: const EdgeInsets.only(bottom: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(n.resumo,
                                style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    height: 1.3)),
                            const SizedBox(height: 2),
                            Text(
                              'Prioridade ${n.prioridade.rotulo.toLowerCase()} '
                              '· motivo: ${n.motivo}',
                              style: TextStyle(
                                  fontSize: 10, color: muted),
                            ),
                          ],
                        ),
                      ),
                ]),
                _bloco('MARCAR TAREFA', [
                  TextField(
                    key: const ValueKey('agente-tarefa-titulo'),
                    controller: _tituloTarefa,
                    style: const TextStyle(fontSize: 12),
                    decoration: const InputDecoration(
                        labelText: 'O que precisa ser feito?'),
                  ),
                  const SizedBox(height: 8),
                  Text('Prioridade',
                      style: TextStyle(fontSize: 10, color: muted)),
                  const SizedBox(height: 4),
                  Wrap(spacing: 8, children: [
                    for (final p in PrioridadeTarefa.values)
                      ChoiceChip(
                        key: ValueKey('agente-prioridade-${p.name}'),
                        label: Text(p.rotulo),
                        selected: _prioridade == p,
                        onSelected: (_) => setState(() => _prioridade = p),
                      ),
                  ]),
                  const SizedBox(height: 8),
                  Text('Prazo',
                      style: TextStyle(fontSize: 10, color: muted)),
                  const SizedBox(height: 4),
                  Wrap(spacing: 8, children: [
                    for (final opcao in const [
                      MapEntry('sem', 'Sem prazo'),
                      MapEntry('hoje', 'Hoje, 18h'),
                      MapEntry('amanha', 'Amanhã, 9h'),
                    ])
                      ChoiceChip(
                        key: ValueKey('agente-prazo-${opcao.key}'),
                        label: Text(opcao.value),
                        selected: _prazoTarefa == opcao.key,
                        onSelected: (_) =>
                            setState(() => _prazoTarefa = opcao.key),
                      ),
                  ]),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    key: const ValueKey('agente-tarefa-salvar'),
                    onPressed: _salvarTarefa,
                    icon: const Icon(Icons.add_task_rounded, size: 18),
                    label: const Text('Marcar tarefa'),
                  ),
                ]),
                _bloco('PREPARAR E-MAIL', [
                  Text(
                    'O agente abre o app de e-mail com os campos preenchidos. '
                    'Ele não envia sozinho: você confere e toca em Enviar.',
                    style:
                        TextStyle(fontSize: 10, color: muted, height: 1.3),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const ValueKey('agente-email-para'),
                    controller: _emailPara,
                    keyboardType: TextInputType.emailAddress,
                    style: const TextStyle(fontSize: 12),
                    decoration: const InputDecoration(
                        labelText: 'Destinatário', hintText: 'nome@empresa.com'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const ValueKey('agente-email-assunto'),
                    controller: _emailAssunto,
                    style: const TextStyle(fontSize: 12),
                    decoration: const InputDecoration(labelText: 'Assunto'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const ValueKey('agente-email-corpo'),
                    controller: _emailCorpo,
                    maxLines: 4,
                    style: const TextStyle(fontSize: 12),
                    decoration: const InputDecoration(labelText: 'Texto'),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    key: const ValueKey('agente-email-abrir'),
                    onPressed: _prepararEmail,
                    icon: const Icon(Icons.mail_outline_rounded, size: 18),
                    label: const Text('Abrir e-mail para revisar'),
                  ),
                ]),
                OutlinedButton.icon(
                  key: const ValueKey('agente-trabalho-dificil'),
                  onPressed: _abrirHermes,
                  icon: const Icon(Icons.psychology_alt_rounded, size: 18),
                  label: const Text('Abrir trabalho difícil no Hermes'),
                ),
              ],
            ),
    );
  }
}
