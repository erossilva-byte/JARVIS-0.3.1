import 'package:material_ui/material_ui.dart';

import '../core/documentos.dart';
import '../ui_common.dart';
import 'documentos_android.dart';
import 'documentos_store.dart';

/// Documentos locais: importar, ver os trechos extraídos, apagar e apagar tudo.
///
/// A tela diz o que é de verdade: a extração acontece no aparelho, o arquivo
/// original não é guardado (só o texto citável) e nada vai para a rede sem a
/// pessoa pedir uma resposta na conversa.
class DocumentosPage extends StatefulWidget {
  const DocumentosPage({
    super.key,
    this.store,
    this.escolher,
    this.arquivoInicial,
    this.inicialId,
  });

  /// Armazenamento pronto (teste). Sem ele, abre o do aparelho.
  final DocumentosStore? store;

  /// Seletor de arquivo injetável para teste; nulo usa o seletor Android.
  final Future<ResultadoEscolhaDocumento> Function()? escolher;

  /// Arquivo recebido por compartilhamento, importado ao abrir a tela.
  final ArquivoEscolhido? arquivoInicial;

  /// Documento para abrir já no detalhe (usado ao tocar numa citação).
  final String? inicialId;

  @override
  State<DocumentosPage> createState() => _DocumentosPageState();
}

class _DocumentosPageState extends State<DocumentosPage> {
  DocumentosStore? store;
  List<DocumentoLocal> documentos = const [];
  DocumentoLocal? aberto;
  bool carregando = true;
  bool importando = false;
  String? erro;

  @override
  void initState() {
    super.initState();
    _preparar();
  }

