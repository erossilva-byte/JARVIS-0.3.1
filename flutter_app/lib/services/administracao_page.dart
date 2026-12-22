import 'package:material_ui/material_ui.dart';

import '../core/administracao.dart';
import '../ui_common.dart';
import 'administracao_store.dart';

/// Administração ampliada da Fase 6: pastas autorizadas, respostas em lote
/// com revisão, cenas da casa com confirmação, plugins declarativos e
/// política de modelo local.
///
/// A tela diz o que é de verdade: nada é enviado, apagado nem movido sozinho.
/// O lote só fica pronto depois da revisão item a item; a cena só é aprovada
/// depois do “sim”; e a execução de cena aqui é registro local — o app não
/// aciona aparelhos externos neste bloco.
class AdministracaoPage extends StatefulWidget {
  const AdministracaoPage({super.key, this.store});

  final AdministracaoStore? store;

  @override
  State<AdministracaoPage> createState() => _AdministracaoPageState();
}

class _AdministracaoPageState extends State<AdministracaoPage> {
  AdministracaoStore? _store;
  bool _carregando = true;
  String? _erro;

  List<PastaAutorizada> _pastas = const [];
  LoteRespostas? _lote;
  List<CenaCasa> _cenas = const [];
  List<PluginHabilidade> _plugins = const [];
  PoliticaModeloLocal _politica = const PoliticaModeloLocal();

  final _pastaApelido = TextEditingController();
  final _pastaCaminho = TextEditingController();
  bool _permLer = true;
  bool _permResumir = false;
  bool _permOrganizar = false;

  final _loteDestinatario = TextEditingController();
  final _loteAssunto = TextEditingController();
  final _loteCorpo = TextEditingController();

  final _cenaNome = TextEditingController();
  final _cenaLuz = TextEditingController();
  final _cenaMusica = TextEditingController();
  String? _cenaConfirmando;
  String _resultadoCena = '';

  final _pluginId = TextEditingController();
  final _pluginNome = TextEditingController();
  final Set<String> _pluginEscopos = <String>{};

