import 'package:material_ui/material_ui.dart';

import 'core/identidade_do_assistente.dart';
import 'core/modos_chat.dart';
import 'hologram.dart';
import 'services/cartao_aparelho.dart';
import 'ui_common.dart';

/// Central de comando: núcleo holográfico, monitor do sistema e Área de Chat.
/// Os acessos de IA, Voz e Módulos ficam no menu lateral (gaveta).
class CommandCenter extends StatelessWidget {
  const CommandCenter({
    super.key,
    required this.animation,
    required this.clock,
    required this.composer,
    required this.onConversation,
    required this.onVoiceStart,
    required this.mudo,
    required this.onMute,
    this.modo = modoChatPadrao,
    this.onModo,
    this.onTreinos,
    this.holograma = HologramEstado.espera,
  });

  final Animation<double> animation;
  final String clock;
  final TextEditingController composer;
  final ValueChanged<String> onConversation;
  final VoidCallback onVoiceStart;

  /// Mudo do microfone: o botão da tela principal para de escutar de verdade.
  final bool mudo;
  final VoidCallback onMute;
  final HologramEstado holograma;

  /// Modo de conversa ativo (padrão Normal) e troca pelo toque nos chips.
  final String modo;
  final ValueChanged<String>? onModo;

  /// Abre a aba Treinos (plano semanal) no modo Personal.
  final VoidCallback? onTreinos;

