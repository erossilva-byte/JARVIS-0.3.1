import 'package:material_ui/material_ui.dart';
import 'catalog.dart';
import 'core/paleta.dart';
import 'services/kws_controller.dart';
import 'services/palma_service.dart';

/// Cores oficiais da interface, lidas da paleta do tema ativo.
///
/// Deixaram de ser `const`: o tema muda com a persona (JARVIS azul, ULTRON
/// vermelho) sem reiniciar o app. Os nomes são os mesmos de antes, então nenhuma
/// tela precisou aprender cor nova — e quem usa estas cores dentro de um widget
/// `const` precisou perder o `const`, porque paleta é lida em tempo de execução.
Color get cyan => Color(PaletaAtual.atual.primaria);
Color get bg => Color(PaletaAtual.atual.fundo);
Color get panel => Color(PaletaAtual.atual.painel);
Color get muted => Color(PaletaAtual.atual.fraco);
Color get erroDoTema => Color(PaletaAtual.atual.erro);

/// Controlador único do detector local, compartilhado por todas as telas.
final jarvisKwsController = KwsController();

/// Controlador único da palma (acordar com uma palma), compartilhado por tela.
final jarvisPalmaController = PalmaController();

class BrandMark extends StatelessWidget {
  const BrandMark({super.key});
  @override
  Widget build(BuildContext c) => Container(
      width: 31,
      height: 31,
      decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: cyan.withValues(alpha: .7)),
          boxShadow: [
            BoxShadow(color: cyan.withValues(alpha: .18), blurRadius: 13)
          ]),
      child: Icon(Icons.all_inclusive_rounded, color: cyan, size: 19));
}

class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext c) => Text(text,
      style: TextStyle(
          color: cyan,
          letterSpacing: 2,
          fontSize: 9,
          fontWeight: FontWeight.w700));
}

class ModuleTile extends StatelessWidget {
  const ModuleTile({super.key, required this.module, required this.onTap});
  final JarvisModule module;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext c) => Material(
      color: panel,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
              child: Row(children: [
                Container(
                    width: 39,
                    height: 39,
                    decoration: BoxDecoration(
                        color: cyan.withValues(alpha: .09),
                        borderRadius: BorderRadius.circular(12)),
                    child: Icon(module.icon, color: cyan, size: 20)),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(module.name,
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 3),
                      Text(module.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 10, color: muted))
                    ])),
                const SizedBox(width: 8),
                Icon(Icons.arrow_forward_ios_rounded, size: 12, color: muted),
              ]))));
}

class SettingCard extends StatelessWidget {
  const SettingCard(
      {super.key,
      required this.icon,
      required this.title,
      required this.detail,
      this.badge = 'EM BREVE'});
  final IconData icon;
  final String title, detail;
  final String? badge;
  @override
  Widget build(BuildContext c) => Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(14),
      decoration:
          BoxDecoration(color: panel, borderRadius: BorderRadius.circular(14)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: cyan, size: 21),
        const SizedBox(width: 12),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600))),
            if (badge != null)
              Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                      color: cyan.withValues(alpha: .09),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: cyan.withValues(alpha: .25))),
                  child: Text(badge!,
                      style: TextStyle(
                          color: cyan,
                          fontSize: 7,
                          letterSpacing: .8,
                          fontWeight: FontWeight.w700)))
          ]),
          const SizedBox(height: 5),
          Text(detail,
              style: TextStyle(color: muted, fontSize: 10, height: 1.45))
        ])),
      ]));
}

class FootnoteText extends StatelessWidget {
  const FootnoteText(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext c) => Text(text,
      style:
          const TextStyle(color: Color(0xFF63798B), fontSize: 9, height: 1.5));
}
