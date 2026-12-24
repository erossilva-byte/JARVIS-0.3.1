import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../core/anexo.dart';
import '../core/mensagem_blocos.dart';
import '../core/visao.dart';
import '../ui_common.dart';

/// Escolhe uma imagem da galeria (`camera == false`) ou da câmera.
typedef EscolherParaAnexo = Future<ImagemParaAnalise?> Function(bool camera);

/// Prepara a imagem escolhida e devolve o bloco e os bytes de envio.
typedef PrepararParaAnexo = Future<({BlocoImagem bloco, Uint8List bytesEnvio})>
    Function(Uint8List bytes, String nome, bool camera);

/// Compositor de anexos da conversa (Fase 6).
///
/// Fica acima do campo de texto do chat:
/// - botões **Galeria** e **Câmera** (limite de [anexosPorMensagem] anexos);
/// - pré-visualização com miniatura e botão de remover;
/// - aviso honesto quando o consentimento de visão está desligado: a imagem
///   pode ser guardada no aparelho, mas não é analisada nem enviada.
///
/// O texto do campo de conversa serve de legenda/pergunta para a imagem.
/// Nada aqui envia nada sozinho: quem decide é `_enviar`, depois do toque no
/// botão de enviar.
class CompositorAnexo extends StatefulWidget {
  const CompositorAnexo({
    super.key,
    required this.anexos,
    required this.onChanged,
    required this.escolher,
    required this.preparar,
    this.onBytes,
    this.consentimento = true,
    this.onPedirConsentimento,
    this.enviando = false,
  });

  final List<BlocoImagem> anexos;
  final ValueChanged<List<BlocoImagem>> onChanged;
  final void Function(BlocoImagem bloco, Uint8List bytesEnvio)? onBytes;
  final EscolherParaAnexo escolher;
  final PrepararParaAnexo preparar;
  final bool consentimento;
  final VoidCallback? onPedirConsentimento;
  final bool enviando;

  @override
  State<CompositorAnexo> createState() => _CompositorAnexoState();
}

class _CompositorAnexoState extends State<CompositorAnexo> {
  final Map<String, Uint8List> _previa = {};
  bool _ocupado = false;
  String _erro = '';

  Future<void> _anexar(bool camera) async {
    if (_ocupado || widget.enviando) return;
    if (widget.anexos.length >= anexosPorMensagem) {
      setState(() => _erro =
          'Limite de $anexosPorMensagem imagens por mensagem. Remova uma para anexar outra.');
      return;
    }
    setState(() {
      _ocupado = true;
      _erro = '';
    });
    try {
      final escolhida = await widget.escolher(camera);
      if (escolhida == null || escolhida.bytes.isEmpty) {
        if (mounted) setState(() => _ocupado = false);
        return;
      }
      final preparado =
          await widget.preparar(escolhida.bytes, escolhida.nome, camera);
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        _previa[preparado.bloco.idLocal] = preparado.bytesEnvio;
      });
      widget.onBytes?.call(preparado.bloco, preparado.bytesEnvio);
      widget.onChanged([...widget.anexos, preparado.bloco]);
    } catch (erro) {
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        _erro = erro is StateError
            ? erro.message
            : 'Não consegui anexar a imagem: $erro';
      });
    }
  }

  void _remover(BlocoImagem bloco) {
    setState(() {
      _previa.remove(bloco.idLocal);
      _erro = '';
    });
    widget.onChanged([
      for (final item in widget.anexos)
        if (item.idLocal != bloco.idLocal) item,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final cheio = widget.anexos.length >= anexosPorMensagem;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.anexos.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final bloco in widget.anexos)
                  Padding(
                    padding: const EdgeInsets.only(right: 8, bottom: 6),
                    child: Stack(
                      children: [
                        Container(
                          key: ValueKey('anexo-preview-${bloco.idLocal}'),
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: panel,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: cyan.withValues(alpha: .25)),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: _previa[bloco.idLocal] != null
                              ? Image.memory(_previa[bloco.idLocal]!,
                                  key: const ValueKey('anexo-preview-imagem'),
                                  fit: BoxFit.cover)
                              : const Icon(Icons.image_outlined,
                                  color: muted, size: 22),
                        ),
                        Positioned(
                          right: -6,
                          top: -6,
                          child: IconButton(
                            key: ValueKey('anexo-remover-${bloco.idLocal}'),
                            tooltip: 'Remover imagem',
                            visualDensity: VisualDensity.compact,
                            iconSize: 15,
                            onPressed: widget.enviando
                                ? null
                                : () => _remover(bloco),
                            icon: const Icon(Icons.close_rounded,
                                color: Color(0xFFFFC66D)),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        Row(children: [
          IconButton(
            key: const ValueKey('anexo-galeria'),
            tooltip: 'Anexar imagem da galeria',
            visualDensity: VisualDensity.compact,
            onPressed: _ocupado || widget.enviando || cheio
                ? null
                : () => _anexar(false),
            icon: _ocupado
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.photo_library_rounded,
                    color: cyan, size: 21),
          ),
          IconButton(
            key: const ValueKey('anexo-camera'),
            tooltip: 'Tirar foto para anexar',
            visualDensity: VisualDensity.compact,
            onPressed: _ocupado || widget.enviando || cheio
                ? null
                : () => _anexar(true),
            icon: const Icon(Icons.photo_camera_rounded, color: cyan, size: 21),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              widget.anexos.isEmpty
                  ? 'Anexar imagem (até $anexosPorMensagem)'
                  : '${widget.anexos.length}/$anexosPorMensagem imagem(ns) pronta(s)',
              key: const ValueKey('anexo-contagem'),
              style: const TextStyle(color: muted, fontSize: 10),
            ),
          ),
        ]),
        if (!widget.consentimento)
          Container(
            key: const ValueKey('anexo-aviso-sem-consentimento'),
            margin: const EdgeInsets.only(bottom: 4),
            padding: const EdgeInsets.fromLTRB(8, 5, 6, 5),
            decoration: BoxDecoration(
              color: const Color(0xFFFFC66D).withValues(alpha: .08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                  color: const Color(0xFFFFC66D).withValues(alpha: .28)),
            ),
            child: Row(children: [
              const Expanded(
                child: Text(
                  'Modo visão desligado: a imagem fica só neste aparelho e não é analisada.',
                  style: TextStyle(
                      color: Color(0xFFFFC66D), fontSize: 10, height: 1.35),
                ),
              ),
              if (widget.onPedirConsentimento != null)
                TextButton(
                  key: const ValueKey('anexo-autorizar-visao'),
                  onPressed: widget.onPedirConsentimento,
                  child: const Text('Autorizar',
                      style: TextStyle(fontSize: 10.5)),
                ),
            ]),
          ),
        if (_erro.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              _erro,
              key: const ValueKey('anexo-erro'),
              style: const TextStyle(color: Color(0xFFFFC66D), fontSize: 10),
            ),
          ),
      ],
    );
  }
}

/// Converte o enum da visão para o enum de origem dos blocos.
OrigemImagem origemDeAnexo(bool camera) =>
    camera ? OrigemImagem.camera : OrigemImagem.galeria;
