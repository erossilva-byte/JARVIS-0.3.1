import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/estudo.dart';
import '../core/memoria.dart';
import '../ui_common.dart';
import 'memoria_store.dart';
import 'provider_service.dart';

/// Modo de estudo: explica, resume, gera flashcards e quiz, monta plano e
/// acompanha o progresso no aparelho. A resposta longa vem do provedor de IA
/// configurado; a lógica pura (resumo, flashcards, quiz, plano) roda no
/// aparelho sem chave.
class EstudoPage extends StatefulWidget {
  const EstudoPage({super.key, this.responder});

  /// Injetável no teste: recebe as mensagens e devolve a resposta.
  final Future<String> Function(List<Map<String, String>> mensagens)? responder;

  @override
  State<EstudoPage> createState() => _EstudoPageState();
}

class _EstudoPageState extends State<EstudoPage> {
  final campoTexto = TextEditingController();
  final campoTopico = TextEditingController();
  final campoConceito = TextEditingController();

  String modo = 'explicar';
  String resposta = '';
  String? erroTela;
  String status = '';
  bool ocupado = false;
  List<Map<String, Object?>> flashcards = const [];
  List<Map<String, Object?>> quiz = const [];
  Map<String, Object?>? plano;
  final ProgressoEstudo _progresso = ProgressoEstudo();
  int acertosQuiz = 0;
  int respondidasQuiz = 0;

  @override
  void dispose() {
    campoTexto.dispose();
    campoTopico.dispose();
    campoConceito.dispose();
    super.dispose();
  }

  Future<String> _enviarAoProvedor(List<Map<String, String>> mensagens) async {
    final injetado = widget.responder;
    if (injetado != null) return injetado(mensagens);
    final provedor = ProviderService(secrets: PlatformSecretStore());
    try {
      return (await provedor.completeWithFallback(mensagens)).texto;
    } on ProviderException catch (erro) {
      throw ProviderException('${erro.message} A lógica de estudo roda no aparelho.');
    }
  }

  Future<void> _gravarProgressoNaMemoria(String topico, String modo) async {
    final t = topico.trim();
    if (t.isEmpty) return;
    try {
      final loja = await MemoriaStore.abrir();
      final agora = DateTime.now();
      await loja.salvar(NotaMemoria(
        id: 'estudo-${agora.microsecondsSinceEpoch}',
        titulo: 'Estudo: $t',
        texto: 'Progresso de estudo em modo $modo para o tema "$t".',
        tema: 'contextos',
        tipo: 'fato',
        tags: <String>['estudo', modo],
        importancia: 1,
        criadaEm: agora,
        atualizadaEm: agora,
      ));
    } catch (_) {
      // A memória é auxiliar: não deve quebrar o estudo.
    }
  }

