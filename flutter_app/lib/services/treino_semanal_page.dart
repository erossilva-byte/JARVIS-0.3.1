import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/academia.dart';
import '../core/treino_semanal.dart';
import '../ui_common.dart';
import 'academia_store.dart';
import 'estudo_page.dart';
import 'treino_semanal_store.dart';

/// Aba Treinos do modo Personal: plano semanal completo, edição, remoção,
/// sugestão, análise local e novo treino inspirado. Guarda no aparelho.
class TreinoSemanalPage extends StatefulWidget {
  const TreinoSemanalPage({super.key, this.onVoltar});

  /// Botão de voltar (quando a tela está embutida na tela principal).
  final VoidCallback? onVoltar;

  @override
  State<TreinoSemanalPage> createState() => _TreinoSemanalPageState();
}

class _TreinoSemanalPageState extends State<TreinoSemanalPage> {
  PlanoTreinoSemanal? _plano;
  AnaliseTreino? _analise;
  String _status = '';
  bool _carregado = false;

  @override
  void initState() {
    super.initState();
    unawaited(_carregar());
  }

  Future<void> _carregar() async {
    final plano = await TreinoSemanalStore.carregar();
    if (!mounted) return;
    setState(() {
      _plano = plano;
      _carregado = true;
    });
  }

  Future<void> _salvar(PlanoTreinoSemanal plano, {String? status, bool limparAnalise = true}) async {
    await TreinoSemanalStore.salvar(plano);
    if (!mounted) return;
    setState(() {
      _plano = plano;
      if (limparAnalise) _analise = null;
      if (status != null) _status = status;
    });
  }

  void _montar(String objetivo) {
    final plano = montarTreinoSemanal(objetivo);
    unawaited(_salvar(plano, status: 'Treino semanal montado. ${trechosTreinoSemanal(plano)}'));
  }

  void _analisar() {
    final plano = _plano;
    if (plano == null) {
      setState(() => _status = 'Monte um treino semanal primeiro.');
      return;
    }
    final a = analisarTreinoSemanal(plano);
    setState(() {
      _analise = a;
      _status = a.resumo;
    });
  }

  void _inspirado() {
    final plano = _plano;
    if (plano == null || !plano.dias.any((d) => !d.descanso)) {
      setState(() => _status = 'Monte um treino semanal primeiro para eu criar um treino inspirado nele.');
      return;
    }
    final novo = montarTreinoInspirado(plano);
    unawaited(_salvar(novo,
        status: 'Montei um novo treino inspirado no seu. ${trechosTreinoSemanal(novo)}'));
  }

  void _voltarAnterior() {
    final plano = _plano;
    final anterior = plano == null ? null : voltarTreinoAnterior(plano);
    if (anterior == null) return;
    unawaited(_salvar(anterior, status: 'Voltei ao treino anterior.'));
  }

  /// P12: troca o treino de hoje para outro dia do plano (vale só hoje).
  void _trocarHoje(PlanoTreinoSemanal plano, String dia) {
    final r = trocarTreinoDeHojeSemanal(plano, dia, DateTime.now());
    if (!r.ok) {
      setState(() => _status = r.mensagem);
      return;
    }
    unawaited(_salvar(r.plano, status: r.mensagem));
  }

