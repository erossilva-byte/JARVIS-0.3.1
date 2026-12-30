import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/academia.dart';
import '../core/estudo.dart';
import '../core/memoria.dart';
import '../core/palco.dart';
import '../ui_common.dart';
import 'academia_store.dart';
import 'memoria_store.dart';
import 'palco_service.dart';
import 'provider_service.dart';

/// Modo de estudo: explica, resume, gera flashcards e quiz, monta plano e
/// acompanha o progresso no aparelho. A resposta longa vem do provedor de IA
/// configurado; a lógica pura (resumo, flashcards, quiz, plano) roda no
/// aparelho sem chave.
class EstudoPage extends StatefulWidget {
  const EstudoPage({
    super.key,
    this.responder,
    this.iniciarEmAcademia = false,
    this.focoInicial,
    this.buscarImagem,
  });

  /// Injetável no teste: recebe as mensagens e devolve a resposta.
  final Future<String> Function(List<Map<String, String>> mensagens)? responder;

  /// Abre a tela já na aba do modo Academia (usado pela voz).
  final bool iniciarEmAcademia;

  /// Foco que a voz pediu (“treino de peito”); monta o treino ao abrir.
  final String? focoInicial;

  /// Busca de imagem injetável no teste; em produção usa o palco.
  final Future<List<ItemPalco>> Function(PedidoPalco)? buscarImagem;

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

  // Modo Academia: sessão guardada no aparelho, foco/treino e imagem do exercício.
  SessaoAcademia? _sessaoAcademia;
  String _focoAcademia = 'corpo todo';
  String _treinoAcademia = '';
  String _academiaStatus = '';
  String? _academiaErro;
  bool _academiaOcupada = false;
  String? _imagemAcademiaUrl;
  String? _imagemAcademiaCredito;

  @override
  void initState() {
    super.initState();
    if (widget.iniciarEmAcademia) modo = 'academia';
    final foco = widget.focoInicial;
    if (foco != null && foco.trim().isNotEmpty) {
      final s = _montarSessaoAcademia(foco: foco);
      if (s != null) _academiaStatus = fraseSessaoAcademia(s);
    } else {
      unawaited(_carregarSessaoAcademia());
    }
  }

  @override
  void dispose() {
    campoTexto.dispose();
    campoTopico.dispose();
    campoConceito.dispose();
    super.dispose();
  }

  Future<void> _carregarSessaoAcademia() async {
    final salva = await AcademiaStore.carregar();
    if (!mounted || salva == null) return;
    setState(() {
      _sessaoAcademia = salva;
      if (salva.origem == 'foco' && focoAcademiaDoTexto(salva.foco).isNotEmpty) _focoAcademia = salva.foco;
      if (salva.origem == 'cultura') _treinoAcademia = salva.treino;
      _academiaStatus = fraseSessaoAcademia(salva);
    });
  }

  SessaoAcademia? _montarSessaoAcademia({String? foco, String? treino}) {
    final s = criarSessaoAcademia(foco: foco, treino: treino);
    if (s == null) return null;
    _sessaoAcademia = s;
    _imagemAcademiaUrl = null;
    _imagemAcademiaCredito = null;
    unawaited(AcademiaStore.salvar(s));
    return s;
  }

  void _academiaMontar() {
    setState(() {
      final treino = _treinoAcademia.trim();
      final s = _montarSessaoAcademia(
        treino: treino.isNotEmpty ? treino : null,
        foco: treino.isEmpty ? _focoAcademia : null,
      );
      if (s == null) {
        _academiaErro = 'Não foi possível montar o treino.';
        _academiaStatus = '';
      } else {
        _academiaErro = null;
        _academiaStatus = fraseSessaoAcademia(s);
      }
    });
  }

  void _academiaProximo() {
    final r = proximoExercicioAcademia(_sessaoAcademia);
    if (!r.ok) {
      setState(() => _academiaErro = r.mensagem);
      return;
    }
    if (r.sessao != null && !r.acabou) unawaited(AcademiaStore.salvar(r.sessao));
    setState(() {
      _sessaoAcademia = r.sessao;
      _academiaErro = null;
      _academiaStatus = r.mensagem;
      _imagemAcademiaUrl = null;
      _imagemAcademiaCredito = null;
    });
  }

  Future<void> _academiaMostrarImagem() async {
    final ex = exercicioAtualAcademia(_sessaoAcademia);
    if (ex == null) {
      setState(() => _academiaErro = 'Monte um treino primeiro.');
      return;
    }
    setState(() {
      _academiaOcupada = true;
      _academiaErro = null;
      _academiaStatus = 'Buscando imagem de ${ex.nome}…';
    });
    try {
      final consulta = consultaImagemAcademia(ex);
      final buscar = widget.buscarImagem ?? PalcoService().buscar;
      final itens = await buscar(PedidoPalco(consulta: consulta, tipo: TipoPalco.imagem));
      if (!mounted) return;
      final item = itens.isNotEmpty ? itens.first : null;
      final url = item == null ? '' : (item.miniatura.isNotEmpty ? item.miniatura : item.url);
      setState(() {
        _academiaOcupada = false;
        _imagemAcademiaUrl = url.isEmpty ? null : url;
        _imagemAcademiaCredito = item == null
            ? ''
            : 'Imagem: ${item.fonte.isEmpty ? 'Wikimedia Commons' : item.fonte} — ${item.titulo}';
        _academiaStatus = url.isEmpty ? 'Não encontrei imagem para ${ex.nome}.' : 'Imagem de ${ex.nome} carregada.';
        _academiaErro = url.isEmpty
            ? 'Não encontrei imagem para este exercício. As instruções continuam valendo.'
            : null;
      });
    } catch (falha) {
      if (!mounted) return;
      setState(() {
        _academiaOcupada = false;
        _imagemAcademiaUrl = null;
        _academiaStatus = '';
        _academiaErro = 'Não foi possível carregar a imagem agora ($falha). As instruções do exercício continuam valendo.';
      });
    }
  }

