// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/administracao.dart';

void main() {
  // ---------------------------------------------------------- risco
  final pagar = classificarPedido('pagar a conta de luz');
  assert(pagar.risco == NivelRisco.proibido);
  assert(pagar.bloqueado);
  assert(!podeExecutarPedido(pagar, confirmado: true));

  final enviar = classificarPedido('enviar e-mail para o João');
  assert(enviar.area == AreaAdministracao.agendaEmail);
  assert(enviar.risco == NivelRisco.alto);
  assert(!podeExecutarPedido(enviar));
  assert(podeExecutarPedido(enviar, confirmado: true));

  final lotePedido = classificarPedido('responder em lote os e-mails');
  assert(lotePedido.area == AreaAdministracao.agendaEmail);
  assert(lotePedido.risco == NivelRisco.medio);

  final leitura = classificarPedido('resuma minhas notas');
  assert(leitura.risco == NivelRisco.baixo);
  assert(podeExecutarPedido(leitura));

  final cenaPedido = classificarPedido('executar cena cinema');
  assert(cenaPedido.area == AreaAdministracao.casaRotinas);
  assert(cenaPedido.exigeConfirmacao);

  // ------------------------------------------------- arquivos e notas
  const pastas = <PastaAutorizada>[
    PastaAutorizada(
      apelido: 'Notas',
      caminho: 'Cofre/Notas',
      permissoes: [PermissaoPasta.ler, PermissaoPasta.resumir, PermissaoPasta.organizar],
    ),
    PastaAutorizada(
      apelido: 'Trabalho',
      caminho: 'Cofre/Trabalho',
      permissoes: [PermissaoPasta.organizar],
    ),
  ];
  assert(normalizarCaminho(r'Cofre\Notas\..\Trabalho\a.md') == 'Cofre/Trabalho/a.md');
  assert(validarAcessoArquivo('Cofre/Notas/ideias.md', pastas) == null);
  assert(validarAcessoArquivo('Cofre/Notas/../../etc/passwd', pastas) != null);
  assert(validarAcessoArquivo('Cofre/Trabalho/x.md', pastas) != null);
  assert(validarAcessoArquivo('Cofre/Trabalho/x.md', pastas,
          permissao: PermissaoPasta.organizar) ==
      null);

  final notas = [
    NotaLocal(
      id: 'n1',
      titulo: 'Reunião com cliente',
      conteudo: 'Prazos e valores do contrato. Primeira frase. Segunda frase.',
      caminho: 'Cofre/Notas/reuniao.md',
      atualizadoEm: DateTime(2026, 12, 22),
    ),
    NotaLocal(
      id: 'n2',
      titulo: 'Trabalho: proposta',
      conteudo: 'Rascunho da proposta comercial.',
      caminho: 'Cofre/Notas/proposta.md',
      atualizadoEm: DateTime(2026, 12, 21),
    ),
    NotaLocal(
      id: 'n3',
      titulo: 'Segredo solto',
      conteudo: 'contrato fora da pasta autorizada',
      caminho: 'Download/segredo.md',
      atualizadoEm: DateTime(2026, 12, 22),
    ),
  ];
  final achados = pesquisarNotas('contrato', notas, pastas);
  assert(achados.length == 1);
  assert(achados.first.id == 'n1');
  assert(pesquisarNotas('segredo', notas, pastas).isEmpty);
  assert(resumirNota(notas.first, limite: 20).length <= 21);

  final sugestoes = sugerirOrganizacao(notas, pastas);
  assert(sugestoes.length == 1);
  assert(sugestoes.first.notaId == 'n2');
  assert(sugestoes.first.pastaSugerida == 'Cofre/Trabalho');

  // --------------------------------------------- lote de respostas
  var lote = criarLoteRespostas(
    id: 'lote-1',
    titulo: 'Convites',
    itens: [
      (destinatario: 'joao@exemplo.com', assunto: 'Re: reunião', corpo: 'Aceito.'),
      (destinatario: 'maria@exemplo.com', assunto: 'Re: proposta', corpo: 'Recuso.'),
    ],
    agora: DateTime(2026, 12, 22),
  );
  assert(lote.total == 2);
  assert(lote.pendentes == 2);
  assert(validarLoteRespostas(lote) == null);
  var preparo = prepararLoteRespostas(lote);
  assert(!preparo.podePreparar);
  assert(preparo.prontos.isEmpty);
  assert(preparo.resumo.contains('Nada é enviado'));

  lote = aprovarItemLote(lote, 'item-1');
  assert(lote.aprovados == 1 && lote.pendentes == 1);
  assert(!prepararLoteRespostas(lote).podePreparar);
  lote = revisarItemLote(lote, 'item-2',
      situacao: SituacaoItemLote.aprovado, novoCorpo: 'Recuso com atenção.');
  preparo = prepararLoteRespostas(lote);
  assert(preparo.podePreparar);
  assert(preparo.prontos.length == 2);
  assert(preparo.prontos.last.corpo == 'Recuso com atenção.');

  final lidos = lotesDeJson(jsonDeLotes([lote]));
  assert(lidos.length == 1);
  assert(lidos.first.aprovados == 2);

  var lote2 = criarLoteRespostas(
    id: 'lote-2',
    titulo: 'Avisos',
    itens: [
      (destinatario: 'a@exemplo.com', assunto: 'A', corpo: 'B'),
    ],
  );
  lote2 = rejeitarItemLote(lote2, 'item-1');
  assert(!prepararLoteRespostas(lote2).podePreparar);

  // -------------------------------------------------- PC conectado
  final agora = DateTime(2026, 12, 22, 9, 0);
  final transf = criarTransferenciaTarefa(
    id: 't1',
    titulo: 'Organizar estudo',
    passoAtual: 2,
    totalPassos: 4,
    origem: 'celular',
    destino: 'pc-sala',
    segredo: 'segredo-forte',
    agora: agora,
  );
  assert(transf != null);
  final assinada = transf!;
  assert(conferirTransferencia(assinada, segredo: 'segredo-forte', agora: agora));
  assert(!conferirTransferencia(assinada, segredo: 'errado', agora: agora));
  assert(!conferirTransferencia(assinada,
      segredo: 'segredo-forte', agora: agora.add(const Duration(minutes: 11))));
  assert(criarTransferenciaTarefa(
        id: 't2',
        titulo: 'X',
        passoAtual: 0,
        totalPassos: 1,
        origem: 'celular',
        destino: 'pc',
        segredo: '  ',
      ) ==
      null);
  final transfLida = TransferenciaTarefa.deJson(
    assinada.paraJson(),
  );
  assert(transfLida != null && transfLida.id == 't1' && transfLida.passoAtual == 2);
  assert(conferirTransferencia(transfLida!, segredo: 'segredo-forte', agora: agora));
  final adulterada = TransferenciaTarefa.deJson({
    ...assinada.paraJson(),
    'passoAtual': 3,
  });
  assert(adulterada != null);
  assert(!conferirTransferencia(adulterada!, segredo: 'segredo-forte', agora: agora));
  // Vetor conhecido de HMAC-SHA256 (RFC 4231, caso 1).
  assert(assinaturaDeTransferencia(
        id: 'id',
        titulo: 'The quick brown fox jumps over the lazy dog',
        passoAtual: 0,
        totalPassos: 1,
        origem: '',
        destino: 'd',
        criadaEm: DateTime.utc(1970),
        expiraEm: DateTime.utc(1970),
        segredo: 'key',
      ).length ==
      64);
  assert(conferirTransferencia(
      assinada, segredo: 'segredo-forte', agora: assinada.criadaEm));

  // -------------------------------------------------- casa e rotinas
  final cena = CenaCasa(
    id: 'cena-cinema',
    nome: 'Cinema',
    acoes: const [
      AcaoCasa(tipo: TipoAcaoCasa.luz, alvo: 'sala', ligar: false),
      AcaoCasa(tipo: TipoAcaoCasa.musica, alvo: 'playlist filme'),
    ],
  );
  assert(validarCenaCasa(cena) == null);
  assert(cenasQueCasam('modo cinema', [cena]).length == 1);
  final semConfirmar = executarCenaCasa(cena, confirmado: false);
  assert(!semConfirmar.executada);
  assert(semConfirmar.motivo == 'aguardando_confirmacao');
  assert(semConfirmar.acoes.length == 2);
  final confirmada = executarCenaCasa(cena, confirmado: true);
  assert(confirmada.executada);
  assert(executarCenaCasa(null, confirmado: true).motivo == 'nao_encontrada');
  final cenasLidas = cenasDeJson(jsonDeCenas([cena]));
  assert(cenasLidas.length == 1 && cenasLidas.first.acoes.length == 2);

  // ------------------------------------------ plugins e habilidades
  const plugin = PluginHabilidade(
    id: 'notas-obsidian',
    nome: 'Notas Obsidian',
    descricao: 'Lê notas do cofre local.',
    escopos: ['ler_notas', 'ler_arquivos'],
  );
  assert(validarPlugin(plugin) == null);
  assert(pluginPodeAcessar(plugin, 'ler_notas'));
  assert(!pluginPodeAcessar(plugin, 'ler_email'));
  assert(!pluginPodeAcessar(plugin.copiarCom(ativo: false), 'ler_notas'));
  const pluginRuim = PluginHabilidade(
    id: 'plugin-ruim',
    nome: 'Plugin ruim',
    escopos: ['*'],
  );
  assert(validarPlugin(pluginRuim) != null);
  const pluginMaiusculo = PluginHabilidade(
    id: 'Plugin',
    nome: 'Plugin',
    escopos: ['ler_notas'],
  );
  assert(validarPlugin(pluginMaiusculo) != null);
  var plugins = registrarPlugin(const <PluginHabilidade>[], plugin);
  assert(plugins.length == 1);
  plugins = registrarPlugin(plugins, pluginRuim);
  assert(plugins.length == 1);
  final pluginsLidos = pluginsDeJson(jsonDePlugins(plugins));
  assert(pluginsLidos.length == 1 && pluginsLidos.first.id == 'notas-obsidian');
  assert(pluginsAtivos(plugins).length == 1);

  // ---------------------------------------------- modelo local
  const padrao = PoliticaModeloLocal();
  assert(decidirMotorResposta(
          politica: padrao, precisaRaciocinio: false, temRede: true)
      .motor == MotorResposta.nuvem);
  assert(decidirMotorResposta(
          politica: padrao, precisaRaciocinio: false, temRede: false)
      .motor == MotorResposta.nenhum);
  const local = PoliticaModeloLocal(
    preferirLocal: true,
    modeloLocal: 'modelo-pequeno',
    disponivel: true,
  );
  assert(decidirMotorResposta(
          politica: local, precisaRaciocinio: false, temRede: true)
      .motor == MotorResposta.local);
  assert(decidirMotorResposta(
          politica: local, precisaRaciocinio: true, temRede: true)
      .motor == MotorResposta.nuvem);
  assert(decidirMotorResposta(
          politica: local, precisaRaciocinio: true, temRede: false)
      .motor == MotorResposta.local);
  final politicaLida = PoliticaModeloLocal.deJson(local.paraJson());
  assert(politicaLida.preferirLocal && politicaLida.disponivel);

  // HMAC-SHA256 local confere com vetor conhecido (RFC 4231, caso 1).
  assert(hmacSha256Hex('key', 'The quick brown fox jumps over the lazy dog') ==
      'f7bc83f430538424b13298e6aa6fb143ef4d59a14946175997479dbc2d1a3cd8');

  print('ok — administração ampliada e ecossistema');
}
