import 'package:material_ui/material_ui.dart';

import '../core/briefing.dart';
import '../ui_common.dart';
import 'briefing_service.dart';

/// Ajustes ▸ Avisar ao abrir (Fase 5).
///
/// Junta os ajustes do briefing:
/// - interruptor “Avisar ao abrir”;
/// - seções individuais (e-mails, agenda, tarefas, notícias, clima);
/// - horário a partir do qual o aviso aparece (padrão 07:00);
/// - “Silenciar hoje”;
/// - VIPs e palavras-chave que contam como e-mail importante (um por linha ou
///   separados por vírgula);
/// - “Gerar resumo agora”, que coleta e mostra a fala curta na hora.
///
/// Tudo é gravado em `jarvis.briefing.config.v1`. O envio de e-mail nunca
/// acontece sozinho: o briefing só lê e mostra.
class BriefingPage extends StatefulWidget {
  const BriefingPage({super.key, this.servico, this.agora});

  final BriefingService? servico;
  final DateTime Function()? agora;

  @override
  State<BriefingPage> createState() => _BriefingPageState();
}

class _BriefingPageState extends State<BriefingPage> {
  late final BriefingService _servico = widget.servico ?? BriefingService();
  BriefingConfig _config = const BriefingConfig();
  late final TextEditingController _vips =
      TextEditingController(text: _config.vips.join(', '));
  late final TextEditingController _palavras =
      TextEditingController(text: _config.palavrasChave.join(', '));
  bool _carregando = true;
  String _aviso = '';
  bool _gerando = false;

  DateTime get _tempo => (widget.agora ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _vips.dispose();
    _palavras.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    final cfg = await _servico.config();
    if (!mounted) return;
    setState(() {
      _config = cfg;
      _vips.text = cfg.vips.join(', ');
      _palavras.text = cfg.palavrasChave.join(', ');
      _carregando = false;
    });
  }

  Future<void> _salvar(BriefingConfig nova) async {
    setState(() => _config = nova);
    await _servico.salvarConfig(nova);
  }

  List<String> _listaDe(String texto) => texto
      .split(RegExp(r'[,;\n]+'))
      .map((t) => t.trim())
      .where((t) => t.isNotEmpty)
      .toList();

