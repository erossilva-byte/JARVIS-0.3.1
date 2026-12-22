import 'package:material_ui/material_ui.dart';

import '../core/agente_persistente.dart';
import '../ui_common.dart';
import 'agente_persistente_store.dart';

/// Planos persistentes da Fase 4: continuam do ponto onde pararam depois de
/// fechar o app, mostram o estado de cada passo, tentam de novo com limite e
/// têm parar tudo e retomar.
class TarefasPersistentesPage extends StatefulWidget {
  const TarefasPersistentesPage({super.key, this.store});

  final AgentePersistenteStore? store;

  @override
  State<TarefasPersistentesPage> createState() =>
      _TarefasPersistentesPageState();
}

class _TarefasPersistentesPageState extends State<TarefasPersistentesPage> {
  AgentePersistenteStore? _store;
  List<PlanoPersistente> _planos = const [];
  bool _carregando = true;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      final store = widget.store ?? await AgentePersistenteStore.abrir();
      if (!mounted) return;
      setState(() {
        _store = store;
        _planos = store.listar();
        _carregando = false;
        _erro = null;
      });
    } catch (erro) {
      if (!mounted) return;
      setState(() {
        _erro = 'Não consegui abrir os planos persistentes: $erro';
        _carregando = false;
      });
    }
  }

  void _snack(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  Future<void> _aplicar(
    PlanoPersistente plano,
    PlanoPersistente Function(PlanoPersistente) transformacao,
    String sucesso,
  ) async {
    final store = _store;
    if (store == null) return;
    final ok = await store.salvar(transformacao(plano));
    _snack(ok ? sucesso : 'Não foi possível gravar o plano neste aparelho.');
    await _carregar();
  }

  Future<void> _pararTudo() async {
    final store = _store;
    if (store == null) return;
    final parados = await store.pararTodos();
    _snack(parados > 0
        ? '$parados plano(s) parado(s). O ponto onde parou foi guardado.'
        : 'Nenhum plano ativo para parar.');
    await _carregar();
  }

  Future<void> _novoPlano() async {
    final titulo = TextEditingController();
    final passos = TextEditingController();
    final criar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Novo plano', style: TextStyle(fontSize: 15)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            key: const ValueKey('plano-titulo'),
            controller: titulo,
            autofocus: true,
            style: const TextStyle(fontSize: 12),
            decoration: const InputDecoration(labelText: 'Título'),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('plano-passos'),
            controller: passos,
            maxLines: 4,
            style: const TextStyle(fontSize: 12),
            decoration: const InputDecoration(
              labelText: 'Passos (um por linha)',
              hintText: 'Pesquisar\nResumir\nEnviar',
            ),
          ),
        ]),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const ValueKey('plano-criar'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Criar'),
          ),
        ],
      ),
    );
    if (criar != true) return;
    final linhas = passos.text
        .split(RegExp(r'\n'))
        .map((linha) => linha.trim())
        .where((linha) => linha.isNotEmpty)
        .toList();
    final agora = DateTime.now();
    final plano = criarPlano(
      id: 'plano_${agora.microsecondsSinceEpoch}',
      titulo: titulo.text.trim().isEmpty ? 'Plano sem título' : titulo.text.trim(),
      passos: [
        for (var i = 0; i < linhas.length; i++)
          PassoPlano(id: 'p${i + 1}', titulo: linhas[i]),
      ],
      agora: agora,
    );
    final erro = validarPlano(plano);
    if (erro != null) {
      _snack(erro);
      return;
    }
    final store = _store;
    if (store == null) return;
    final ok = await store.salvar(plano);
    _snack(ok
        ? 'Plano criado e guardado neste aparelho.'
        : 'Não foi possível gravar o plano.');
    await _carregar();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Planos persistentes',
            style: TextStyle(fontSize: 15)),
        actions: [
          IconButton(
            key: const ValueKey('planos-parar-tudo'),
            tooltip: 'Parar tudo',
            onPressed: _planos.isEmpty ? null : _pararTudo,
            icon: const Icon(Icons.stop_circle_outlined, size: 20),
          ),
        ],
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _erro != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Text(_erro!,
                        style: const TextStyle(
                            fontSize: 12, color: Color(0xFFFF8A80))),
                  ),
                )
              : ListView(padding: const EdgeInsets.all(16), children: [
                  const Eyebrow('FASE 4 · AGENTE PERSISTENTE'),
                  const SizedBox(height: 7),
                  Text(
                    'Planos de várias etapas que sobrevivem a fechar e abrir o app. '
                    'O JARVIS só avisa quando houver resultado, bloqueio ou decisão sua; '
                    'o botão de parar tudo guarda o ponto onde parou.',
                    style: TextStyle(color: muted, fontSize: 11, height: 1.45),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    key: const ValueKey('plano-novo'),
                    onPressed: _novoPlano,
                    icon: const Icon(Icons.add_task_rounded, size: 18),
                    label: const Text('Novo plano'),
                  ),
                  const SizedBox(height: 14),
                  if (_planos.isEmpty)
                    Text('Nenhum plano ainda.',
                        style: TextStyle(fontSize: 11, color: muted))
                  else
                    for (final plano in _planos) _cartaoPlano(plano),
                ]),
    );
  }

  Widget _cartaoPlano(PlanoPersistente plano) {
    final proximo = plano.proximoPasso;
    return Container(
      key: ValueKey('plano-${plano.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
            color: plano.parado
                ? const Color(0xFFFFC66D).withValues(alpha: .35)
                : cyan.withValues(alpha: .14)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(plano.titulo,
                style: const TextStyle(
                    fontSize: 12.5, fontWeight: FontWeight.w600)),
          ),
          Text(
            plano.parado ? 'Parado' : plano.estado.rotulo,
            style: TextStyle(
              fontSize: 10.5,
              color: plano.parado
                  ? const Color(0xFFFFC66D)
                  : plano.estado == EstadoPlano.concluido
                      ? const Color(0xFF64E6B1)
                      : plano.estado == EstadoPlano.bloqueado
                          ? const Color(0xFFFF8A80)
                          : cyan,
              fontWeight: FontWeight.w600,
            ),
          ),
        ]),
        const SizedBox(height: 3),
        Text(
          '${plano.concluidos} de ${plano.total} passo(s) concluído(s)'
          '${plano.tentativas > 0 ? ' · ${plano.tentativas}/${plano.maxTentativas} tentativa(s)' : ''}',
          style: TextStyle(fontSize: 10, color: muted),
        ),
        const SizedBox(height: 8),
        for (final passo in plano.passos)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(
                passo.estado == EstadoPlano.concluido
                    ? Icons.check_circle_outline_rounded
                    : passo.estado == EstadoPlano.bloqueado
                        ? Icons.error_outline_rounded
                        : passo.estado == EstadoPlano.emAndamento
                            ? Icons.play_circle_outline_rounded
                            : Icons.radio_button_unchecked_rounded,
                size: 15,
                color: passo.estado == EstadoPlano.concluido
                    ? const Color(0xFF64E6B1)
                    : passo.estado == EstadoPlano.bloqueado
                        ? const Color(0xFFFF8A80)
                        : muted,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(passo.titulo,
                          style: const TextStyle(fontSize: 11)),
                      Text(
                        '${passo.estado.rotulo}'
                        '${passo.tentativas > 0 ? ' · ${passo.tentativas} tentativa(s)' : ''}'
                        '${passo.ultimoErro.isNotEmpty ? ' · ${passo.ultimoErro}' : ''}',
                        style: TextStyle(fontSize: 9.5, color: muted),
                      ),
                    ]),
              ),
            ]),
          ),
        if (plano.estado == EstadoPlano.bloqueado && !plano.parado)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Bloqueado: falta sua resposta ou permissão. '
              'Tente de novo ou retome quando quiser.',
              style: TextStyle(fontSize: 10, color: muted),
            ),
          ),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 6, children: [
          if (!plano.parado && !plano.estado.terminado) ...[
            if (proximo != null && proximo.estado == EstadoPlano.pendente)
              OutlinedButton.icon(
                key: ValueKey('plano-iniciar-${plano.id}'),
                onPressed: () => _aplicar(
                    plano, (p) => iniciarPlano(p), 'Plano em andamento.'),
                icon: const Icon(Icons.play_arrow_rounded, size: 16),
                label: const Text('Iniciar'),
              ),
            if (proximo != null) ...[
              FilledButton.icon(
                key: ValueKey('plano-concluir-${plano.id}'),
                onPressed: () => _aplicar(
                    plano,
                    (p) => marcarPasso(p, proximo.id, EstadoPlano.concluido),
                    'Passo concluído.'),
                icon: const Icon(Icons.check_rounded, size: 16),
                label: const Text('Concluir passo'),
              ),
              OutlinedButton.icon(
                key: ValueKey('plano-travar-${plano.id}'),
                onPressed: () => _aplicar(
                    plano,
                    (p) => marcarPasso(p, proximo.id, EstadoPlano.bloqueado,
                        erro: 'Aguardando você.'),
                    'Passo bloqueado; o JARVIS espera sua resposta.'),
                icon: const Icon(Icons.pause_circle_outline_rounded, size: 16),
                label: const Text('Travar'),
              ),
            ],
            TextButton.icon(
              key: ValueKey('plano-parar-${plano.id}'),
              onPressed: () => _aplicar(
                  plano, (p) => pararTudo(p), 'Plano parado; ponto guardado.'),
              icon: const Icon(Icons.stop_rounded, size: 16),
              label: const Text('Parar'),
            ),
          ],
          if (plano.parado)
            FilledButton.icon(
              key: ValueKey('plano-retomar-${plano.id}'),
              onPressed: () => _aplicar(
                  plano, (p) => retomarPlano(p), 'Plano retomado do ponto onde parou.'),
              icon: const Icon(Icons.replay_rounded, size: 16),
              label: const Text('Retomar'),
            ),
          if (plano.estado == EstadoPlano.bloqueado && !plano.parado) ...[
            FilledButton.icon(
              key: ValueKey('plano-tentar-${plano.id}'),
              onPressed: () => _aplicar(
                  plano, (p) => tentarNovamente(p), 'Nova tentativa iniciada.'),
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Tentar de novo'),
            ),
            OutlinedButton.icon(
              key: ValueKey('plano-retomar-${plano.id}'),
              onPressed: () => _aplicar(
                  plano, (p) => retomarPlano(p), 'Plano retomado do ponto onde parou.'),
              icon: const Icon(Icons.replay_rounded, size: 16),
              label: const Text('Retomar'),
            ),
          ],
        ]),
      ]),
    );
  }
}