  final _modeloLocal = TextEditingController();

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _pastaApelido.dispose();
    _pastaCaminho.dispose();
    _loteDestinatario.dispose();
    _loteAssunto.dispose();
    _loteCorpo.dispose();
    _cenaNome.dispose();
    _cenaLuz.dispose();
    _cenaMusica.dispose();
    _pluginId.dispose();
    _pluginNome.dispose();
    _modeloLocal.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    try {
      final store = widget.store ?? await AdministracaoStore.abrir();
      if (!mounted) return;
      final lotes = store.lotes();
      final politica = store.politica();
      setState(() {
        _store = store;
        _pastas = store.pastas();
        _lote = lotes.isEmpty ? null : lotes.last;
        _cenas = store.cenas();
        _plugins = store.plugins();
        _politica = politica;
        _modeloLocal.text = politica.modeloLocal;
        _carregando = false;
        _erro = null;
      });
    } catch (erro) {
      if (!mounted) return;
      setState(() {
        _erro = 'Não consegui abrir a administração: $erro';
        _carregando = false;
      });
    }
  }

  void _snack(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  // ------------------------------------------------------------- pastas

  Future<void> _adicionarPasta() async {
    final store = _store;
    if (store == null) return;
    final apelido = _pastaApelido.text.trim();
    final caminho = normalizarCaminho(_pastaCaminho.text);
    if (apelido.isEmpty || caminho.isEmpty) {
      _snack('Informe o apelido e o caminho da pasta.');
      return;
    }
    if (_pastas.length >= limitePastasAutorizadas) {
      _snack('Limite de $limitePastasAutorizadas pastas autorizadas.');
      return;
    }
    if (_pastas.any((p) => p.caminho == caminho)) {
      _snack('Essa pasta já está autorizada.');
      return;
    }
    final permissoes = <PermissaoPasta>[
      if (_permLer) PermissaoPasta.ler,
      if (_permResumir) PermissaoPasta.resumir,
      if (_permOrganizar) PermissaoPasta.organizar,
    ];
    if (permissoes.isEmpty) {
      _snack('Escolha ao menos uma permissão para a pasta.');
      return;
    }
    final nova = PastaAutorizada(
      apelido: apelido,
      caminho: caminho,
      permissoes: permissoes,
    );
    final lista = [..._pastas, nova];
    final ok = await store.salvarPastas(lista);
    if (!ok) {
      _snack('Não foi possível gravar as pastas.');
      return;
    }
    _pastaApelido.clear();
    _pastaCaminho.clear();
    setState(() {
      _pastas = lista;
      _permLer = true;
      _permResumir = false;
      _permOrganizar = false;
    });
    _snack('Pasta autorizada: $apelido.');
  }

  Future<void> _removerPasta(PastaAutorizada pasta) async {
    final store = _store;
    if (store == null) return;
    final lista = _pastas.where((p) => p.caminho != pasta.caminho).toList();
    final ok = await store.salvarPastas(lista);
    if (!ok) {
      _snack('Não foi possível gravar as pastas.');
      return;
    }
    setState(() => _pastas = lista);
  }

  // --------------------------------------------------------------- lote

  Future<void> _salvarLote(LoteRespostas novo) async {
    final store = _store;
    if (store == null) return;
    final lotes = store.lotes();
    final existe = lotes.any((l) => l.id == novo.id);
    final lista = existe
        ? lotes.map((l) => l.id == novo.id ? novo : l).toList()
        : [...lotes, novo];
    final ok = await store.salvarLotes(lista);
    if (!ok) {
      _snack('Não foi possível gravar o lote.');
      return;
    }
    setState(() => _lote = novo);
  }

  Future<void> _adicionarItemLote() async {
    final destinatario = _loteDestinatario.text.trim();
    if (destinatario.isEmpty) {
      _snack('Informe o destinatário do item.');
      return;
    }
    final atual = _lote;
    final item = ItemLoteResposta(
      id: 'item-${(atual?.itens.length ?? 0) + 1}',
      destinatario: destinatario,
      assunto: _loteAssunto.text.trim(),
      corpo: _loteCorpo.text.trim(),
    );
    final agora = DateTime.now();
    final novo = atual == null
        ? LoteRespostas(
            id: 'lote_${agora.microsecondsSinceEpoch}',
            titulo: 'Lote de ${agora.day.toString().padLeft(2, '0')}/'
                '${agora.month.toString().padLeft(2, '0')}',
            itens: [item],
            criadoEm: agora,
          )
        : LoteRespostas(
            id: atual.id,
            titulo: atual.titulo,
            itens: [...atual.itens, item],
            criadoEm: atual.criadoEm,
          );
    final erro = validarLoteRespostas(novo);
    if (erro != null) {
      _snack(erro);
      return;
    }
    _loteDestinatario.clear();
    _loteAssunto.clear();
    _loteCorpo.clear();
    await _salvarLote(novo);
    _snack('Item adicionado ao lote; ele espera sua revisão.');
  }

  Future<void> _revisarItemLote(String itemId, bool aprovar) async {
    final atual = _lote;
    if (atual == null) return;
    final novo = aprovar
        ? aprovarItemLote(atual, itemId)
        : rejeitarItemLote(atual, itemId);
    await _salvarLote(novo);
  }

  // -------------------------------------------------------------- cenas

  Future<void> _adicionarCena() async {
    final store = _store;
    if (store == null) return;
    final nome = _cenaNome.text.trim();
    if (nome.isEmpty) {
      _snack('Informe o nome da cena.');
      return;
    }
    final luz = _cenaLuz.text.trim();
    final musica = _cenaMusica.text.trim();
    if (luz.isEmpty && musica.isEmpty) {
      _snack('Informe ao menos uma ação: luz ou música.');
      return;
    }
    final agora = DateTime.now();
    final cena = CenaCasa(
      id: 'cena_${agora.microsecondsSinceEpoch}',
      nome: nome,
      acoes: [
        if (luz.isNotEmpty)
          AcaoCasa(tipo: TipoAcaoCasa.luz, alvo: luz),
        if (musica.isNotEmpty)
          AcaoCasa(tipo: TipoAcaoCasa.musica, alvo: musica),
      ],
    );
    final erro = validarCenaCasa(cena);
    if (erro != null) {
      _snack(erro);
      return;
    }
    final lista = [..._cenas, cena];
    final ok = await store.salvarCenas(lista);
    if (!ok) {
      _snack('Não foi possível gravar a cena.');
      return;
    }
    _cenaNome.clear();
    _cenaLuz.clear();
    _cenaMusica.clear();
    setState(() => _cenas = lista);
    _snack('Cena “$nome” guardada; ela só roda com confirmação.');
  }

  Future<void> _removerCena(CenaCasa cena) async {
    final store = _store;
    if (store == null) return;
    final lista = _cenas.where((c) => c.id != cena.id).toList();
    final ok = await store.salvarCenas(lista);
    if (!ok) {
      _snack('Não foi possível gravar as cenas.');
      return;
    }
    setState(() {
      _cenas = lista;
      if (_cenaConfirmando == cena.id) _cenaConfirmando = null;
    });
  }

  void _concluirCena(CenaCasa cena) {
    final resultado = executarCenaCasa(cena, confirmado: true);
    setState(() {
      _cenaConfirmando = null;
      _resultadoCena = resultado.executada
          ? 'Cena “${cena.nome}” aprovada: ${resultado.acoes.length} ação(ões) '
              'registrada(s). Simulação local: o app não aciona aparelhos '
              'externos neste bloco.'
          : 'A cena não foi executada (${resultado.motivo}).';
    });
    _snack(_resultadoCena);
  }

  // ------------------------------------------------------------ plugins

  Future<void> _adicionarPlugin() async {
    final store = _store;
    if (store == null) return;
    final novo = PluginHabilidade(
      id: _pluginId.text.trim(),
      nome: _pluginNome.text.trim(),
      escopos: _pluginEscopos.toList(),
    );
    final erro = validarPlugin(novo);
    if (erro != null) {
      _snack(erro);
      return;
    }
    final lista = registrarPlugin(_plugins, novo);
    if (lista.length == _plugins.length &&
        !_plugins.any((p) => p.id == novo.id)) {
      _snack('Limite de $limitePlugins plugins atingido.');
      return;
    }
    final ok = await store.salvarPlugins(lista);
    if (!ok) {
      _snack('Não foi possível gravar os plugins.');
      return;
    }
    _pluginId.clear();
    _pluginNome.clear();
    _pluginEscopos.clear();
    setState(() => _plugins = lista);
    _snack('Plugin registrado: ${novo.nome}.');
  }

  Future<void> _alternarPlugin(PluginHabilidade plugin, bool ativo) async {
    final store = _store;
    if (store == null) return;
    final lista = _plugins
        .map((p) => p.id == plugin.id ? p.copiarCom(ativo: ativo) : p)
        .toList();
    final ok = await store.salvarPlugins(lista);
    if (!ok) {
      _snack('Não foi possível gravar os plugins.');
      return;
    }
    setState(() => _plugins = lista);
  }

  Future<void> _removerPlugin(PluginHabilidade plugin) async {
    final store = _store;
    if (store == null) return;
    final lista = _plugins.where((p) => p.id != plugin.id).toList();
    final ok = await store.salvarPlugins(lista);
    if (!ok) {
      _snack('Não foi possível gravar os plugins.');
      return;
    }
    setState(() => _plugins = lista);
  }

  // ------------------------------------------------------- modelo local

  Future<void> _salvarPolitica(PoliticaModeloLocal politica) async {
    final store = _store;
    if (store == null) return;
    setState(() => _politica = politica);
    final ok = await store.salvarPolitica(politica);
    if (!ok) _snack('Não foi possível gravar a política de modelo local.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Administração ampliada',
            style: TextStyle(fontSize: 15)),
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _erro != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Text(_erro!,
                        style: const TextStyle(
                            fontSize: 12, color: Color(0xFFFF8A80))),
                  ),
                )
              : ListView(padding: const EdgeInsets.all(16), children: [
                  const Eyebrow('FASE 6 · ADMINISTRAÇÃO AMPLIADA'),
                  const SizedBox(height: 7),
                  Text(
                    'Pastas liberadas, respostas em lote, cenas, plugins e modelo '
                    'local. O JARVIS lê, resume e prepara; enviar, apagar, '
                    'cancelar ou executar cena exige o seu “sim”.',
                    style: TextStyle(color: muted, fontSize: 11, height: 1.45),
                  ),
                  _tituloSecao('PASTAS AUTORIZADAS'),
                  ..._secaoPastas(),
                  _tituloSecao('RESPOSTAS EM LOTE COM REVISÃO'),
                  ..._secaoLote(),
                  _tituloSecao('CENAS DA CASA'),
                  ..._secaoCenas(),
                  _tituloSecao('PLUGINS E HABILIDADES'),
                  ..._secaoPlugins(),
                  _tituloSecao('MODELO LOCAL'),
                  ..._secaoModeloLocal(),
                ]),
    );
  }

  Widget _tituloSecao(String texto) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Eyebrow(texto),
      );

  Widget _cartao(Widget filho) => Container(
        padding: const EdgeInsets.all(12),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: panel,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: cyan.withValues(alpha: .12)),
        ),
        child: filho,
      );

  InputDecoration _campo(String rotulo) => InputDecoration(
        labelText: rotulo,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      );

  List<Widget> _secaoPastas() => [
        _cartao(Column(children: [
          TextField(
            key: const ValueKey('admin-pasta-apelido'),
            controller: _pastaApelido,
            style: const TextStyle(fontSize: 12),
            decoration: _campo('Apelido (ex.: Notas)'),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('admin-pasta-caminho'),
            controller: _pastaCaminho,
            style: const TextStyle(fontSize: 12),
            decoration: _campo('Caminho (ex.: Cofre/Notas)'),
          ),
          const SizedBox(height: 6),
          Wrap(spacing: 12, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              Checkbox(
                key: const ValueKey('admin-perm-ler'),
                value: _permLer,
                onChanged: (v) => setState(() => _permLer = v == true),
              ),
              const Text('Ler', style: TextStyle(fontSize: 11)),
            ]),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Checkbox(
                key: const ValueKey('admin-perm-resumir'),
                value: _permResumir,
                onChanged: (v) => setState(() => _permResumir = v == true),
              ),
              const Text('Resumir', style: TextStyle(fontSize: 11)),
            ]),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Checkbox(
                key: const ValueKey('admin-perm-organizar'),
                value: _permOrganizar,
                onChanged: (v) => setState(() => _permOrganizar = v == true),
              ),
              const Text('Organizar', style: TextStyle(fontSize: 11)),
            ]),
          ]),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              key: const ValueKey('admin-pasta-adicionar'),
              onPressed: _adicionarPasta,
              icon: const Icon(Icons.folder_special_outlined, size: 17),
              label: const Text('Autorizar pasta'),
            ),
          ),
        ])),
        if (_pastas.isEmpty)
          Text('Nenhuma pasta autorizada. Sem pasta liberada, nada é lido.',
              style: TextStyle(fontSize: 11, color: muted))
        else
          for (final pasta in _pastas)
            _cartao(Row(children: [
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(pasta.apelido,
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600)),
                      Text(
                        '${pasta.caminho} · '
                        '${pasta.permissoes.map((p) => p.name).join(', ')}',
                        style: TextStyle(fontSize: 10, color: muted),
                      ),
                    ]),
              ),
              IconButton(
                key: ValueKey('admin-pasta-remover-${pasta.caminho}'),
                tooltip: 'Remover pasta',
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                onPressed: () => _removerPasta(pasta),
              ),
            ])),
      ];

  List<Widget> _secaoLote() {
    final lote = _lote;
    final preparo = lote == null ? null : prepararLoteRespostas(lote);
    return [
      _cartao(Column(children: [
        TextField(
          key: const ValueKey('admin-lote-destinatario'),
          controller: _loteDestinatario,
          style: const TextStyle(fontSize: 12),
          decoration: _campo('Destinatário (e-mail ou nome)'),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey('admin-lote-assunto'),
          controller: _loteAssunto,
          style: const TextStyle(fontSize: 12),
          decoration: _campo('Assunto'),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey('admin-lote-corpo'),
          controller: _loteCorpo,
          maxLines: 2,
          style: const TextStyle(fontSize: 12),
          decoration: _campo('Resposta sugerida'),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            key: const ValueKey('admin-lote-adicionar'),
            onPressed: _adicionarItemLote,
            icon: const Icon(Icons.playlist_add_rounded, size: 17),
            label: const Text('Adicionar ao lote'),
          ),
        ),
      ])),
      if (lote == null)
        Text('Nenhum lote aberto. Adicione um item para começar.',
            style: TextStyle(fontSize: 11, color: muted))
      else ...[
        _cartao(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(lote.titulo,
              style:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          for (final item in lote.itens)
            Container(
              key: ValueKey('admin-lote-item-${item.id}'),
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${item.destinatario} · ${item.assunto}',
                        style: const TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w600)),
                    if (item.corpo.isNotEmpty)
                      Text(item.corpo,
                          style: TextStyle(fontSize: 10.5, color: muted)),
                    const SizedBox(height: 4),
                    Wrap(spacing: 6, runSpacing: 4, children: [
                      Text(
                        switch (item.situacao) {
                          SituacaoItemLote.pendenteRevisao =>
                            'Aguardando revisão',
                          SituacaoItemLote.aprovado => 'Aprovado',
                          SituacaoItemLote.rejeitado => 'Rejeitado',
                        },
                        style: TextStyle(
                          fontSize: 10,
                          color: item.situacao == SituacaoItemLote.aprovado
                              ? const Color(0xFF64E6B1)
                              : item.situacao == SituacaoItemLote.rejeitado
                                  ? const Color(0xFFFF8A80)
                                  : const Color(0xFFFFC66D),
                        ),
                      ),
                      if (item.situacao != SituacaoItemLote.aprovado)
                        TextButton(
                          key: ValueKey('admin-lote-aprovar-${item.id}'),
                          onPressed: () =>
                              _revisarItemLote(item.id, true),
                          child: const Text('Aprovar'),
                        ),
                      if (item.situacao != SituacaoItemLote.rejeitado)
                        TextButton(
                          key: ValueKey('admin-lote-rejeitar-${item.id}'),
                          onPressed: () =>
                              _revisarItemLote(item.id, false),
                          child: const Text('Rejeitar'),
                        ),
                    ]),
                  ]),
            ),
          const SizedBox(height: 4),
          Text(
            preparo?.resumo ?? '',
            key: const ValueKey('admin-lote-resumo'),
            style: TextStyle(fontSize: 10.5, color: muted, height: 1.4),
          ),
          if (preparo != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                preparo.podePreparar
                    ? 'Lote revisado: ${preparo.prontos.length} item(ns) '
                        'aprovado(s). Pronto para preparar no app — nada é '
                        'enviado daqui.'
                    : 'Complete a revisão: o lote só fica pronto quando não '
                        'há item aguardando revisão e há algo aprovado.',
                style: TextStyle(
                  fontSize: 10.5,
                  color: preparo.podePreparar
                      ? const Color(0xFF64E6B1)
                      : const Color(0xFFFFC66D),
                ),
              ),
            ),
        ])),
      ],
    ];
  }

  List<Widget> _secaoCenas() => [
        _cartao(Column(children: [
          TextField(
            key: const ValueKey('admin-cena-nome'),
            controller: _cenaNome,
            style: const TextStyle(fontSize: 12),
            decoration: _campo('Nome da cena (ex.: Cinema)'),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('admin-cena-luz'),
            controller: _cenaLuz,
            style: const TextStyle(fontSize: 12),
            decoration: _campo('Luz (alvo; opcional)'),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('admin-cena-musica'),
            controller: _cenaMusica,
            style: const TextStyle(fontSize: 12),
            decoration: _campo('Música (alvo; opcional)'),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              key: const ValueKey('admin-cena-adicionar'),
              onPressed: _adicionarCena,
              icon: const Icon(Icons.theater_comedy_outlined, size: 17),
              label: const Text('Guardar cena'),
            ),
          ),
        ])),
        if (_cenas.isEmpty)
          Text('Nenhuma cena guardada.',
              style: TextStyle(fontSize: 11, color: muted))
        else
          for (final cena in _cenas)
            _cartao(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text(cena.nome,
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600)),
                ),
                IconButton(
                  key: ValueKey('admin-cena-remover-${cena.id}'),
                  tooltip: 'Remover cena',
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  onPressed: () => _removerCena(cena),
                ),
              ]),
              Text(
                cena.acoes
                    .map((a) => '${a.tipo.rotulo}: ${a.alvo}')
                    .join(' · '),
                style: TextStyle(fontSize: 10, color: muted),
              ),
              const SizedBox(height: 6),
              if (_cenaConfirmando == cena.id)
                Wrap(spacing: 8, children: [
                  Text('Confirma a cena “${cena.nome}”? Nada muda sem o sim.',
                      style: const TextStyle(
                          fontSize: 10.5, color: Color(0xFFFFC66D))),
                  FilledButton(
                    key: ValueKey('admin-cena-confirmar-${cena.id}'),
                    onPressed: () => _concluirCena(cena),
                    child: const Text('Confirmar'),
                  ),
                  TextButton(
                    key: ValueKey('admin-cena-cancelar-${cena.id}'),
                    onPressed: () => setState(() => _cenaConfirmando = null),
                    child: const Text('Cancelar'),
                  ),
                ])
              else
                OutlinedButton.icon(
                  key: ValueKey('admin-cena-pedir-${cena.id}'),
                  onPressed: () => setState(() {
                    _cenaConfirmando = cena.id;
                    _resultadoCena = '';
                  }),
                  icon: const Icon(Icons.play_arrow_rounded, size: 16),
                  label: const Text('Pedir cena'),
                ),
            ])),
        if (_resultadoCena.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 4),
            child: Text(_resultadoCena,
                key: const ValueKey('admin-cena-resultado'),
                style: TextStyle(fontSize: 10.5, color: muted)),
          ),
      ];

  List<Widget> _secaoPlugins() => [
        _cartao(Column(children: [
          TextField(
            key: const ValueKey('admin-plugin-id'),
            controller: _pluginId,
            style: const TextStyle(fontSize: 12),
            decoration: _campo('Identificação (ex.: notas-obsidian)'),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('admin-plugin-nome'),
            controller: _pluginNome,
            style: const TextStyle(fontSize: 12),
            decoration: _campo('Nome do plugin'),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: Text('Escopos permitidos (declarativos, sem código no app):',
                style: TextStyle(fontSize: 10, color: muted)),
          ),
          Wrap(spacing: 10, children: [
            for (final escopo in escoposPluginPermitidos)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Checkbox(
                  key: ValueKey('admin-escopo-$escopo'),
                  value: _pluginEscopos.contains(escopo),
                  onChanged: (v) => setState(() {
                    if (v == true) {
                      _pluginEscopos.add(escopo);
                    } else {
                      _pluginEscopos.remove(escopo);
                    }
                  }),
                ),
                Text(escopo, style: const TextStyle(fontSize: 10.5)),
              ]),
          ]),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              key: const ValueKey('admin-plugin-adicionar'),
              onPressed: _adicionarPlugin,
              icon: const Icon(Icons.extension_outlined, size: 17),
              label: const Text('Registrar plugin'),
            ),
          ),
        ])),
        if (_plugins.isEmpty)
          Text('Nenhum plugin registrado.',
              style: TextStyle(fontSize: 11, color: muted))
        else
          for (final plugin in _plugins)
            _cartao(Row(children: [
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(plugin.nome,
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600)),
                      Text(
                        '${plugin.id} · ${plugin.escopos.join(', ')}'
                        '${plugin.ativo ? '' : ' · desativado'}',
                        style: TextStyle(fontSize: 10, color: muted),
                      ),
                    ]),
              ),
              Switch(
                key: ValueKey('admin-plugin-ativo-${plugin.id}'),
                value: plugin.ativo,
                onChanged: (v) => _alternarPlugin(plugin, v),
              ),
              IconButton(
                key: ValueKey('admin-plugin-remover-${plugin.id}'),
                tooltip: 'Remover plugin',
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                onPressed: () => _removerPlugin(plugin),
              ),
            ])),
      ];

  List<Widget> _secaoModeloLocal() {
    final comRede = decidirMotorResposta(
        politica: _politica, precisaRaciocinio: false, temRede: true);
    final semRede = decidirMotorResposta(
        politica: _politica, precisaRaciocinio: true, temRede: false);
    return [
      // Material próprio para o SwitchListTile (ListTile) não ficar escondido
      // pelo DecoratedBox do cartão; o fundo do cartão continua visível.
      _cartao(Material(
          type: MaterialType.transparency,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SwitchListTile(
          key: const ValueKey('admin-modelo-preferir'),
          contentPadding: EdgeInsets.zero,
          title: const Text('Preferir o modelo local',
              style: TextStyle(fontSize: 12)),
          subtitle: Text('Quando o aparelho suportar e o modelo estiver baixado.',
              style: TextStyle(fontSize: 10, color: muted)),
          value: _politica.preferirLocal,
          onChanged: (v) => _salvarPolitica(PoliticaModeloLocal(
            preferirLocal: v,
            modeloLocal: _politica.modeloLocal,
            disponivel: _politica.disponivel,
            permiteNuvem: _politica.permiteNuvem,
          )),
        ),
        SwitchListTile(
          key: const ValueKey('admin-modelo-disponivel'),
          contentPadding: EdgeInsets.zero,
          title: const Text('Modelo local disponível neste aparelho',
              style: TextStyle(fontSize: 12)),
          subtitle: Text('Só fica ligado se o modelo estiver mesmo baixado.',
              style: TextStyle(fontSize: 10, color: muted)),
          value: _politica.disponivel,
          onChanged: (v) => _salvarPolitica(PoliticaModeloLocal(
            preferirLocal: _politica.preferirLocal,
            modeloLocal: _politica.modeloLocal,
            disponivel: v,
            permiteNuvem: _politica.permiteNuvem,
          )),
        ),
        SwitchListTile(
          key: const ValueKey('admin-modelo-nuvem'),
          contentPadding: EdgeInsets.zero,
          title: const Text('Permitir nuvem gratuita',
              style: TextStyle(fontSize: 12)),
          value: _politica.permiteNuvem,
          onChanged: (v) => _salvarPolitica(PoliticaModeloLocal(
            preferirLocal: _politica.preferirLocal,
            modeloLocal: _politica.modeloLocal,
            disponivel: _politica.disponivel,
            permiteNuvem: v,
          )),
        ),
        TextField(
          key: const ValueKey('admin-modelo-nome'),
          controller: _modeloLocal,
          style: const TextStyle(fontSize: 12),
          decoration: _campo('Nome do modelo local'),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            key: const ValueKey('admin-modelo-salvar'),
            onPressed: () => _salvarPolitica(PoliticaModeloLocal(
              preferirLocal: _politica.preferirLocal,
              modeloLocal: _modeloLocal.text.trim(),
              disponivel: _politica.disponivel,
              permiteNuvem: _politica.permiteNuvem,
            )),
            icon: const Icon(Icons.save_outlined, size: 16),
            label: const Text('Salvar política'),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Com rede: ${comRede.motor.rotulo.toLowerCase()} — ${comRede.motivo}\n'
          'Sem rede: ${semRede.motor.rotulo.toLowerCase()} — ${semRede.motivo}',
          key: const ValueKey('admin-modelo-decisao'),
          style: TextStyle(fontSize: 10.5, color: muted, height: 1.5),
        ),
      ]))),
    ];
  }
}
