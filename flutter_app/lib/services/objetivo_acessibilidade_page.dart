import 'package:material_ui/material_ui.dart';

import '../core/acessibilidade_objetivo.dart';
import '../core/textos_das_telas.dart';
import '../ui_common.dart';
import 'acessibilidade_objetivo_service.dart';

/// Tela da automação orientada a objetivo, com a barra de PARAR sempre visível.
class AcessibilidadeObjetivoPage extends StatefulWidget {
  const AcessibilidadeObjetivoPage({super.key, this.servico});

  final AcessibilidadeObjetivoService? servico;

  @override
  State<AcessibilidadeObjetivoPage> createState() =>
      _AcessibilidadeObjetivoPageState();
}

class _AcessibilidadeObjetivoPageState
    extends State<AcessibilidadeObjetivoPage> {
  late final AcessibilidadeObjetivoService servico =
      widget.servico ?? AcessibilidadeObjetivoService();
  final campo = TextEditingController();

  @override
  void dispose() {
    campo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Automação por objetivo')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              key: const ValueKey('acessibilidade-objetivo-campo'),
              controller: campo,
              decoration: const InputDecoration(
                hintText: 'Descreva o objetivo na tela atual',
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: Text(
                servico.paradaPedida
                    ? 'Automação parada.'
                    : 'Barra de PARAR disponível.',
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const ValueKey('barra-stop'),
                  onPressed: servico.parar,
                  icon: const Icon(Icons.stop_rounded),
                  label: const Text('PARAR'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFB00020),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
