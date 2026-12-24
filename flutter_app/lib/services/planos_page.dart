import 'package:material_ui/material_ui.dart';

import '../core/plano_persistente.dart';
import 'planos_store.dart';

/// Tela de planos persistentes (bloco 7C).
///
/// Lista os planos guardados com estado e resultado; permite parar, retomar e
/// apagar. Não executa etapa nenhuma por conta própria: retomar só grava a
/// decisão e pede permissão quando o plano está esperando confirmação — quem
/// executa é a abertura do app (`PlanosAoAbrir`).
class PlanosPage extends StatefulWidget {
  const PlanosPage({super.key, this.store});

  final PlanosStore? store;

  @override
  State<PlanosPage> createState() => _PlanosPageState();
}

class _PlanosPageState extends State<PlanosPage> {
  PlanosStore? _loja;
  List<PlanoPersistente> planos = const [];
  bool carregando = true;
  String erro = '';

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    try {
      _loja ??= widget.store ?? await PlanosStore.abrir();
      final lista = _loja!.listar();
      if (!mounted) return;
      setState(() {
        planos = lista;
        carregando = false;
        erro = '';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        carregando = false;
        erro = 'Não foi possível ler os planos guardados.';
      });
    }
  }

  Future<void> _parar(PlanoPersistente plano) async {
    await _loja?.salvar(
      plano.comEstado(EstadoTarefa.cancelada, resultado: 'parado por você'),
    );
    await _carregar();
  }

  Future<void> _retomar(PlanoPersistente plano) async {
    final decisao = await _loja?.retomar(plano.id);
    if (!mounted) return;
    if (decisao != null &&
        decisao.acao == AcaoDaRetomada.esperarPermissao) {
      final aviso = decisao.plano.resultado.isEmpty
          ? 'Este plano espera uma confirmação antes de continuar.'
          : decisao.plano.resultado;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(aviso)));
    }
    await _carregar();
  }

  Future<void> _apagar(PlanoPersistente plano) async {
    await _loja?.apagar(plano.id);
    await _carregar();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Planos guardados')),
      body: carregando
          ? const Center(child: CircularProgressIndicator())
          : erro.isNotEmpty
              ? Center(child: Text(erro))
              : planos.isEmpty
                  ? const Center(child: Text('Nenhum plano guardado.'))
                  : ListView.builder(
                      itemCount: planos.length,
                      itemBuilder: (_, indice) {
                        final plano = planos[indice];
                        return ListTile(
                          title: Text(plano.pedido),
                          subtitle: Text(plano.resumo),
                          trailing: Wrap(
                            spacing: 4,
                            children: [
                              TextButton(
                                key: ValueKey('plano-retomar-${plano.id}'),
                                onPressed: plano.estado ==
                                        EstadoTarefa.concluida
                                    ? null
                                    : () => _retomar(plano),
                                child: const Text('Retomar'),
                              ),
                              TextButton(
                                key: ValueKey('plano-parar-${plano.id}'),
                                onPressed: plano.estado.encerrado
                                    ? null
                                    : () => _parar(plano),
                                child: const Text('Parar'),
                              ),
                              TextButton(
                                key: ValueKey('plano-apagar-${plano.id}'),
                                onPressed: () => _apagar(plano),
                                child: const Text('Apagar'),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
    );
  }
}
