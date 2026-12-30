import 'package:material_ui/material_ui.dart';

import 'core/identidade_do_assistente.dart';
import 'ui_common.dart';

/// Painel lateral: navegação e o estado real do detector local.
class JarvisDrawer extends StatelessWidget {
  const JarvisDrawer({
    super.key,
    required this.onSelectTab,
    required this.onProviders,
    required this.onKws,
    required this.onVozExterna,
    this.onCadastroVoz,
    required this.onNucleo,
    required this.onModule,
    required this.onSettings,
    required this.onTutorial,
    this.onEstudo,
    required this.kwsLabel,
    required this.kwsColor,
    this.onUltron,
    this.ultronLabel = 'MODO ULTRON',
  });

  final ValueChanged<int> onSelectTab;
  final VoidCallback onProviders;
  final VoidCallback onKws;
  final VoidCallback onVozExterna;
  final VoidCallback? onCadastroVoz;
  final VoidCallback onNucleo;
  final VoidCallback onSettings;
  final VoidCallback onTutorial;

  /// Abre o modo de estudo direto da gaveta (opcional para testes antigos).
  final VoidCallback? onEstudo;
  final ValueChanged<String> onModule;
  final String kwsLabel;
  final Color kwsColor;

  /// Ativa ou desativa a persona ULTRON. Opcional para quem só monta a gaveta.
  final VoidCallback? onUltron;
  final String ultronLabel;

  @override
  Widget build(BuildContext context) => Drawer(
        backgroundColor: panel,
        child: SafeArea(
            child: Column(children: [
          Padding(
              padding: EdgeInsets.fromLTRB(18, 24, 18, 18),
              child: Row(children: [
                BrandMark(), SizedBox(width: 12),
                // Expanded + ellipsis: sem isso o cabeçalho estoura 68 px na largura da gaveta.
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text('COMMAND CENTER',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: cyan, fontSize: 10, letterSpacing: 2)),
                      Text(nomeCompletoDoAssistente(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w600)),
                    ])),
              ])),
          const Divider(color: Colors.white12),
          Expanded(
              child: ListView(children: [
            _item(Icons.blur_circular_rounded, 'Comando', () {
              Navigator.pop(context);
              onSelectTab(0);
            }),
            _item(Icons.menu_book_rounded, 'Tutorial', () {
              Navigator.pop(context);
              onTutorial();
            }),
            if (onEstudo != null)
              ListTile(
                key: const ValueKey('gaveta-estudo'),
                dense: true,
                leading: Icon(Icons.school_rounded, color: cyan, size: 20),
                title: const Text('Modo de estudo',
                    style: TextStyle(fontSize: 13)),
                trailing:
                    Icon(Icons.chevron_right_rounded, color: muted, size: 18),
                onTap: () {
                  Navigator.pop(context);
                  onEstudo!();
                },
              ),
            _item(Icons.blur_on_rounded, 'Núcleo flutuante', () {
              Navigator.pop(context);
              onNucleo();
            }),
            if (onUltron != null)
              ListTile(
                key: const ValueKey('gaveta-ultron'),
                dense: true,
                leading: const Icon(Icons.warning_amber_rounded,
                    color: Color(0xFFFF4D3D), size: 20),
                title: Text(ultronLabel,
                    style: const TextStyle(
                        fontSize: 13, color: Color(0xFFFF8A80))),
                trailing:
                    Icon(Icons.chevron_right_rounded, color: muted, size: 18),
                onTap: () {
                  Navigator.pop(context);
                  onUltron!();
                },
              ),
            _item(Icons.psychology_rounded, 'Núcleo de IA', () {
              Navigator.pop(context);
              onProviders();
            }, key: const ValueKey('gaveta-ia-core')),
            _item(Icons.graphic_eq_rounded, 'Voz e palavra de ativação', () {
              Navigator.pop(context);
              onKws();
            }, key: const ValueKey('gaveta-voz')),
            _item(Icons.widgets_rounded, 'Módulos do sistema', () {
              Navigator.pop(context);
              onSelectTab(1);
            }, key: const ValueKey('gaveta-modulos')),
            _item(Icons.person_add_alt_1_rounded, 'Cadastro de voz', () {
              Navigator.pop(context);
              onCadastroVoz?.call();
            }),
            _item(Icons.key_rounded, 'Voz externa', () {
              Navigator.pop(context);
              onVozExterna();
            }),
            _item(Icons.visibility_rounded, 'Visão', () {
              Navigator.pop(context);
              onModule('Visão e OCR');
            }),
            _item(Icons.checklist_rounded, 'Tarefas', () {
              Navigator.pop(context);
              onModule('Tarefas e rotinas');
            }),
            _item(Icons.people_alt_rounded, 'Pessoas', () {
              Navigator.pop(context);
              onModule('Pessoas e contexto');
            }),
            _item(Icons.terminal_rounded, 'Programação', () {
              Navigator.pop(context);
              onModule('Programação (sem execução)');
            }),
            _item(Icons.phone_android_rounded, 'Celular', () {
              Navigator.pop(context);
              onModule('Android e dispositivos');
            }),
            _item(Icons.account_tree_rounded, 'Memória', () {
              Navigator.pop(context);
              onModule('Memória semântica');
            }),
            _item(Icons.school_outlined, 'Habilidades', () {
              Navigator.pop(context);
              onModule('Habilidades em Markdown');
            }),
            _item(Icons.screen_rotation_alt_rounded, 'Gestos', () {
              Navigator.pop(context);
              onModule('Gestos e modo noturno');
            }),
            _item(Icons.record_voice_over_rounded, 'Timbre', () {
              Navigator.pop(context);
              onModule('Perfis de timbre');
            }),
            _item(Icons.folder_copy_rounded, 'Arquivos', () {
              Navigator.pop(context);
              onModule('Arquivos');
            }),
            _item(Icons.electrical_services_rounded, 'CADeSIMU', () {
              Navigator.pop(context);
              onModule('CADeSIMU e elétrica');
            }),
            _item(Icons.desktop_windows_rounded, 'Computador', () {
              Navigator.pop(context);
              onModule('Controle do Windows');
            }),
            _item(Icons.shield_rounded, 'Segurança', () {
              Navigator.pop(context);
              onModule('Segurança e privacidade');
            }),
            _item(Icons.palette_rounded, 'Personalização', () {
              Navigator.pop(context);
              onModule('Personalização');
            }),
            _item(Icons.tune_rounded, 'Configurações', () {
              Navigator.pop(context);
              onSettings();
            }),
          ])),
          const Divider(color: Colors.white12),
          Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                Icon(Icons.circle, size: 8, color: kwsColor),
                const SizedBox(width: 9),
                Expanded(
                    child: Text('VOZ LOCAL',
                        style: TextStyle(
                            fontSize: 9, color: muted, letterSpacing: 1.5))),
                const SizedBox(width: 8),
                Flexible(
                    child: Text(kwsLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: TextStyle(fontSize: 9, color: kwsColor))),
              ])),
        ])),
      );

  Widget _item(IconData icon, String title, VoidCallback onTap, {Key? key}) =>
      ListTile(
        key: key,
        dense: true,
        leading: Icon(icon, color: cyan, size: 20),
        title: Text(title, style: const TextStyle(fontSize: 13)),
        trailing: Icon(Icons.chevron_right_rounded, color: muted, size: 18),
        onTap: onTap,
      );
}
