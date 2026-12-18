import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../ui_common.dart';
import 'ponte_remota_store.dart';
import '../core/texto_vivo.dart';

/// Interruptor da ponte de túnel, na tela do pareamento.
///
/// Ligar aqui só **aceita** pedidos vindos da faixa do Tailscale. Cada comando
/// desse caminho precisa vir no protocolo `jarvis/3` e com assinatura HMAC
/// derivada do token. O cartão diz o limite: o PC ainda precisa assinar; sem
/// isso, o pedido do túnel é recusado em vez de executado.
class PonteRemotaCard extends StatefulWidget {
  const PonteRemotaCard({
    super.key,
    this.store,
    this.aoMudar,
  });

  final PonteRemotaStore? store;

  /// Avisa a tela para ligar/desligar o túnel no servidor.
  final void Function(bool ativo)? aoMudar;

  @override
  State<PonteRemotaCard> createState() => _PonteRemotaCardState();
}

class _PonteRemotaCardState extends State<PonteRemotaCard> {
  late final PonteRemotaStore _store = widget.store ?? PonteRemotaStore();

  bool _ativo = false;
  bool _lido = false;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    unawaited(_ler());
  }

  Future<void> _ler() async {
    final ativo = await _store.carregar();
    if (!mounted) return;
    setState(() {
      _ativo = ativo;
      _lido = true;
    });
    widget.aoMudar?.call(ativo);
  }

  Future<void> _alternar(bool valor) async {
    if (_salvando) return;
    setState(() => _salvando = true);
    final gravado = await _store.salvar(valor);
    if (!mounted) return;
    setState(() {
      _ativo = gravado;
      _salvando = false;
    });
    widget.aoMudar?.call(gravado);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('ponte-remota-card'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: panel.withValues(alpha: .55),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _ativo
              ? const Color(0xFF54D6A0).withValues(alpha: .45)
              : cyan.withValues(alpha: .18),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.lan_outlined, size: 20, color: cyan),
              const SizedBox(width: 9),
              const Expanded(
                child: Text(
                  'Ponte de túnel (Tailscale)',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
              Switch(
                key: const ValueKey('ponte-remota-switch'),
                value: _ativo,
                onChanged: _lido && !_salvando ? _alternar : null,
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            _ativo
                ? 'Ligada: o celular aceita pedidos da faixa 100.64.0.0/10 e de '
                    'nomes *.ts.net, e só executa comando assinado.'
                : 'Desligada: só a rede local fala com este celular.',
            key: const ValueKey('ponte-remota-resumo'),
            style: const TextStyle(fontSize: 10.5, height: 1.4),
          ),
          const SizedBox(height: 6),
          const Text(
            'Como funciona: cada comando do túnel precisa vir no protocolo '
            'jarvis/3 com assinatura HMAC-SHA256, feita com a chave derivada do '
            'token do pareamento. Sem assinatura, o pedido é recusado com 401.',
            style: TextStyle(fontSize: 10, color: muted, height: 1.4),
          ),
          const SizedBox(height: 6),
          Text(
            comPersona('Limite: o JARVIS do PC ainda fala jarvis/2 e não assina. Até ele ' 'ser atualizado, o túnel aceita a conexão mas recusa o comando — ' 'nada executa sem a assinatura.'),
            key: ValueKey('ponte-remota-limite'),
            style: TextStyle(
                fontSize: 10, color: Color(0xFFFFC66D), height: 1.4),
          ),
        ],
      ),
    );
  }
}
