import 'package:material_ui/material_ui.dart';

import '../catalog.dart';
import '../core/estado_modulos.dart';
import '../core/tutorial.dart';
import '../ui_common.dart';
import 'aparelho_service.dart';
import 'permissao_contatos.dart';
import '../provider_settings_page.dart';
import 'sistema_android.dart';
import '../core/texto_vivo.dart';

/// Aba Tutorial: as chaves de cada serviço, a lista de permissões que este APK
/// pede e o estado real de cada função.
///
/// Nada aqui é promessa: o link abre o site oficial, o botão de permissão pede
/// ao Android de verdade e o estado dos módulos vem da mesma tabela que os
/// cartões das telas usam.
class TutorialPage extends StatefulWidget {
  const TutorialPage({super.key, this.servico});

  final AparelhoService? servico;

  @override
  State<TutorialPage> createState() => _TutorialPageState();
}

class _TutorialPageState extends State<TutorialPage> {
  late final AparelhoService servico = widget.servico ?? AparelhoService();
  String? aviso;
  bool ocupado = false;

  Future<void> _abrirLink(LinkDeChave link) async {
    final abriu = await SistemaAndroid.abrirUrl(link.url);
    if (!mounted) return;
    setState(() => aviso = abriu
        ? 'Abri ${link.provedor} no navegador. Copie a chave e cole em IA Core '
            '› Provedores de IA.'
        : 'Não consegui abrir o navegador. O endereço é ${link.url}');
  }

  Future<void> _pedir(PermissaoDoApp permissao) async {
    if (ocupado) return;
    setState(() {
      ocupado = true;
      aviso = null;
    });
    var mensagem = '';
    try {
      if (permissao.recurso == 'contatos') {
        // Contatos passa pela explicação antes do popup, como na central do
        // aparelho: um caminho só para a mesma permissão.
        final liberado = await garantirContatos(context, servico);
        mensagem = liberado
            ? 'Contatos liberados neste aparelho.'
            : 'Os contatos continuam sem acesso.';
      } else {
        final resposta = await servico.pedirPermissao(permissao.recurso);
        mensagem = resposta.mensagem;
      }
    } on AparelhoIndisponivel catch (erro) {
      mensagem = erro.mensagem;
    }
    if (!mounted) return;
    setState(() {
      ocupado = false;
      aviso = mensagem;
    });
  }

  Future<void> _abrirAjustes() async {
    String mensagem;
    try {
      mensagem = (await servico.abrirAjustes('app')).mensagem;
    } on AparelhoIndisponivel catch (erro) {
      mensagem = erro.mensagem;
    }
    if (!mounted) return;
    setState(() => aviso = mensagem);
  }

