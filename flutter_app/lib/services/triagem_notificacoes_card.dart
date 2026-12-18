import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/aparelho.dart';
import '../core/triagem_notificacoes.dart';
import 'triagem_notificacoes_store.dart';

/// As regras da triagem na tela de notificações.
///
/// Dois interruptores e nada mais: modo noturno e “só urgente”. As palavras de
/// urgência e os remetentes silenciados ficam no núcleo, com um conjunto
/// padrão; editar essas listas fica para outro bloco, e a tela diz isso.
class TriagemNotificacoesCard extends StatefulWidget {
  const TriagemNotificacoesCard({
    super.key,
    this.regras,
    this.notificacoes = const [],
    this.store,
    this.agora,
  });

  /// Regras já carregadas; quando nulas, lê do armazenamento.
  final RegrasDaTriagem? regras;

  /// Lista atual, só para o resumo do que seria falado.
  final List<NotificacaoAparelho> notificacoes;

  final TriagemNotificacoesStore? store;

  /// Hora usada no resumo; nula usa o relógio do aparelho.
  final DateTime? agora;

  @override
  State<TriagemNotificacoesCard> createState() =>
      _TriagemNotificacoesCardState();
}

class _TriagemNotificacoesCardState extends State<TriagemNotificacoesCard> {
  late final TriagemNotificacoesStore _store =
      widget.store ?? TriagemNotificacoesStore();
  RegrasDaTriagem _regras = RegrasDaTriagem.padrao;
  bool _lido = false;

  @override
  void initState() {
    super.initState();
    if (widget.regras != null) {
      _regras = widget.regras!;
      _lido = true;
    } else {
      unawaited(_ler());
    }
  }

  Future<void> _ler() async {
    final regras = await _store.carregar();
    if (!mounted) return;
    setState(() {
      _regras = regras;
      _lido = true;
    });
  }

  Future<void> _mudar(RegrasDaTriagem novas) async {
    setState(() => _regras = novas);
    await _store.salvar(novas);
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final agora = widget.agora ?? DateTime.now();
    final noite = _regras.modoNoturno &&
        _lido &&
        TriagemNotificacoes.noPeriodoNoturno(agora, _regras);

    return Container(
      key: const ValueKey('triagem-notificacoes-card'),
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
              Icon(Icons.filter_alt_rounded, size: 18, color: cores.primary),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Triagem do que é falado',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'A lista continua inteira; isto decide só o que vira voz.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          Material(
            color: Colors.transparent,
            child: SwitchListTile(
              key: const ValueKey('triagem-modo-noturno'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('Modo noturno (22h–7h)'),
              subtitle: const Text('À noite, só o urgente é falado.'),
              value: _regras.modoNoturno,
              onChanged: _lido
                  ? (valor) => _mudar(_regras.copiarCom(modoNoturno: valor))
                  : null,
            ),
          ),
          Material(
            color: Colors.transparent,
            child: SwitchListTile(
              key: const ValueKey('triagem-so-urgente'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('Falar só o urgente'),
              subtitle: const Text('Vale o dia inteiro, não só à noite.'),
              value: _regras.soUrgente,
              onChanged: _lido
                  ? (valor) => _mudar(_regras.copiarCom(soUrgente: valor))
                  : null,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            TriagemNotificacoes.resumo(widget.notificacoes, _regras,
                agora: agora),
            key: const ValueKey('triagem-resumo'),
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: cores.onSurfaceVariant),
          ),
          if (noite) ...[
            const SizedBox(height: 2),
            Text(
              'Agora é período noturno: mensagem normal fica para depois.',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: cores.primary),
            ),
          ],
          const SizedBox(height: 4),
          Text(
            'Palavras de urgência: ${(_regras.palavrasUrgentes.toList()..sort()).take(5).join(', ')}… '
            'Silenciados: ${_regras.remetentesSilenciados.isEmpty ? 'nenhum' : _regras.remetentesSilenciados.length}.',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: cores.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