  Future<void> _escolherHorario() async {
    final escolhido = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _config.hora, minute: _config.minuto),
    );
    if (escolhido == null) return;
    await _salvar(
        _config.copiarCom(hora: escolhido.hour, minuto: escolhido.minute));
  }

  Future<void> _silenciarHoje() async {
    final nova = await _servico.silenciarHoje(agora: _tempo);
    if (!mounted) return;
    setState(() {
      _config = nova;
      _aviso = 'Aviso silenciado até a meia-noite de hoje.';
    });
  }

  Future<void> _gerarAgora() async {
    if (_gerando) return;
    setState(() {
      _gerando = true;
      _aviso = '';
    });
    try {
      final resultado = await _servico.gerar(forcar: true, agora: _tempo);
      final briefing = resultado.briefing;
      if (!mounted) return;
      setState(() {
        _gerando = false;
        _aviso = briefing == null
            ? 'Não consegui montar o resumo agora.'
            : falaCurta(briefing);
      });
    } catch (erro) {
      if (!mounted) return;
      setState(() {
        _gerando = false;
        _aviso = 'Falha ao gerar o resumo: $erro';
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: const Text('Avisar ao abrir',
                style: TextStyle(fontSize: 15))),
        body: _carregando
            ? const Center(child: CircularProgressIndicator())
            : ListView(padding: const EdgeInsets.all(20), children: [
                const Eyebrow('FASE 5 · PROATIVIDADE E AVISO AO ABRIR'),
                const SizedBox(height: 8),
                const Text('Avisar ao abrir',
                    style:
                        TextStyle(fontSize: 27, fontWeight: FontWeight.w300)),
                const SizedBox(height: 7),
                const Text(
                  'Ao abrir o app, o JARVIS junta e-mails importantes, '
                  'agenda, tarefas, manchetes e clima num resumo curto. '
                  'Nada é enviado nem respondido sozinho: o briefing só lê e '
                  'mostra. Offline, ele usa o último resumo guardado.',
                  style: TextStyle(color: muted, fontSize: 11, height: 1.5),
                ),
                const SizedBox(height: 14),
                SwitchListTile(
                  key: const ValueKey('briefing-ligar'),
                  value: _config.avisarAoAbrir,
                  onChanged: (valor) =>
                      _salvar(_config.copiarCom(avisarAoAbrir: valor)),
                  title: const Text('Avisar ao abrir',
                      style: TextStyle(fontSize: 12)),
                  subtitle: Text(
                    _config.silenciadoEm(_tempo)
                        ? 'Silenciado até o fim de hoje.'
                        : 'Mostra o resumo na tela inicial e avisa uma vez.',
                    style: const TextStyle(color: muted, fontSize: 10),
                  ),
                ),
                const Divider(color: Colors.white12),
                const Text('SEÇÕES DO RESUMO',
                    style: TextStyle(
                        fontSize: 9,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                for (final secao in SecaoBriefing.values)
                  SwitchListTile(
                    key: ValueKey('briefing-secao-${secao.chave}'),
                    value: _config.secaoAtiva(secao),
                    onChanged: (valor) => _salvar(_secao(secao, valor)),
                    title: Text(secao.rotulo,
                        style: const TextStyle(fontSize: 12)),
                  ),
                const Divider(color: Colors.white12),
                ListTile(
                  key: const ValueKey('briefing-horario'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.schedule_rounded, color: cyan),
                  title: const Text('Horário do aviso',
                      style: TextStyle(fontSize: 12)),
                  subtitle: Text('A partir das ${_config.horarioAviso}',
                      style: const TextStyle(color: muted, fontSize: 10)),
                  trailing: const Icon(Icons.chevron_right_rounded,
                      color: muted),
                  onTap: _escolherHorario,
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  key: const ValueKey('briefing-silenciar-hoje'),
                  onPressed: _silenciarHoje,
                  icon: const Icon(Icons.do_not_disturb_on_rounded, size: 16),
                  label: const Text('Silenciar hoje'),
                ),
                const SizedBox(height: 14),
                const Text('E-MAILS IMPORTANTES',
                    style: TextStyle(
                        fontSize: 9,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                TextField(
                  key: const ValueKey('briefing-vips'),
                  controller: _vips,
                  decoration: const InputDecoration(
                    labelText: 'VIPs (remetente ou nome, separados por vírgula)',
                    isDense: true,
                  ),
                  onChanged: (texto) => _salvar(
                      _config.copiarCom(vips: _listaDe(texto))),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const ValueKey('briefing-palavras'),
                  controller: _palavras,
                  decoration: const InputDecoration(
                    labelText:
                        'Palavras-chave (assunto/resumo, separadas por vírgula)',
                    isDense: true,
                  ),
                  onChanged: (texto) => _salvar(
                      _config.copiarCom(palavrasChave: _listaDe(texto))),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Também contam como importantes os e-mails com IMPORTANT, '
                  'estrela, VIP ou palavra-chave. O resumo é extrativo e local; '
                  'nenhum provedor de IA é chamado.',
                  style: TextStyle(color: muted, fontSize: 10, height: 1.45),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  key: const ValueKey('briefing-gerar-agora'),
                  onPressed: _gerando ? null : _gerarAgora,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Gerar resumo agora'),
                ),
                if (_aviso.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    _aviso,
                    key: const ValueKey('briefing-aviso'),
                    style: const TextStyle(color: cyan, fontSize: 11),
                  ),
                ],
              ]),
      );

  BriefingConfig _secao(SecaoBriefing secao, bool valor) =>
      _config.copiarCom(
        emails: secao == SecaoBriefing.emails ? valor : _config.emails,
        agenda: secao == SecaoBriefing.agenda ? valor : _config.agenda,
        tarefas: secao == SecaoBriefing.tarefas ? valor : _config.tarefas,
        noticias: secao == SecaoBriefing.noticias ? valor : _config.noticias,
        clima: secao == SecaoBriefing.clima ? valor : _config.clima,
      );
}
