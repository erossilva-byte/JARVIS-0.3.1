import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../core/mensagem_blocos.dart';
import '../core/palco.dart';
import '../ui_common.dart';

/// Blocos de imagem e cartão dentro da conversa (Fase 6).
///
/// Regras de tela:
/// - a miniatura local (`Image.memory`) vem primeiro: aparece offline e rápido;
///   sem ela, tenta a URL do cartão (`Image.network`);
/// - enquanto carrega, mostra um quadro cinza com “carregando…”;
/// - se a miniatura falta e a rede falha, mostra “Imagem indisponível” sem
///   quebrar a bolha;
/// - fonte e licença ficam no rodapé; o texto alternativo vai para leitores de
///   tela (`Semantics`) e para o diálogo de ampliação;
/// - tocar na imagem abre o diálogo com legenda, fonte, licença e link seguro.
class BlocoImagemView extends StatelessWidget {
  const BlocoImagemView({super.key, required this.bloco, this.aoAbrir});

  final BlocoImagem bloco;
  final VoidCallback? aoAbrir;

  @override
  Widget build(BuildContext context) {
    final rodape = bloco.rodapeFonte;
    return Semantics(
      label: bloco.textoAlternativo,
      image: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            key: ValueKey('imagem-${bloco.idLocal}'),
            onTap: aoAbrir ?? () => mostrarImagemAmpliada(context, bloco),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 260),
                child: _ConteudoDaImagem(bloco: bloco),
              ),
            ),
          ),
          if (bloco.legenda.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(bloco.legenda.trim(),
                style: const TextStyle(fontSize: 11, height: 1.35)),
          ],
          if (rodape.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              rodape,
              key: ValueKey('imagem-fonte-${bloco.idLocal}'),
              style: const TextStyle(color: muted, fontSize: 9.5, height: 1.3),
            ),
          ],
        ],
      ),
    );
  }
}

class _ConteudoDaImagem extends StatelessWidget {
  const _ConteudoDaImagem({required this.bloco});

  final BlocoImagem bloco;

  @override
  Widget build(BuildContext context) {
    final caminho = bloco.caminhoMiniatura.trim();
    if (caminho.isNotEmpty) {
      return FutureBuilder<Uint8List?>(
        future: _lerArquivo(caminho),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return _Placeholder(bloco: bloco, texto: 'carregando miniatura…');
          }
          final bytes = snap.data;
          if (bytes == null || bytes.isEmpty) {
            return _SemImagem(bloco: bloco, motivo: 'miniatura ausente');
          }
          return Image.memory(
            bytes,
            key: ValueKey('imagem-memoria-${bloco.idLocal}'),
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) =>
                _SemImagem(bloco: bloco, motivo: 'miniatura corrompida'),
          );
        },
      );
    }
    if (bloco.temUrl) {
      return Image.network(
        bloco.url,
        key: ValueKey('imagem-rede-${bloco.idLocal}'),
        fit: BoxFit.cover,
        loadingBuilder: (_, filho, progresso) => progresso == null
            ? filho
            : _Placeholder(bloco: bloco, texto: 'carregando imagem…'),
        errorBuilder: (_, __, ___) =>
            _SemImagem(bloco: bloco, motivo: 'sem rede'),
      );
    }
    return _SemImagem(bloco: bloco, motivo: 'sem imagem');
  }

  Future<Uint8List?> _lerArquivo(String caminho) async {
    try {
      final arquivo = File(caminho);
      if (!await arquivo.exists()) return null;
      return await arquivo.readAsBytes();
    } catch (_) {
      return null;
    }
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.bloco, required this.texto});

  final BlocoImagem bloco;
  final String texto;

  @override
  Widget build(BuildContext context) => Container(
        key: ValueKey('imagem-placeholder-${bloco.idLocal}'),
        height: 120,
        width: 180,
        color: panel,
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.image_outlined, color: muted, size: 22),
            const SizedBox(height: 4),
            Text(texto, style: const TextStyle(color: muted, fontSize: 9.5)),
          ],
        ),
      );
}

class _SemImagem extends StatelessWidget {
  const _SemImagem({required this.bloco, required this.motivo});

  final BlocoImagem bloco;
  final String motivo;

  @override
  Widget build(BuildContext context) => Container(
        key: ValueKey('imagem-erro-${bloco.idLocal}'),
        padding: const EdgeInsets.all(10),
        color: panel,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(children: [
              Icon(Icons.broken_image_outlined, color: muted, size: 18),
              SizedBox(width: 6),
              Text('Imagem indisponível',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
            ]),
            const SizedBox(height: 4),
            Text(bloco.textoAlternativo,
                style: const TextStyle(color: muted, fontSize: 10, height: 1.35)),
            Text('Motivo: $motivo.',
                style: const TextStyle(color: muted, fontSize: 9)),
          ],
        ),
      );
}

/// Cartão do palco dentro da conversa (imagem, notícia ou vídeo).
class BlocoCartaoView extends StatelessWidget {
  const BlocoCartaoView({
    super.key,
    required this.cartao,
    this.aoAbrir,
    this.aoAbrirPalco,
  });

  final BlocoCartao cartao;
  final VoidCallback? aoAbrir;
  final VoidCallback? aoAbrirPalco;