  List<Widget> _construirAcademia() {
    final ex = exercicioAtualAcademia(_sessaoAcademia);
    return <Widget>[
      const SizedBox(height: 12),
      const Eyebrow('MODO ACADEMIA'),
      const SizedBox(height: 8),
      Text(
        'Treino com foco, imagens e voz, dentro de Estudo/Cultura. O treino fica '
        'guardado no aparelho para continuar de onde parou. Por voz: “modo academia”, '
        '“treino de peito” e “próximo exercício”.',
        style: TextStyle(color: muted, height: 1.5, fontSize: 12),
      ),
      const SizedBox(height: 12),
      KeyedSubtree(
        key: const ValueKey('academia-foco'),
        child: DropdownButtonFormField<String>(
          key: ValueKey('academia-foco-campo-$_focoAcademia'),
          initialValue: _focoAcademia,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Foco do treino', border: OutlineInputBorder(), isDense: true),
          items: <DropdownMenuItem<String>>[
            for (final f in focosAcademia)
              DropdownMenuItem<String>(value: f.id, child: Text(f.nome, style: const TextStyle(fontSize: 12))),
          ],
          onChanged: (v) => setState(() {
            _focoAcademia = v ?? 'corpo todo';
            _treinoAcademia = '';
          }),
        ),
      ),
      const SizedBox(height: 10),
      KeyedSubtree(
        key: const ValueKey('academia-treino'),
        child: DropdownButtonFormField<String>(
          key: ValueKey('academia-treino-campo-$_treinoAcademia'),
          initialValue: _treinoAcademia,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Ou treino pronto do acervo local', border: OutlineInputBorder(), isDense: true),
          items: <DropdownMenuItem<String>>[
            const DropdownMenuItem<String>(value: '', child: Text('— escolher foco acima —', style: TextStyle(fontSize: 12))),
            for (final t in treinosDeCulturaAcademia())
              DropdownMenuItem<String>(
                value: (t['nome'] ?? '').toString(),
                child: Text('${t['nome']} (${t['duracao']} min)', style: const TextStyle(fontSize: 12)),
              ),
          ],
          onChanged: (v) => setState(() => _treinoAcademia = v ?? ''),
        ),
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: <Widget>[
          FilledButton.icon(
            key: const ValueKey('academia-montar'),
            onPressed: _academiaMontar,
            icon: const Icon(Icons.fitness_center_rounded),
            label: const Text('Montar treino'),
          ),
          OutlinedButton.icon(
            key: const ValueKey('academia-proximo'),
            onPressed: _sessaoAcademia == null ? null : _academiaProximo,
            icon: const Icon(Icons.skip_next_rounded),
            label: const Text('Próximo exercício'),
          ),
          OutlinedButton.icon(
            key: const ValueKey('academia-imagem'),
            onPressed: (_academiaOcupada || _sessaoAcademia == null) ? null : _academiaMostrarImagem,
            icon: const Icon(Icons.image_outlined),
            label: Text(_academiaOcupada ? 'Buscando…' : 'Mostrar imagem'),
          ),
        ],
      ),
      if (_sessaoAcademia != null && ex != null) ...<Widget>[
        const SizedBox(height: 14),
        Container(
          key: const ValueKey('academia-exercicio'),
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: panel,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: cyan.withValues(alpha: .22)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(fraseSessaoAcademia(_sessaoAcademia), style: TextStyle(color: cyan, fontSize: 11.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Text(ex.nome, key: const ValueKey('academia-exercicio-nome'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
              if (ex.series.isNotEmpty) ...<Widget>[
                const SizedBox(height: 4),
                Text(ex.series, style: TextStyle(color: muted, fontSize: 11)),
              ],
              const SizedBox(height: 8),
              for (var i = 0; i < ex.comoFazer.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('${i + 1}. ${ex.comoFazer[i]}', style: const TextStyle(fontSize: 11, height: 1.4)),
                ),
              if (ex.dica.isNotEmpty) ...<Widget>[
                const SizedBox(height: 4),
                Text('Dica: ${ex.dica}', style: TextStyle(color: muted, fontSize: 11, height: 1.4)),
              ],
              if (_imagemAcademiaUrl != null) ...<Widget>[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    _imagemAcademiaUrl!,
                    key: const ValueKey('academia-imagem-preview'),
                    height: 180,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Text(
                      'Não foi possível exibir a imagem.',
                      style: TextStyle(color: muted, fontSize: 11),
                    ),
                  ),
                ),
                if (_imagemAcademiaCredito != null && _imagemAcademiaCredito!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(_imagemAcademiaCredito!, style: TextStyle(color: muted, fontSize: 10)),
                ],
              ],
            ],
          ),
        ),
      ],
      if (_academiaStatus.isNotEmpty) ...<Widget>[
        const SizedBox(height: 10),
        Text(_academiaStatus, key: const ValueKey('academia-status'), style: TextStyle(color: cyan, fontSize: 11, height: 1.45)),
      ],
      if (_academiaErro != null) ...<Widget>[
        const SizedBox(height: 10),
        Text(_academiaErro!, key: const ValueKey('academia-erro'), style: const TextStyle(color: Color(0xFFFFC66D), fontSize: 11, height: 1.45)),
      ],
    ];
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
              for (final valor in <String>['explicar', 'resumir', 'flashcards', 'quiz', 'plano', 'progresso', 'academia'])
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
          if (modo == 'academia') ..._construirAcademia(),
          if (modo != 'academia') ...[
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
        ],
      ),
    );
  }
}