  Future<void> _executar() async {
    if (ocupado) return;
    setState(() {
      erroTela = null;
      resposta = '';
      flashcards = const [];
      quiz = const [];
      plano = null;
      status = '';
    });

    final texto = campoTexto.text.trim();
    final conceito = campoConceito.text.trim().isEmpty ? campoTopico.text.trim() : campoConceito.text.trim();

    switch (modo) {
      case 'explicar':
        if (conceito.isEmpty) {
          setState(() => erroTela = 'Informe o conceito a explicar.');
          return;
        }
        final ex = explicarEstudo(conceito);
        setState(() => resposta = (ex['promptSugerido'] ?? '').toString());
        // Pede explicação ao provedor.
        setState(() => ocupado = true);
        try {
          final txt = await _enviarAoProvedor(<Map<String, String>>[
            <String, String>{'role': 'user', 'content': (ex['promptSugerido'] ?? '').toString()},
          ]);
          if (!mounted) return;
          setState(() {
            ocupado = false;
            resposta = txt.trim();
            status = 'Explicação recebida.';
          });
          _progresso.registrar(conceito, <String, Object?>{'modo': 'explicar'});
          unawaited(_gravarProgressoNaMemoria(conceito, 'explicar'));
        } catch (falha) {
          if (!mounted) return;
          setState(() {
            ocupado = false;
            erroTela = falha is ProviderException ? falha.message : 'A consulta parou: $falha';
          });
        }
        break;
      case 'resumir':
        if (texto.isEmpty) {
          setState(() => erroTela = 'Cole o texto a resumir.');
          return;
        }
        final r = resumirEstudo(texto);
        setState(() {
          resposta = (r['resumo'] ?? '').toString();
          status = 'Resumo montado no aparelho. Nada foi enviado ao provedor.';
        });
        _progresso.registrar(campoTopico.text.trim().isEmpty ? 'resumo' : campoTopico.text.trim(),
            <String, Object?>{'modo': 'resumir'});
        unawaited(_gravarProgressoNaMemoria(
            campoTopico.text.trim().isEmpty ? 'resumo' : campoTopico.text.trim(),
            'resumir'));
        break;
      case 'flashcards':
        if (texto.isEmpty) {
          setState(() => erroTela = 'Cole o texto para gerar flashcards.');
          return;
        }
        final f = gerarFlashcardsEstudo(texto);
        setState(() {
          flashcards = (f['cartoes'] as List).cast<Map<String, Object?>>();
          status = '${flashcards.length} flashcard(s) gerado(s) no aparelho.';
        });
        _progresso.registrar(campoTopico.text.trim().isEmpty ? 'flashcards' : campoTopico.text.trim(),
            <String, Object?>{'modo': 'flashcards', 'total': flashcards.length});
        unawaited(_gravarProgressoNaMemoria(
            campoTopico.text.trim().isEmpty ? 'flashcards' : campoTopico.text.trim(),
            'flashcards'));
        break;
      case 'quiz':
        if (texto.isEmpty) {
          setState(() => erroTela = 'Cole o texto para gerar o quiz.');
          return;
        }
        final q = gerarQuizEstudo(texto);
        setState(() {
          quiz = (q['perguntas'] as List).cast<Map<String, Object?>>();
          acertosQuiz = 0;
          respondidasQuiz = 0;
          status = '${quiz.length} pergunta(s) gerada(s) no aparelho.';
        });
        _progresso.registrar(campoTopico.text.trim().isEmpty ? 'quiz' : campoTopico.text.trim(),
            <String, Object?>{'modo': 'quiz', 'total': quiz.length});
        unawaited(_gravarProgressoNaMemoria(
            campoTopico.text.trim().isEmpty ? 'quiz' : campoTopico.text.trim(),
            'quiz'));
        break;
      case 'plano':
        final topico = campoTopico.text.trim().isEmpty ? 'o tema' : campoTopico.text.trim();
        final p = gerarPlanoEstudo(topico, dias: 7, minutosPorDia: 30);
        setState(() {
          plano = p;
          status = 'Plano de 7 dias montado no aparelho.';
        });
        _progresso.registrar(topico, <String, Object?>{'modo': 'plano'});
        unawaited(_gravarProgressoNaMemoria(topico, 'plano'));
        break;
      case 'progresso':
        final res = _progresso.resumo();
        setState(() {
          resposta = 'Progresso: ${res['total']} registro(s) em ${res['topicos']} tema(s).';
          status = 'Progresso lido do aparelho.';
        });
        break;
    }
  }