  @override
  Widget build(BuildContext context) {
    final miniatura = cartao.caminhoMiniatura.trim();
    return Semantics(
      label: cartao.textoAlternativo,
      child: Container(
        key: ValueKey('cartao-${cartao.tipoPalco.name}-${cartao.titulo.hashCode}'),
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: panel,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: cyan.withValues(alpha: .22)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(
              switch (cartao.tipoPalco) {
                TipoPalco.imagem => Icons.image_rounded,
                TipoPalco.noticia => Icons.article_rounded,
                TipoPalco.video => Icons.videocam_rounded,
              },
              color: cyan,
              size: 16,
            ),
            const SizedBox(width: 6),
            Text(cartao.rotuloTipo.toUpperCase(),
                style: const TextStyle(
                    fontSize: 8.5,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w700)),
            const Spacer(),
            if (cartao.fonte.trim().isNotEmpty)
              Flexible(
                child: Text(cartao.fonte.trim(),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: muted, fontSize: 9)),
              ),
          ]),
          if (miniatura.isNotEmpty || cartao.temMiniatura) ...[
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                height: 120,
                width: double.infinity,
                child: miniatura.isNotEmpty
                    ? Image.file(File(miniatura),
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _semMiniatura())
                    : Image.network(cartao.miniaturaUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _semMiniatura(),
                        loadingBuilder: (_, filho, progresso) =>
                            progresso == null ? filho : _semMiniatura()),
              ),
            ),
          ],
          const SizedBox(height: 6),
          Text(cartao.titulo,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          if (cartao.detalhe.trim().isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(cartao.detalhe.trim(),
                style: const TextStyle(color: muted, fontSize: 9.5)),
          ],
          if (cartao.resumo.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(cartao.resumo.trim(),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10.5, height: 1.35)),
          ],
          const SizedBox(height: 6),
          Row(children: [
            FilledButton.tonalIcon(
              key: ValueKey('cartao-abrir-${cartao.titulo.hashCode}'),
              onPressed: aoAbrir,
              icon: const Icon(Icons.open_in_new_rounded, size: 14),
              label: const Text('Abrir', style: TextStyle(fontSize: 10)),
            ),
            const SizedBox(width: 6),
            if (aoAbrirPalco != null)
              TextButton(
                onPressed: aoAbrirPalco,
                child: const Text('Ver no palco', style: TextStyle(fontSize: 10)),
              ),
          ]),
        ]),
      ),
    );
  }

  Widget _semMiniatura() => Container(
        color: panel,
        alignment: Alignment.center,
        child: const Icon(Icons.image_outlined, color: muted, size: 20),
      );
}

/// Diálogo de imagem ampliada (sem página nova): mostra a miniatura local, a
/// legenda, a fonte, a licença e o texto alternativo.
Future<void> mostrarImagemAmpliada(BuildContext context, BlocoImagem bloco) {
  return showDialog<void>(
    context: context,
    builder: (dialogo) => Dialog(
      backgroundColor: panel,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (bloco.caminhoMiniatura.trim().isNotEmpty)
              FutureBuilder<Uint8List?>(
                future: () async {
                  try {
                    if (!await File(bloco.caminhoMiniatura).exists()) return null;
                    return await File(bloco.caminhoMiniatura).readAsBytes();
                  } catch (_) {
                    return null;
                  }
                }(),
                builder: (_, snap) => snap.hasData
                    ? Image.memory(snap.data!, fit: BoxFit.contain)
                    : const Padding(
                        padding: EdgeInsets.all(18),
                        child: Text('Miniatura indisponível',
                            style: TextStyle(color: muted, fontSize: 11)),
                      ),
              )
            else if (bloco.temUrl)
              Image.network(bloco.url,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Padding(
                        padding: EdgeInsets.all(18),
                        child: Text('Imagem indisponível sem rede',
                            style: TextStyle(color: muted, fontSize: 11)),
                      )),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(bloco.textoAlternativo,
                  style: const TextStyle(fontSize: 11.5, height: 1.4)),
            ),
            if (bloco.rodapeFonte.isNotEmpty) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(bloco.rodapeFonte,
                    style: const TextStyle(color: muted, fontSize: 10)),
              ),
            ],
            if (bloco.temUrl) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: SelectableText(bloco.url,
                    style: const TextStyle(color: muted, fontSize: 9.5)),
              ),
            ],
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.of(dialogo).pop(),
                child: const Text('Fechar'),
              ),
            ),
          ]),
        ),
      ),
    ),
  );
}

/// Blocos de imagem e cartão de uma mensagem, na ordem em que foram gravados.
///
/// O texto puro continua sendo desenhado pela bolha da conversa; aqui ficam só
/// as imagens e os cartões, para não duplicar o texto.
class BlocosDaMensagem extends StatelessWidget {
  const BlocosDaMensagem({
    super.key,
    required this.blocos,
    this.aoAbrirCartao,
    this.aoAbrirImagem,
  });

  final List<BlocoConversa> blocos;
  final void Function(BlocoCartao cartao)? aoAbrirCartao;
  final void Function(BlocoImagem imagem)? aoAbrirImagem;

  @override
  Widget build(BuildContext context) {
    final itens = <Widget>[];
    for (final bloco in blocos) {
      switch (bloco) {
        case BlocoTexto():
          break;
        case BlocoImagem():
          itens.add(Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: BlocoImagemView(
              bloco: bloco,
              aoAbrir: aoAbrirImagem == null
                  ? null
                  : () => aoAbrirImagem!(bloco),
            ),
          ));
        case BlocoCartao():
          itens.add(BlocoCartaoView(
            cartao: cartao,
            aoAbrir: aoAbrirCartao == null
                ? null
                : () => aoAbrirCartao!(bloco),
          ));
      }
    }
    return Column(
      key: const ValueKey('blocos-da-mensagem'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: itens,
    );
  }
}