  @override
  Widget build(BuildContext context) {
    final agora = DateTime.now();
    final data =
        '${agora.day.toString().padLeft(2, '0')}/${agora.month.toString().padLeft(2, '0')}/${agora.year}';
    final sugestoes = sugestoesModoChat(modo);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
      children: [
        Row(children: [
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text('CENTRAL DE COMANDO',
                    style: TextStyle(
                        color: cyan,
                        fontSize: 9,
                        letterSpacing: 2,
                        fontWeight: FontWeight.w700)),
                SizedBox(height: 5),
                Text('À sua disposição.',
                    style:
                        TextStyle(fontSize: 25, fontWeight: FontWeight.w300)),
              ])),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(clock,
                style:
                    const TextStyle(fontSize: 25, fontWeight: FontWeight.w300)),
            Text(data, style: TextStyle(fontSize: 9, color: muted)),
          ]),
        ]),
        const SizedBox(height: 8),
        Text('Inteligência em movimento. Sempre ao seu comando.',
            style: TextStyle(color: muted, fontSize: 11)),
        Center(
            child: RepaintBoundary(
                child: AnimatedBuilder(
                    animation: animation,
                    builder: (_, __) => GestureDetector(
                          onTap: () => showModalBottomSheet<void>(
                              context: context,
                              backgroundColor: panel,
                              showDragHandle: true,
                              builder: (_) => Padding(
                                  padding: EdgeInsets.fromLTRB(24, 12, 24, 28),
                                  child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.blur_circular_rounded,
                                            color: cyan, size: 38),
                                        SizedBox(height: 12),
                                        Text('Núcleo holográfico',
                                            style: TextStyle(fontSize: 19)),
                                        SizedBox(height: 8),
                                        Text(
                                            'A animação responde ao toque e ao arraste. Use o microfone para iniciar a escuta KWS local.',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                                color: muted, height: 1.5)),
                                      ]))),
                          child: SizedBox(
                            width: 310,
                            height: 338,
                            child: Column(
                              children: [
                                Expanded(
                                  child: CustomPaint(
                                    painter: HologramPainter(
                                      animation.value,
                                      Offset.zero,
                                      estado: holograma,
                                    ),
                                    child: const SizedBox.expand(),
                                  ),
                                ),
                                Text(nomeDoAssistente(),
                                    style: TextStyle(
                                        letterSpacing: 3.5, fontSize: 16)),
                                const SizedBox(height: 4),
                                Text('NÚCLEO HOLOGRÁFICO',
                                    style: TextStyle(
                                        color: cyan,
                                        fontSize: 8,
                                        letterSpacing: 2)),
                              ],
                            ),
                          ),
                        )))),
        const SizedBox(height: 4),
        _sectionHeader('MONITOR DO SISTEMA', 'ESTADO DO SISTEMA'),
        const SizedBox(height: 9),
        const CartaoAparelho(),
        const SizedBox(height: 16),
        _sectionHeader('CONVERSA', nomeModoChat(modo).toUpperCase()),
        const SizedBox(height: 9),
        // Barra de modos do JARVIS visível na Área de Chat.
        SingleChildScrollView(
          key: const ValueKey('modos-chat'),
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final m in listarModosChat())
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  key: ValueKey('modo-chat-${m.id}'),
                  label: Text(m.nome, style: const TextStyle(fontSize: 11)),
                  selected: normalizarModoChat(modo) == m.id,
                  onSelected: (_) => onModo?.call(m.id),
                  selectedColor: cyan.withValues(alpha: .20),
                  backgroundColor: panel,
                  side: BorderSide(
                      color: normalizarModoChat(modo) == m.id
                          ? cyan.withValues(alpha: .65)
                          : Colors.white12),
                  showCheckmark: false,
                ),
              ),
          ]),
        ),
        if (normalizarModoChat(modo) == 'personal' && onTreinos != null) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonalIcon(
              key: const ValueKey('aba-treinos'),
              onPressed: onTreinos,
              icon: const Icon(Icons.fitness_center_rounded, size: 16),
              label: const Text('Treinos da semana', style: TextStyle(fontSize: 11)),
            ),
          ),
        ],
        const SizedBox(height: 8),
        Container(
          key: const ValueKey('chat-area-principal'),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
              color: panel.withValues(alpha: .55),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                'Converse com ${nomeDoAssistente()} aqui mesmo, sem abrir outra tela. Diga ou escreva o que precisa.',
                style: TextStyle(color: muted, fontSize: 10.5, height: 1.45)),
            const SizedBox(height: 8),
            Wrap(spacing: 7, runSpacing: 7, children: [
              for (var i = 0; i < sugestoes.length; i++)
                ActionChip(
                  key: ValueKey('sugestao-chat-$i'),
                  avatar: Icon(Icons.bolt_rounded, size: 14, color: cyan),
                  label: Text(sugestoes[i],
                      style: const TextStyle(fontSize: 10.5)),
                  onPressed: () => onConversation(sugestoes[i]),
                  backgroundColor: panel,
                  side: const BorderSide(color: Colors.white12),
                  visualDensity: VisualDensity.compact,
                ),
            ]),
          ]),
        ),
        const SizedBox(height: 9),
        Row(children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
              decoration: BoxDecoration(
                  color: panel,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: Colors.white12)),
              child: Row(children: [
                Expanded(
                    child: TextField(
                  key: const ValueKey('composer-chat'),
                  controller: composer,
                  textInputAction: TextInputAction.send,
                  scrollPadding: const EdgeInsets.only(bottom: 140),
                  onSubmitted: (value) {
                    final text = value.trim();
                    if (text.isEmpty) {
                      return;
                    }
                    composer.clear();
                    onConversation(text);
                  },
                  decoration: InputDecoration(
                      hintText: 'Fale com ${nomeDoAssistente()}....',
                      border: InputBorder.none,
                      isDense: true),
                )),
                IconButton(
                    key: const ValueKey('enviar-chat'),
                    tooltip: 'Enviar mensagem',
                    onPressed: () {
                      final text = composer.text.trim();
                      if (text.isEmpty) {
                        return;
                      }
                      composer.clear();
                      onConversation(text);
                    },
                    icon: Icon(Icons.send_rounded, color: cyan)),
                IconButton(
                    tooltip: 'Iniciar escuta por voz',
                    onPressed: onVoiceStart,
                    icon: Icon(Icons.mic_rounded, color: cyan)),
              ]),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.tonalIcon(
            key: const ValueKey('mute-button'),
            onPressed: onMute,
            icon: Icon(mudo ? Icons.mic_rounded : Icons.mic_off_rounded,
                size: 16),
            label: Text(mudo ? 'Tirar mudo' : 'Mudo',
                style: const TextStyle(fontSize: 10.5)),
          ),
        ]),
        const SizedBox(height: 14),
        const Text(
            'Ações de dispositivo e módulos sem integração comprovada não são exibidos como ativos.',
            style:
                TextStyle(color: Color(0xFF63798B), fontSize: 9, height: 1.5)),
      ],
    );
  }

  Widget _sectionHeader(String title, String trailing) => Row(children: [
        Text(title,
            style: const TextStyle(
                fontSize: 9, letterSpacing: 1.6, fontWeight: FontWeight.w700)),
        const Spacer(),
        Text(trailing,
            style:
                TextStyle(fontSize: 8, letterSpacing: 1.1, color: muted)),
      ]);
}