  void _abrirProvedores() {
    Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const ProviderSettingsPage()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: const Text('Tutorial', style: TextStyle(fontSize: 15))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
        children: [
          const Eyebrow('TUTORIAL'),
          const SizedBox(height: 7),
          const Text('O que este APK faz e o que ele precisa',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w300)),
          const SizedBox(height: 8),
          const Text(
              'As chaves de cada serviço de IA, a lista de permissões do '
              'aparelho e o estado real de cada função. O que não existe aqui '
              'está escrito como não existe.',
              style: TextStyle(color: muted, fontSize: 11, height: 1.5)),
          if (aviso != null) ...[
            const SizedBox(height: 12),
            Container(
              key: const ValueKey('tutorial-aviso'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: cyan.withValues(alpha: .08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: cyan.withValues(alpha: .25))),
              child: Text(aviso!,
                  style: const TextStyle(color: cyan, fontSize: 10.5, height: 1.45)),
            ),
          ],
          const SizedBox(height: 15),
          _cartaoChaves(),
          const SizedBox(height: 12),
          _cartaoPermissoes(),
          const SizedBox(height: 12),
          _cartaoLimites(),
          const SizedBox(height: 12),
          _cartaoFuncoes(),
          const SizedBox(height: 12),
          _cartaoExemplos(),
          const SizedBox(height: 10),
          const FootnoteText(
              'Estado das funções conferido no código desta versão. O cartão '
              'de cada módulo mostra o detalhe completo e diz o que falta '
              'quando a função depende de outro aparelho.'),
        ],
      ),
    );
  }

  Widget _cartao(String titulo, Widget child) => Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
            color: panel,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cyan.withValues(alpha: .16))),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Eyebrow(titulo), const SizedBox(height: 11), child]),
      );

  Widget _cartaoChaves() => _cartao('1. CHAVES DE IA', Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(ondeColarAChave,
              style: const TextStyle(color: muted, fontSize: 10.5, height: 1.45)),
          const SizedBox(height: 10),
          for (final link in linksDeChave) _linhaDeChave(link),
          const SizedBox(height: 4),
          TextButton.icon(
            key: const ValueKey('tutorial-abrir-provedores'),
            onPressed: _abrirProvedores,
            icon: const Icon(Icons.psychology_rounded, size: 16),
            label: const Text('Abrir Provedores de IA e colar a chave',
                style: TextStyle(fontSize: 10)),
          ),
        ],
      ));

  Widget _linhaDeChave(LinkDeChave link) => Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(link.semChave ? Icons.bolt_rounded : Icons.key_rounded,
              color: link.semChave ? muted : cyan, size: 17),
          const SizedBox(width: 9),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(link.provedor,
                    style: const TextStyle(
                        fontSize: 11.5, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(link.uso,
                    style: const TextStyle(
                        color: muted, fontSize: 9.5)),
                if (link.semChave)
                  const Padding(
                    padding: EdgeInsets.only(top: 3),
                    child: Text('sem chave e sem cadastro',
                        style: TextStyle(
                            color: Color(0xFF64E6B1),
                            fontSize: 8.5,
                            fontWeight: FontWeight.w700)),
                  ),
              ])),
          if (!link.semChave)
            TextButton(
              key: ValueKey('tutorial-chave-${link.id}'),
              onPressed: ocupado ? null : () => _abrirLink(link),
              child: const Text('Pegar chave',
                  style: TextStyle(fontSize: 9.5)),
            ),
        ]),
      );

  Widget _cartaoPermissoes() => _cartao('2. PERMISSÕES', Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
              comPersona('O que o JARVIS pede ao Android, para quê e o que deixa de ' 'funcionar sem isso. “Pedir” abre o popup do Android; os acessos ' 'especiais ficam nos Ajustes do próprio app.'),
              style: TextStyle(color: muted, fontSize: 10.5, height: 1.45)),
          const SizedBox(height: 9),
          FilledButton.icon(
            key: const ValueKey('tutorial-ajustes'),
            onPressed: ocupado ? null : _abrirAjustes,
            icon: const Icon(Icons.settings_rounded, size: 17),
            label: Text(comPersona('Abrir Ajustes do JARVIS'),
                style: TextStyle(fontSize: 10)),
          ),
          const SizedBox(height: 11),
          for (final permissao in permissoesDoApp)
            _linhaDePermissao(permissao),
        ],
      ));

  Widget _linhaDePermissao(PermissaoDoApp permissao) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(
              permissao.especial
                  ? Icons.open_in_new_rounded
                  : Icons.verified_user_rounded,
              color: permissao.especial ? muted : cyan,
              size: 16),
          const SizedBox(width: 9),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Row(children: [
                  Expanded(
                      child: Text(permissao.nome,
                          style: const TextStyle(
                              fontSize: 11.5, fontWeight: FontWeight.w600))),
                  if (permissao.especial)
                    const Text('acesso especial',
                        style: TextStyle(
                            color: muted,
                            fontSize: 8,
                            fontWeight: FontWeight.w700)),
                ]),
                const SizedBox(height: 2),
                Text(permissao.porque,
                    style: const TextStyle(color: muted, fontSize: 9.5)),
                const SizedBox(height: 2),
                Text('sem ela: ${permissao.semEla}',
                    style: const TextStyle(
                        color: Color(0xFF63798B), fontSize: 9, height: 1.4)),
              ])),
          if (permissao.recurso.isNotEmpty)
            TextButton(
              key: ValueKey('tutorial-permitir-${permissao.chave}'),
              onPressed: ocupado ? null : () => _pedir(permissao),
              child: const Text('Pedir', style: TextStyle(fontSize: 9.5)),
            ),
        ]),
      );

  /// O que o app **não** pede, para ninguém procurar um popup que não existe.
  Widget _cartaoLimites() => _cartao('3. O QUE ELE NÃO FAZ', Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final limite in limitesDeAcao)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.info_outline_rounded, color: muted, size: 14),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(limite,
                        style:
                            const TextStyle(fontSize: 10, height: 1.4))),
              ]),
            ),
        ],
      ));

  Widget _cartaoFuncoes() {
    final grupos = <String>[];
    for (final modulo in modules) {
      if (!grupos.contains(modulo.group)) grupos.add(modulo.group);
    }
    return _cartao('4. O QUE O APP FAZ HOJE', Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final grupo in grupos) ...[
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 5),
            child: Text(grupo.toUpperCase(),
                style: const TextStyle(
                    color: Color(0xFF63798B),
                    fontSize: 8.5,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w700)),
          ),
          for (final modulo in modules.where((m) => m.group == grupo))
            _linhaDeFuncao(modulo),
          const SizedBox(height: 6),
        ],
      ],
    ));
  }

  Widget _linhaDeFuncao(JarvisModule modulo) {
    final situacao = situacaoDe(modulo.name);
    final cor = switch (situacao.estado) {
      EstadoModulo.pronto => const Color(0xFF64E6B1),
      EstadoModulo.parcial => const Color(0xFFFFC66D),
      EstadoModulo.ausente => const Color(0xFF8FA6B8),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(modulo.icon, color: cor, size: 15),
        const SizedBox(width: 9),
        Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
              Text(modulo.name,
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w600)),
              Text(situacao.titulo,
                  style: const TextStyle(color: muted, fontSize: 9.5)),
            ])),
        const SizedBox(width: 8),
        Text(_rotuloCurto(situacao.estado),
            style: TextStyle(
                color: cor, fontSize: 8, fontWeight: FontWeight.w700)),
      ]),
    );
  }

  String _rotuloCurto(EstadoModulo estado) => switch (estado) {
        EstadoModulo.pronto => 'funciona',
        EstadoModulo.parcial => 'em parte',
        EstadoModulo.ausente => 'não existe',
      };

  Widget _cartaoExemplos() => _cartao('5. COMO FALAR', Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final exemplo in exemplosDeFala)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text('• $exemplo',
                  style: const TextStyle(fontSize: 10.5, height: 1.4)),
            ),
        ],
      ));
}