  void _responderQuiz(int indicePergunta, String escolha) {
    final p = quiz[indicePergunta];
    final correta = (p['resposta'] ?? '').toString();
    final acertou = escolha == correta;
    setState(() {
      respondidasQuiz++;
      if (acertou) acertosQuiz++;
      status = acertou ? 'Acertou!' : 'Errou. Resposta: $correta';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Modo de estudo', style: TextStyle(fontSize: 15))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Eyebrow('MODO DE ESTUDO'),
          const SizedBox(height: 8),
          const Text('Estudar com o JARVIS',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w300)),
          const SizedBox(height: 7),
          Text(
            'Explica, resume, cria flashcards e quiz, monta plano de estudo e '
            'acompanha o progresso no aparelho. Nada sai do aparelho.',
            style: TextStyle(color: muted, height: 1.5, fontSize: 12),
          ),
          const SizedBox(height: 16),
          const Eyebrow('MODO'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final valor in <String>['explicar', 'resumir', 'flashcards', 'quiz', 'plano', 'progresso'])
                ChoiceChip(
                  key: ValueKey('estudo-modo-$valor'),
                  label: Text(valor, style: const TextStyle(fontSize: 11)),
                  selected: modo == valor,
                  onSelected: (_) => setState(() {
                    modo = valor;
                    erroTela = null;
                    resposta = '';
                    flashcards = const [];
                    quiz = const [];
                    plano = null;
                    status = '';
                  }),
                  selectedColor: cyan.withValues(alpha: .20),
                  labelStyle: TextStyle(color: modo == valor ? cyan : muted, fontSize: 11),
                  side: BorderSide(color: modo == valor ? cyan.withValues(alpha: .55) : Colors.white12),
                  backgroundColor: panel,
                  showCheckmark: false,
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (modo == 'explicar') ...[
            TextField(
              key: const ValueKey('estudo-conceito'),
              controller: campoConceito,
              decoration: const InputDecoration(labelText: 'Conceito', border: OutlineInputBorder(), isDense: true),
            ),
          ],
          if (modo == 'plano' || modo == 'progresso') ...[
            TextField(
              key: const ValueKey('estudo-topico'),
              controller: campoTopico,
              decoration: const InputDecoration(labelText: 'Tópico', border: OutlineInputBorder(), isDense: true),
            ),
          ],
          if (modo == 'resumir' || modo == 'flashcards' || modo == 'quiz') ...[
            TextField(
              key: const ValueKey('estudo-texto'),
              controller: campoTexto,
              minLines: 4,
              maxLines: 8,
              decoration: const InputDecoration(labelText: 'Texto', border: OutlineInputBorder(), alignLabelWithHint: true),
            ),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('estudo-executar'),
            onPressed: ocupado ? null : _executar,
            icon: const Icon(Icons.auto_awesome_rounded),
            label: Text(ocupado ? 'Consultando…' : 'Executar'),
          ),
          if (erroTela != null) ...[
            const SizedBox(height: 12),
            Text(erroTela!, key: const ValueKey('estudo-erro'), style: const TextStyle(color: Color(0xFFFFC66D), fontSize: 11, height: 1.45)),
          ],
          if (resposta.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              key: const ValueKey('estudo-resposta'),
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(14), border: Border.all(color: cyan.withValues(alpha: .22))),
              child: SelectableText(resposta, style: const TextStyle(fontSize: 11.5, height: 1.5)),
            ),
          ],
          if (flashcards.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Eyebrow('FLASHCARDS'),
            const SizedBox(height: 8),
            for (var i = 0; i < flashcards.length; i++)
              Container(
                key: ValueKey('estudo-flashcard-$i'),
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white12)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Frente: ${flashcards[i]['frente']}', style: TextStyle(color: cyan, fontSize: 11, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text('Verso: ${flashcards[i]['verso']}', style: const TextStyle(fontSize: 11, height: 1.4)),
                  ],
                ),
              ),
          ],
          if (quiz.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Eyebrow('QUIZ'),
            const SizedBox(height: 8),
            Text('Acertos: $acertosQuiz / $respondidasQuiz', key: const ValueKey('estudo-quiz-placar'), style: TextStyle(color: cyan, fontSize: 11)),
            const SizedBox(height: 8),
            for (var i = 0; i < quiz.length; i++)
              Container(
                key: ValueKey('estudo-quiz-$i'),
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white12)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${i + 1}. ${quiz[i]['pergunta']}', style: const TextStyle(fontSize: 11.5, height: 1.4)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final op in (quiz[i]['opcoes'] as List))
                          OutlinedButton(
                            key: ValueKey('estudo-quiz-$i-$op'),
                            onPressed: () => _responderQuiz(i, op.toString()),
                            child: Text(op.toString(), style: const TextStyle(fontSize: 10.5)),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
          if (plano != null) ...[
            const SizedBox(height: 16),
            const Eyebrow('PLANO DE ESTUDO'),
            const SizedBox(height: 8),
            Text((plano!['objetivo'] ?? '').toString(), style: TextStyle(color: cyan, fontSize: 11.5, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            for (final d in (plano!['plano'] as List))
              Container(
                key: ValueKey('estudo-plano-dia-${(d as Map)['dia']}'),
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white12)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Dia ${(d)['dia']} · ${(d)['totalMinutos']} min', style: TextStyle(color: cyan, fontSize: 11, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    for (final t in ((d)['tarefas'] as List))
                      Text('· ${(t as Map)['descricao']}', style: const TextStyle(fontSize: 10.5, height: 1.4)),
                  ],
                ),
              ),
          ],
          if (status.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(status, key: const ValueKey('estudo-status'), style: TextStyle(color: cyan, fontSize: 11, height: 1.45)),
          ],
        ],
      ),
    );
  }
}
