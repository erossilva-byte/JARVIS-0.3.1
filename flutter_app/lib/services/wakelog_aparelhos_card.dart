import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/medicao_ativacao.dart';
import '../core/persona.dart';
import '../core/wakelog_aparelhos.dart';
import 'aparelho_do_teste_store.dart';
import 'medicao_ativacao_store.dart';

/// O teste da palavra de ativação em dois aparelhos, na tela de ativação.
///
/// O roteiro pede o `WakeLog` e a medição da taxa de erro em dois celulares.
/// O cartão de medição acima já conta as tentativas; aqui a pessoa **nomeia**
/// o aparelho em que está e vê os dois lado a lado.
///
/// O nome vale para as próximas tentativas do cartão de medição. A comparação
/// não escolhe vencedor com amostra curta, nem trata tentativa sem nome como
/// um segundo aparelho.
class WakelogAparelhosCard extends StatefulWidget {
  const WakelogAparelhosCard({
    super.key,
    this.persona,
    this.medicaoStore,
    this.aparelhoStore,
  });

  /// Persona em vigor; quando nula, lê `PersonaAtiva.atual`.
  final Persona? persona;

  /// Armazenamentos injetáveis no teste.
  final MedicaoAtivacaoStore? medicaoStore;
  final AparelhoDoTesteStore? aparelhoStore;

  @override
  State<WakelogAparelhosCard> createState() => _WakelogAparelhosCardState();
}

class _WakelogAparelhosCardState extends State<WakelogAparelhosCard> {
  late final MedicaoAtivacaoStore _medicaoStore =
      widget.medicaoStore ?? MedicaoAtivacaoStore();
  late final AparelhoDoTesteStore _aparelhoStore =
      widget.aparelhoStore ?? AparelhoDoTesteStore();
  final TextEditingController _nome = TextEditingController();

  MedicaoDaAtivacao _medicao = MedicaoDaAtivacao.vazia;
  bool _lido = false;
  bool _salvando = false;
  String _aviso = '';

  @override
  void initState() {
    super.initState();
    unawaited(_ler());
  }

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  Future<void> _ler() async {
    final medicao = await _medicaoStore.carregar();
    final aparelho = await _aparelhoStore.carregar();
    if (!mounted) return;
    setState(() {
      _medicao = medicao;
      _lido = true;
      _nome.text = aparelho;
    });
  }

  Future<void> _salvarNome() async {
    if (_salvando) return;
    final bruto = _nome.text.trim();
    if (bruto.isEmpty) {
      setState(() => _aviso =
          'Dê um nome ao aparelho antes de continuar o teste.');
      return;
    }
    setState(() {
      _salvando = true;
      _aviso = '';
    });
    final gravado = await _aparelhoStore.salvar(bruto);
    if (!mounted) return;
    setState(() {
      _salvando = false;
      _nome.text = gravado;
      _aviso = gravado.isEmpty
          ? 'Não foi possível gravar o nome neste aparelho.'
          : 'Nome gravado: $gravado. As próximas tentativas do cartão de '
              'medição entram com este nome.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final persona = widget.persona ?? PersonaAtiva.atual;
    final medidas = WakelogDeAparelhos.medir(_medicao.falas, persona);

    return Container(
      key: const ValueKey('wakelog-aparelhos-card'),
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: cores.surfaceContainerHighest.withValues(alpha: .45),
        border: Border.all(color: cores.outlineVariant.withValues(alpha: .6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.devices_other_rounded, size: 20, color: cores.primary),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Teste em dois aparelhos',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Dê um nome a este celular, faça as 50 tentativas e repita no '
            'segundo aparelho, com o mesmo ambiente. Quem diz se o detector '
            'acordou é você — o app não adivinha o que foi falado.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          TextField(
            key: const ValueKey('wakelog-aparelho-nome'),
            controller: _nome,
            maxLength: WakelogDeAparelhos.limiteDoNome,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _salvarNome(),
            decoration: const InputDecoration(
              labelText: 'Nome deste aparelho',
              hintText: 'Ex.: Moto G do João',
              isDense: true,
              border: OutlineInputBorder(),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              key: const ValueKey('wakelog-aparelho-salvar'),
              onPressed: _salvando ? null : _salvarNome,
              icon: const Icon(Icons.save_rounded, size: 18),
              label: const Text('Gravar nome'),
            ),
          ),
          if (_aviso.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _aviso,
                key: const ValueKey('wakelog-aviso'),
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: cores.onSurfaceVariant),
              ),
            ),
          const SizedBox(height: 10),
          if (!_lido)
            Text(
              'Lendo as tentativas gravadas…',
              style: Theme.of(context).textTheme.bodySmall,
            )
          else if (medidas.isNotEmpty) ...[
            for (var i = 0; i < medidas.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  medidas[i].resumo,
                  key: ValueKey('wakelog-linha-$i'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: 6),
          ],
          Text(
            WakelogDeAparelhos.comparacao(_medicao.falas, persona),
            key: const ValueKey('wakelog-resumo'),
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: cores.onSurfaceVariant),
          ),
          const SizedBox(height: 6),
          Text(
            'A comparação usa os dois primeiros aparelhos medidos e exige '
            '${WakelogDeAparelhos.minimoPorAparelho} falas em cada um. '
            'Falso positivo continua fora desta conta: ele fica no registro '
            'de disparos.',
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
