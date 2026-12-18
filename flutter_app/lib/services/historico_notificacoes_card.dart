import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/historico_notificacoes.dart';
import 'historico_notificacoes_store.dart';

/// O histórico de notificações na tela do aparelho.
///
/// Mostra o resumo, deixa escolher 7, 14 ou 30 dias, ligar ou não o banco e
/// limpar o arquivo. A lista é curta de propósito: o resumo diz quantos itens
/// existem; aqui aparecem os quatro mais recentes.
class HistoricoNotificacoesCard extends StatefulWidget {
  const HistoricoNotificacoesCard({
    super.key,
    this.itens,
    this.regras,
    this.store,
    this.agora,
  });

  /// Itens já carregados; quando nulos, lê do arquivo.
  final List<ItemHistorico>? itens;

  /// Regras já carregadas; quando nulas, lê do arquivo.
  final RegrasDoHistorico? regras;

  final HistoricoNotificacoesStore? store;

  /// Hora usada no resumo; nula usa o relógio do aparelho.
  final DateTime? agora;

  @override
  State<HistoricoNotificacoesCard> createState() =>
      _HistoricoNotificacoesCardState();
}

class _HistoricoNotificacoesCardState extends State<HistoricoNotificacoesCard> {
  HistoricoNotificacoesStore? _store;
  List<ItemHistorico> _itens = const [];
  RegrasDoHistorico _regras = RegrasDoHistorico.padrao;
  bool _lido = false;
  String? _aviso;

  @override
  void initState() {
    super.initState();
    if (widget.itens != null) _itens = widget.itens!;
    if (widget.regras != null) _regras = widget.regras!;
    if (widget.itens != null && widget.regras != null) {
      _lido = true;
    } else {
      unawaited(_ler());
    }
  }

  /// O arquivo só é aberto quando a tela realmente precisa dele: em teste ou
  /// plataforma sem a pasta do app, a leitura falha e o cartão segue vazio.
  Future<HistoricoNotificacoesStore?> _abrirStore() async {
    if (_store != null) return _store;
    if (widget.store != null) return _store = widget.store;
    try {
      return _store = await HistoricoNotificacoesStore.abrir();
    } catch (_) {
      return null;
    }
  }

  Future<void> _ler() async {
    final store = await _abrirStore();
    if (store == null) {
      if (!mounted) return;
      setState(() => _lido = true);
      return;
    }
    try {
      final regras = widget.regras ?? await store.carregarRegras();
      final itens = widget.itens ?? await store.carregar();
      if (!mounted) return;
      setState(() {
        _regras = regras;
        _itens = itens;
        _lido = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _lido = true);
    }
  }

  Future<void> _salvar(RegrasDoHistorico novas) async {
    final reciclados =
        HistoricoNotificacoes.reciclar(_itens, novas, agora: _agora);
    setState(() {
      _regras = novas;
      _itens = reciclados;
      _aviso = null;
    });
    final store = await _abrirStore();
    if (store == null) {
      setState(() => _aviso = 'Sem a pasta do app: a escolha vale só agora.');
      return;
    }
    final salvou = await store.salvarRegras(novas);
    if (!mounted || salvou) return;
    setState(() => _aviso = 'Não foi possível gravar no aparelho.');
  }

  Future<void> _limpar() async {
    setState(() {
      _itens = const [];
      _aviso = null;
    });
    final store = await _abrirStore();
    if (store == null) return;
    final limpou = await store.limpar();
    if (!mounted || limpou) return;
    setState(() => _aviso = 'Não foi possível apagar o arquivo.');
  }

  DateTime get _agora => widget.agora ?? DateTime.now();

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final recentes = _itens.take(4).toList();

    return Container(
      key: const ValueKey('historico-notificacoes-card'),
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: cores.surfaceContainerHighest.withValues(alpha: .35),
        border: Border.all(color: cores.outlineVariant.withValues(alpha: .5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.history_rounded, size: 18, color: cores.primary),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Histórico de notificações',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'O que chegou fica guardado neste aparelho; nada sai dele.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final dias in RegrasDoHistorico.diasValidos)
                ChoiceChip(
                  key: ValueKey('historico-dias-$dias'),
                  label: Text('$dias dias'),
                  selected: _regras.dias == dias,
                  onSelected: _lido
                      ? (_) => _salvar(_regras.copiarCom(dias: dias))
                      : null,
                ),
            ],
          ),
          Material(
            color: Colors.transparent,
            child: SwitchListTile(
              key: const ValueKey('historico-bancos'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('Guardar notificações de banco'),
              subtitle: const Text('Desligado, banco fica fora do histórico.'),
              value: _regras.guardarBancos,
              onChanged: _lido
                  ? (valor) =>
                      _salvar(_regras.copiarCom(guardarBancos: valor))
                  : null,
            ),
          ),
          Text(
            HistoricoNotificacoes.resumo(_itens, _regras, agora: _agora),
            key: const ValueKey('historico-resumo'),
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: cores.onSurfaceVariant),
          ),
          const SizedBox(height: 6),
          if (recentes.isEmpty)
            Text(
              'Nada guardado ainda. “Ler de novo”, no topo, guarda o que chegou.',
              key: const ValueKey('historico-vazio'),
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: cores.onSurfaceVariant),
            )
          else
            for (var i = 0; i < recentes.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '${recentes[i].app}: ${recentes[i].titulo} '
                  '${recentes[i].texto}'.trim(),
                  key: ValueKey('historico-item-$i'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
          if (_aviso != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                _aviso!,
                key: const ValueKey('historico-aviso'),
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: cores.error),
              ),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              key: const ValueKey('historico-limpar'),
              onPressed: (_lido && _itens.isNotEmpty) ? _limpar : null,
              child: const Text('Limpar histórico'),
            ),
          ),
        ],
      ),
    );
  }
}