  /// P12: abre a sessão da Academia com os exercícios do dia de hoje.
  Future<void> _abrirHoje(PlanoTreinoSemanal plano, TreinoDeHoje hoje) async {
    if (hoje.descanso) return;
    final sessao = criarSessaoDoDiaTreino(plano, hoje.dia);
    if (sessao == null) {
      setState(() => _status = 'Esse dia não tem exercícios para abrir.');
      return;
    }
    await AcademiaStore.salvar(sessao);
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => const EstudoPage(iniciarEmAcademia: true)));
  }

  @override
  Widget build(BuildContext context) {
    final plano = _plano;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
      children: [
        Row(children: [
          if (widget.onVoltar != null)
            IconButton(
              key: const ValueKey('treino-fechar'),
              tooltip: 'Voltar à Central',
              onPressed: widget.onVoltar,
              icon: Icon(Icons.arrow_back_rounded, color: cyan),
            ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('MODO PERSONAL · TREINOS',
                  style: TextStyle(
                      color: cyan, fontSize: 9, letterSpacing: 1.8, fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(plano == null ? 'Treinos da semana' : 'Treino de ${plano.objetivo}',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w300)),
            ]),
          ),
        ]),
        const SizedBox(height: 8),
        Text(
            'Monte um treino semanal completo, edite horários e intervalos, troque exercícios, '
            'monte o seu próprio e peça uma análise ou um treino inspirado. Tudo fica guardado no aparelho.',
            style: TextStyle(color: muted, fontSize: 11, height: 1.45)),
        const SizedBox(height: 12),
        if (plano == null || !plano.dias.any((d) => !d.descanso)) ...[
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton(
              key: const ValueKey('treino-criar-perder-peso'),
              onPressed: () => _montar('perder peso'),
              child: const Text('Treino para perder peso'),
            ),
            FilledButton.tonal(
              key: const ValueKey('treino-criar-calistenia'),
              onPressed: () => _montar('calistenia'),
              child: const Text('Treino de calistenia'),
            ),
          ]),
          const SizedBox(height: 8),
        ],
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (plano != null && plano.dias.any((d) => !d.descanso)) ...[
            FilledButton.tonalIcon(
              key: const ValueKey('treino-analisar'),
              onPressed: _analisar,
              icon: const Icon(Icons.fact_check_rounded, size: 16),
              label: const Text('Analisar treino'),
            ),
            FilledButton.tonalIcon(
              key: const ValueKey('treino-inspirado'),
              onPressed: _inspirado,
              icon: const Icon(Icons.auto_awesome_rounded, size: 16),
              label: const Text('Montar treino inspirado'),
            ),
            if (plano.anterior != null)
              OutlinedButton(
                key: const ValueKey('treino-voltar-anterior'),
                onPressed: _voltarAnterior,
                child: const Text('Voltar ao treino anterior'),
              ),
          ],
        ]),
        if (_status.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            key: const ValueKey('treino-status'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: panel,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white12),
            ),
            child: Text(_status, style: const TextStyle(fontSize: 12, height: 1.45)),
          ),
        ],
        if (_analise != null) ...[
          const SizedBox(height: 10),
          Container(
            key: const ValueKey('treino-analise'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: cyan.withValues(alpha: .07),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: cyan.withValues(alpha: .3)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('ANÁLISE DO TREINO',
                  style: TextStyle(
                      color: cyan, fontSize: 9, letterSpacing: 1.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(_analise!.resumo, style: const TextStyle(fontSize: 12, height: 1.4)),
              const SizedBox(height: 6),
              for (final p in _analise!.pontos)
                Text('• $p', style: const TextStyle(fontSize: 11.5, height: 1.4)),
              if (_analise!.sugestoes.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text('Sugestões',
                    style: TextStyle(color: cyan, fontSize: 10.5, fontWeight: FontWeight.w700)),
                for (final s in _analise!.sugestoes)
                  Text('• $s', style: const TextStyle(fontSize: 11.5, height: 1.4)),
              ],
            ]),
          ),
        ],
        if (plano != null && plano.dias.any((d) => !d.descanso && d.exercicios.isNotEmpty)) ...[
          const SizedBox(height: 14),
          _cartaoHoje(plano),
        ],
        const SizedBox(height: 14),
        if (!_carregado)
          const Center(child: CircularProgressIndicator()),
        if (plano != null)
          for (final d in plano.dias) _cartaoDia(plano, d),
      ],
    );
  }

  Widget _cartaoHoje(PlanoTreinoSemanal plano) {
    final hoje = treinoDeHojeSemanal(plano, DateTime.now());
    if (hoje == null) return const SizedBox.shrink();
    final treinos = plano.dias.where((d) => !d.descanso && d.exercicios.isNotEmpty).toList();
    final temAtual = treinos.any((d) => d.dia == hoje.dia);
    return Container(
      key: const ValueKey('treino-hoje'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cyan.withValues(alpha: .06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cyan.withValues(alpha: .3)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('TREINO DE HOJE',
            style: TextStyle(
                color: cyan, fontSize: 9, letterSpacing: 1.5, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text(hoje.mensagem,
            key: const ValueKey('treino-hoje-mensagem'),
            style: const TextStyle(fontSize: 12, height: 1.4)),
        const SizedBox(height: 8),
        DropdownButton<String>(
          key: const ValueKey('treino-hoje-trocar'),
          value: temAtual ? hoje.dia : null,
          isExpanded: true,
          hint: const Text('Trocar treino de hoje', style: TextStyle(fontSize: 11)),
          items: treinos
              .map((d) => DropdownMenuItem<String>(
                    value: d.dia,
                    child: Text('${d.rotulo} · ${d.nome}', style: const TextStyle(fontSize: 11)),
                  ))
              .toList(),
          onChanged: (dia) {
            if (dia == null || dia == hoje.dia) return;
            _trocarHoje(plano, dia);
          },
        ),
        if (!hoje.descanso) ...[
          const SizedBox(height: 6),
          FilledButton.tonalIcon(
            key: const ValueKey('treino-abrir-hoje'),
            onPressed: () => _abrirHoje(plano, hoje),
            icon: const Icon(Icons.play_arrow_rounded, size: 16),
            label: const Text('Abrir treino de hoje'),
          ),
        ],
      ]),
    );
  }

  Widget _cartaoDia(PlanoTreinoSemanal plano, DiaTreinoSemanal d) {
    final i = plano.indiceDia(d.dia);
    return Container(
      key: ValueKey('treino-dia-${d.dia}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text('${d.rotulo} · ${d.nome}',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ),
          if (!d.descanso)
            TextButton(
              key: ValueKey('treino-sugerir-treino-${d.dia}'),
              onPressed: () {
                final novo = sugerirOutroTreino(plano, d.dia);
                unawaited(_salvar(novo, status: 'Sugeri outro treino para ${d.rotulo}.'));
              },
              child: const Text('Sugerir outro treino', style: TextStyle(fontSize: 10.5)),
            ),
        ]),
        if (d.descanso)
          Text('Descanso', style: TextStyle(color: muted, fontSize: 11))
        else ...[
          Row(children: [
            Expanded(
              child: TextFormField(
                key: ValueKey('treino-horario-${d.dia}'),
                initialValue: d.horario,
                decoration: const InputDecoration(
                    labelText: 'Horário', isDense: true, border: OutlineInputBorder()),
                onFieldSubmitted: (v) {
                  final novo = editarDiaTreino(plano, d.dia, horario: v);
                  unawaited(_salvar(novo, status: 'Horário de ${d.rotulo}: ${novo.dias[i].horario}.'));
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextFormField(
                key: ValueKey('treino-intervalo-${d.dia}'),
                initialValue: '${d.intervalo}',
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'Intervalo (s)', isDense: true, border: OutlineInputBorder()),
                onFieldSubmitted: (v) {
                  final seg = int.tryParse(v.trim());
                  if (seg == null) return;
                  final novo = editarDiaTreino(plano, d.dia, intervalo: seg);
                  unawaited(
                      _salvar(novo, status: 'Intervalo de ${d.rotulo}: ${novo.dias[i].intervalo} s.'));
                },
              ),
            ),
          ]),
          const SizedBox(height: 8),
          for (var k = 0; k < d.exercicios.length; k++) ...[
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(d.exercicios[k].nome,
                      key: ValueKey('treino-exercicio-${d.dia}-$k'),
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  Text('${d.exercicios[k].series} · ${d.exercicios[k].intervalo} s',
                      style: TextStyle(color: muted, fontSize: 10)),
                ]),
              ),
              IconButton(
                key: ValueKey('treino-sugerir-ex-${d.dia}-$k'),
                tooltip: 'Sugerir outro exercício',
                onPressed: () {
                  final novo = sugerirOutroExercicioTreino(plano, d.dia, k);
                  unawaited(_salvar(novo,
                      status: 'Sugeri ${novo.dias[i].exercicios[k].nome} para ${d.rotulo}.'));
                },
                icon: Icon(Icons.swap_horiz_rounded, color: cyan, size: 18),
              ),
              IconButton(
                key: ValueKey('treino-remover-ex-${d.dia}-$k'),
                tooltip: 'Remover exercício',
                onPressed: () {
                  final removido = d.exercicios[k].nome;
                  final novo = removerExercicioTreino(plano, d.dia, k);
                  unawaited(_salvar(novo, status: 'Removi $removido de ${d.rotulo}.'));
                },
                icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFFF8A80), size: 18),
              ),
            ]),
          ],
        ],
        const SizedBox(height: 4),
        DropdownButton<String>(
          key: ValueKey('treino-adicionar-${d.dia}'),
          isExpanded: true,
          hint: const Text('Adicionar exercício', style: TextStyle(fontSize: 11)),
          items: exerciciosAcademia
              .map((e) => DropdownMenuItem<String>(
                    value: e.id,
                    child: Text(e.nome, style: const TextStyle(fontSize: 11)),
                  ))
              .toList(),
          onChanged: (id) {
            if (id == null) return;
            final novo = adicionarExercicioTreino(plano, d.dia, id);
            unawaited(_salvar(novo, status: 'Exercício adicionado em ${d.rotulo}.'));
          },
        ),
      ]),
    );
  }
}
