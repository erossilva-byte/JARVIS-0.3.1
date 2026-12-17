import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../ui_common.dart';
import 'modo_confiante_store.dart';

/// O interruptor do modo confiante, na tela de acessibilidade.
///
/// O cartão diz exatamente o que muda: toques de navegação em apps conhecidos
/// saem sem a pergunta do "sim" e ganham o relato depois. Tudo o mais continua
/// perguntando — inclusive enviar, apagar e pagar.
class ModoConfianteCard extends StatefulWidget {
  const ModoConfianteCard({super.key, this.store});

  final PreferenciaModoConfiante? store;

  @override
  State<ModoConfianteCard> createState() => _ModoConfianteCardState();
}

class _ModoConfianteCardState extends State<ModoConfianteCard> {
  late final PreferenciaModoConfiante _store =
      widget.store ?? ModoConfianteStore();

  bool _ativo = false;
  bool _lido = false;
  bool _salvando = false;
  String _aviso = '';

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
  }

  Future<void> _alternar(bool valor) async {
    if (_salvando) return;
    setState(() {
      _salvando = true;
      _aviso = '';
    });
    try {
      await _store.definir(valor);
      if (!mounted) return;
      setState(() {
        _ativo = valor;
        _salvando = false;
        _aviso = valor
            ? 'Modo confiante ligado. Toques de navegação nos apps conhecidos '
                'saem sem perguntar e eu digo o que vi depois.'
            : 'Modo confiante desligado. Todo toque volta a perguntar antes.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _salvando = false;
        _aviso = 'Não consegui gravar a preferência neste aparelho.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;

    return Container(
      key: const ValueKey('modo-confiante-card'),
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: cores.surfaceContainerHighest.withValues(alpha: .30),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _ativo
              ? const Color(0xFF5BD6A6).withValues(alpha: .55)
              : cores.outlineVariant.withValues(alpha: .5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                _ativo
                    ? Icons.flash_on_rounded
                    : Icons.flash_off_rounded,
                size: 21,
                color: _ativo ? const Color(0xFF5BD6A6) : cores.primary,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Modo confiante do toque',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
              Switch(
                key: const ValueKey('modo-confiante-interruptor'),
                value: _ativo,
                onChanged: _lido && !_salvando ? _alternar : null,
              ),
            ],
          ),
          const SizedBox(height: 2),
          const Text(
            'Ligado, o toque de navegação em app conhecido sai sem a pergunta '
            'do “sim”. Eu confiro a tela depois e digo se ela mudou. Desligado, '
            'todo toque pergunta antes, como sempre.',
            key: ValueKey('modo-confiante-resumo'),
            style: TextStyle(fontSize: 11, height: 1.4),
          ),
          const SizedBox(height: 8),
          const Text(
            'SÓ NESTES CASOS',
            style: TextStyle(
                color: Color(0xFF5BD6A6),
                fontSize: 9.5,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          for (final regra in const [
            'app conhecido: WhatsApp, Telegram, Mensagens, Gmail, Maps, Waze, '
                'Spotify, YouTube, Chrome, Fotos, Ajustes, Relógio e Calendário',
            'a tela foi lida e não está protegida',
            'o botão está na tela agora',
            'o toque só navega, sem enviar, apagar ou pagar',
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 4, right: 6),
              child: Text(
                '• $regra',
                key: const ValueKey('modo-confiante-regra'),
                style: const TextStyle(fontSize: 10.5, height: 1.4),
              ),
            ),
          const SizedBox(height: 6),
          const Text(
            'O QUE ELE NÃO FAZ',
            style: TextStyle(
                color: Color(0xFFFFC66D),
                fontSize: 9.5,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          for (final limite in const [
            'não dispensa a pergunta em enviar, apagar, pagar ou ligar',
            'não age em app fora da lista, nem em tela sem leitura',
            'não promete sucesso: sem mudança na tela, o relato diz que não viu '
                'o efeito',
            'não liga sozinho: depende da autorização de leitura acima',
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 4, right: 6),
              child: Text(
                '• $limite',
                key: const ValueKey('modo-confiante-limite'),
                style:
                    const TextStyle(color: muted, fontSize: 10, height: 1.4),
              ),
            ),
          if (_aviso.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4, right: 6),
              child: Text(
                _aviso,
                key: const ValueKey('modo-confiante-aviso'),
                style: const TextStyle(
                    color: Color(0xFFFFC66D), fontSize: 10.5, height: 1.4),
              ),
            ),
        ],
      ),
    );
  }
}