  Future<void> _preparar() async {
    try {
      store = widget.store ?? await DocumentosStore.abrir();
      await _recarregar();
      final inicial = widget.inicialId;
      if (inicial != null) {
        for (final doc in documentos) {
          if (doc.id == inicial) {
            if (mounted) setState(() => aberto = doc);
            break;
          }
        }
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        carregando = false;
        erro = 'O armazenamento local de documentos não está disponível neste aparelho.';
      });
      return;
    }
    if (widget.arquivoInicial != null) {
      await _importarArquivo(widget.arquivoInicial!);
    }
  }

  Future<void> _recarregar() async {
    final atual = store;
    if (atual == null) return;
    final lista = atual.listar();
    if (!mounted) return;
    setState(() {
      documentos = lista;
      carregando = false;
    });
  }

  Future<void> _escolher() async {
    if (importando || store == null) return;
    setState(() {
      importando = true;
      erro = null;
    });
    final resultado = await (widget.escolher ?? DocumentosAndroid.escolher)();
    if (!mounted) return;
    if (resultado.cancelado) {
      setState(() => importando = false);
      return;
    }
    if (!resultado.ok) {
      setState(() {
        importando = false;
        erro = resultado.erro ?? 'Não foi possível importar o documento.';
      });
      return;
    }
    await _importarArquivo(resultado.arquivo!);
  }

  Future<void> _importarArquivo(ArquivoEscolhido arquivo) async {
    final atual = store;
    if (atual == null) return;
    setState(() {
      importando = true;
      erro = null;
    });
    final resultado =
        await atual.importar(nome: arquivo.nome, bytes: arquivo.bytes);
    if (!mounted) return;
    if (!resultado.ok) {
      setState(() {
        importando = false;
        erro = resultado.erro;
      });
      return;
    }
    final doc = resultado.documento!;
    setState(() => importando = false);
    await _recarregar();
    if (!mounted) return;
    final trechos = doc.trechos.length;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Documento importado: ${doc.nome} '
            '($trechos ${trechos == 1 ? 'trecho' : 'trechos'}).')));
  }

  Future<void> _apagar(DocumentoLocal doc) async {
    final atual = store;
    if (atual == null) return;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogo) => AlertDialog(
        title: const Text('Apagar documento?'),
        content: Text('“${doc.nome}” será removido deste aparelho. '
            'O texto guardado não poderá mais ser usado na conversa.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogo, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogo, true),
              child: const Text('Apagar')),
        ],
      ),
    );
    if (confirmar != true) return;
    await atual.apagar(doc.id);
    if (!mounted) return;
    setState(() {
      if (aberto?.id == doc.id) aberto = null;
    });
    await _recarregar();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Documento apagado.')));
  }

  Future<void> _apagarTudo() async {
    final atual = store;
    if (atual == null) return;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogo) => AlertDialog(
        title: const Text('Apagar todos os documentos?'),
        content: const Text(
            'Todos os textos extraídos e guardados neste aparelho serão '
            'removidos. Não dá para desfazer.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogo, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogo, true),
              child: const Text('Apagar tudo')),
        ],
      ),
    );
    if (confirmar != true) return;
    await atual.apagarTudo();
    if (!mounted) return;
    setState(() => aberto = null);
    await _recarregar();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cache de documentos apagado.')));
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Documentos locais'),
        actions: [
          if (documentos.isNotEmpty)
            IconButton(
              key: const ValueKey('apagar-todos-documentos'),
              tooltip: 'Apagar todos os documentos',
              onPressed: importando ? null : _apagarTudo,
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
        ],
      ),
      body: carregando
          ? const Center(child: CircularProgressIndicator())
          : aberto != null
              ? _detalhe(aberto!, colors)
              : _lista(colors),
    );
  }

  Widget _lista(ColorScheme colors) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Text('LEITURA LOCAL',
              style: TextStyle(color: cyan, fontSize: 10, letterSpacing: 2)),
          const SizedBox(height: 8),
          Text(
            'Importe PDF, DOCX, XLSX, CSV ou TXT. A extração acontece neste '
            'aparelho e o texto fica guardado aqui para responder na conversa, '
            'com citação da página ou do trecho. O arquivo original não é '
            'guardado. Limite de 5 MB por arquivo; PDF com senha é recusado.',
            key: const ValueKey('documentos-explicacao'),
            style: TextStyle(color: muted, fontSize: 12, height: 1.45),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            key: const ValueKey('importar-documento'),
            onPressed: importando ? null : _escolher,
            icon: importando
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.upload_file_rounded, size: 18),
            label: Text(importando ? 'Lendo documento…' : 'Importar documento'),
          ),
          if (erro != null) ...[
            const SizedBox(height: 12),
            Container(
              key: const ValueKey('documentos-erro'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.error.withValues(alpha: .08),
                border: Border.all(color: colors.error.withValues(alpha: .4)),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(erro!,
                  style: TextStyle(
                      color: colors.error, fontSize: 12, height: 1.45)),
            ),
          ],
          const SizedBox(height: 16),
          if (documentos.isEmpty)
            Container(
              key: const ValueKey('documentos-vazio'),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest.withValues(alpha: .2),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  const Icon(Icons.description_outlined,
                      color: Color(0xFF55DFFF), size: 28),
                  const SizedBox(height: 9),
                  const Text('Nenhum documento ainda',
                      style: TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 5),
                  Text(
                    'Importe o primeiro arquivo. Depois, na conversa, pergunte '
                    '“resuma o documento” ou “quais são os prazos?”.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: muted, fontSize: 11, height: 1.4),
                  ),
                ],
              ),
            )
          else ...[
            Text('${documentos.length} documento(s) guardado(s) · mais recentes primeiro',
                style: TextStyle(color: muted, fontSize: 11)),
            const SizedBox(height: 8),
            for (final doc in documentos)
              Card(
                key: ValueKey('documento-${doc.id}'),
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  onTap: () => setState(() => aberto = doc),
                  leading: Icon(
                    doc.ehPlanilha
                        ? Icons.table_chart_outlined
                        : Icons.description_outlined,
                    color: const Color(0xFF55DFFF),
                  ),
                  title: Text(doc.nome,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13)),
                  subtitle: Text(
                    '${doc.formatoLegivel} · ${doc.trechos.length} trecho(s) · '
                    '${tamanhoLegivelDocumento(doc.tamanhoBytes)} · '
                    '${_data(doc.criadoEm)}',
                    style: TextStyle(fontSize: 10.5, color: muted),
                  ),
                  trailing: IconButton(
                    key: ValueKey('apagar-documento-${doc.nome}'),
                    tooltip: 'Apagar documento',
                    onPressed: () => _apagar(doc),
                    icon: const Icon(Icons.delete_outline_rounded, size: 19),
                  ),
                ),
              ),
          ],
          const SizedBox(height: 14),
          Text(
            'Privacidade: o texto só sai do aparelho quando você pede uma '
            'resposta na conversa, e apenas os trechos necessários vão ao '
            'provedor de IA configurado.',
            style: TextStyle(color: muted, fontSize: 10.5, height: 1.4),
          ),
        ],
      );

  Widget _detalhe(DocumentoLocal doc, ColorScheme colors) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Row(
            children: [
              TextButton.icon(
                key: const ValueKey('voltar-documentos'),
                onPressed: () => setState(() => aberto = null),
                icon: const Icon(Icons.arrow_back_rounded, size: 17),
                label: const Text('Voltar à lista'),
              ),
              const Spacer(),
              IconButton(
                key: ValueKey('apagar-documento-${doc.nome}'),
                tooltip: 'Apagar documento',
                onPressed: () => _apagar(doc),
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ],
          ),
          Text(doc.nome,
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(
            '${doc.formatoLegivel} · ${doc.trechos.length} trecho(s) · '
            '${tamanhoLegivelDocumento(doc.tamanhoBytes)} · '
            '${_data(doc.criadoEm)}',
            style: TextStyle(fontSize: 11, color: muted),
          ),
          if (doc.aviso.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(doc.aviso,
                key: const ValueKey('documento-aviso'),
                style: const TextStyle(
                    fontSize: 11.5, color: Color(0xFFFFC66D), height: 1.4)),
          ],
          if (doc.ehPlanilha) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest.withValues(alpha: .25),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                resumirPlanilha(doc) ??
                    'Planilha sem linhas tabulares para resumir.',
                key: const ValueKey('documento-resumo-planilha'),
                style: const TextStyle(fontSize: 11.5, height: 1.45),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            'Na conversa, pergunte “resuma o documento”, “quais são os prazos?” '
            'ou “compare os documentos”. A resposta cita a página ou o trecho.',
            style: TextStyle(color: muted, fontSize: 11, height: 1.4),
          ),
          const SizedBox(height: 14),
          for (final trecho in doc.trechos) ...[
            Container(
              key: ValueKey('trecho-${trecho.numero}'),
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest.withValues(alpha: .2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(trecho.rotulo,
                      style: const TextStyle(
                          color: Color(0xFF55DFFF),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  SelectableText(trecho.texto,
                      style: const TextStyle(fontSize: 12, height: 1.45)),
                ],
              ),
            ),
          ],
        ],
      );

  String _data(DateTime data) {
    final dia = data.day.toString().padLeft(2, '0');
    final mes = data.month.toString().padLeft(2, '0');
    final hora = data.hour.toString().padLeft(2, '0');
    final minuto = data.minute.toString().padLeft(2, '0');
    return '$dia/$mes $hora:$minuto';
  }
}
