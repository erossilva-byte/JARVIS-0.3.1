import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:jarvis_nova/core/conversa.dart';
import 'package:jarvis_nova/core/mensagem_blocos.dart';
import 'package:jarvis_nova/core/palco.dart';

/// Teste puro dos blocos de conversa (Fase 6): `dart run tool/mensagem_blocos_test.dart`.
void main() {
  _jsonDosBlocos();
  _migracaoLegada();
  _conversaComBlocos();
  _textoDeBlocos();
  _conteudoParaProvedor();
  stdout.writeln('OK: mensagem em blocos — JSON, migração, texto e provedor');
}

BlocoImagem _imagem({String legenda = '', String origem = 'galeria'}) =>
    BlocoImagem(
      idLocal: 'img-1',
      mime: 'image/jpeg',
      textoAlternativo: 'Imagem anexada: painel',
      origem: origem == 'camera'
          ? OrigemImagem.camera
          : origem == 'palco'
              ? OrigemImagem.palco
              : origem == 'gerada'
                  ? OrigemImagem.gerada
                  : OrigemImagem.galeria,
      legenda: legenda,
      fonte: 'Wikimedia Commons',
      licenca: 'CC BY-SA',
      caminhoMiniatura: '/tmp/mini.jpg',
      largura: 512,
      altura: 384,
      dataMs: 1700000000000,
    );

BlocoCartao _cartao({TipoPalco tipo = TipoPalco.imagem}) => BlocoCartao(
      tipoPalco: tipo,
      titulo: 'Motor trifásico',
      url: 'https://commons.wikimedia.org/wiki/File:Motor.jpg',
      fonte: 'Wikimedia Commons',
      resumo: 'Motor elétrico de indução.',
      detalhe: '512 × 384',
      miniaturaUrl: 'https://upload.wikimedia.org/mini.jpg',
      caminhoMiniatura: '/tmp/palco-abc.jpg',
      textoAlternativo: 'Motor trifásico — Wikimedia Commons',
    );

void _jsonDosBlocos() {
  final blocos = <BlocoConversa>[
    const BlocoTexto('Olha esta foto'),
    _imagem(legenda: 'Painel'),
    _cartao(),
  ];
  final json = blocosParaJson(blocos);
  final voltou = blocosDeJson(jsonDecode(jsonEncode(json)));
  assert(voltou.length == 3, '${voltou.length}');
  assert(voltou[0] is BlocoTexto && (voltou[0] as BlocoTexto).texto == 'Olha esta foto');
  final imagem = voltou[1] as BlocoImagem;
  assert(imagem.idLocal == 'img-1');
  assert(imagem.origem == OrigemImagem.galeria);
  assert(imagem.legenda == 'Painel');
  assert(imagem.caminhoMiniatura == '/tmp/mini.jpg');
  assert(imagem.largura == 512 && imagem.altura == 384);
  final cartao = voltou[2] as BlocoCartao;
  assert(cartao.titulo == 'Motor trifásico');
  assert(cartao.tipoPalco == TipoPalco.imagem);
  assert(cartao.caminhoMiniatura == '/tmp/palco-abc.jpg');
  assert(cartao.rotuloTipo == 'Imagem');
  // Texto vazio e bloco inválido caem fora, sem derrubar o resto.
  final ruins = blocosDeJson([
    {'tipo': 'texto', 'texto': '   '},
    {'tipo': 'imagem', 'idLocal': ''},
    {'tipo': 'cartao', 'titulo': 'Sem link', 'url': 'javascript:alert(1)'},
    {'tipo': 'desconhecido'},
    'lixo',
    {'tipo': 'texto', 'texto': 'fica'},
  ]);
  assert(ruins.length == 1 && ruins.single is BlocoTexto);
  // Cartão com link inseguro não é gravado nem lido.
  final semLink = BlocoCartao.deJson({
    'titulo': 'Notícia',
    'url': 'http://inseguro.example/x',
  });
  assert(semLink == null || linkSeguro(semLink.url));
}

void _migracaoLegada() {
  final antiga = {'autor': 'user', 'texto': 'Bom dia, Jarvis'};
  final blocos = migrarBlocosDaMensagem(antiga);
  assert(blocos.length == 1);
  assert(blocos.single is BlocoTexto);
  assert((blocos.single as BlocoTexto).texto == 'Bom dia, Jarvis');
  assert(!antiga.containsKey('blocos'), 'não altera o mapa original');
  assert(mensagemDeBlocosLegado('   ').isEmpty);
  final migrado = jsonDecode(jsonDeMigracao(antiga)) as Map;
  assert((migrado['blocos'] as List).isNotEmpty);
  assert(migrado['texto'] == 'Bom dia, Jarvis');
  // Mensagem nova com blocos: migração não inventa BlocoTexto.
  final nova = {
    'autor': 'user',
    'texto': '',
    'blocos': [
      {'tipo': 'imagem', 'idLocal': 'img-9', 'textoAlternativo': 'Foto'},
    ],
  };
  final daNova = migrarBlocosDaMensagem(nova);
  assert(daNova.length == 1 && daNova.single is BlocoImagem);
}

void _conversaComBlocos() {
  final conversa = Conversa.nova(id: 'c', agora: DateTime.utc(2026, 12, 24));
  conversa.adicionar(MensagemConversa(
    autor: 'user',
    texto: '',
    blocos: [const BlocoTexto('O que é isso?'), _imagem(legenda: 'Painel')],
  ));
  assert(conversa.titulo == Conversa.tituloDe('O que é isso?'), conversa.titulo);
  final ultima = conversa.mensagens.last;
  assert(ultima.temImagem && !ultima.temCartao);
  assert(ultima.textoParaHistorico.isNotEmpty);
  assert(conversa.idsDeImagem.contains('img-1'));
  assert(conversa.idsDeImagem.length == 1);

  final json = jsonDecode(jsonEncode(conversa.paraJson())) as Map;
  final voltou = Conversa.deJson(json)!;
  assert(voltou.mensagens.length == 1);
  assert(voltou.mensagens.single.blocos.length == 2);
  assert(voltou.mensagens.single.temImagem);

  // Mensagem de texto simples não grava `blocos` no JSON (fica compacta).
  final simples = Conversa.nova(id: 's', agora: DateTime.utc(2026, 12, 24))
    ..adicionar(const MensagemConversa(autor: 'user', texto: 'oi'));
  final jsonSimples = simples.paraJson();
  final primeiramensagem =
      ((jsonSimples['mensagens'] as List).single as Map);
  assert(!primeiramensagem.containsKey('blocos'));
  final lidaSimples = Conversa.deJson(jsonDecode(jsonEncode(jsonSimples)))!;
  assert(lidaSimples.mensagens.single.blocos.single is BlocoTexto);

  // JSON antigo (só texto) continua entrando.
  final antiga = Conversa.deJson({
    'id': 'a',
    'criadaEm': '2026-11-14T10:00:00Z',
    'atualizadaEm': '2026-11-14T10:00:00Z',
    'titulo': 'oi',
    'mensagens': [
      {'autor': 'user', 'texto': 'oi'},
      {'autor': 'assistant', 'texto': 'olá'},
    ],
  })!;
  assert(antiga.mensagens.length == 2);
  assert(antiga.mensagens.first.blocos.single is BlocoTexto);

  // Mensagem sem texto e sem bloco válido é descartada.
  final vazia = Conversa.deJson({
    'id': 'v',
    'criadaEm': '2026-11-14T10:00:00Z',
    'mensagens': [
      {'autor': 'user', 'texto': '  '},
    ],
  })!;
  assert(vazia.mensagens.isEmpty);

  // Imagem gerada não é tratada como foto do aparelho.
  final gerada = _imagem(origem: 'gerada');
  assert(!gerada.doAparelho);
  final camera = _imagem(origem: 'camera');
  assert(camera.doAparelho);
  final palco = _imagem(origem: 'palco');
  assert(!palco.doAparelho);
}

void _textoDeBlocos() {
  final blocos = <BlocoConversa>[
    const BlocoTexto('Pergunta'),
    _imagem(legenda: 'Painel'),
    _cartao(),
  ];
  final texto = textoDeBlocos(blocos);
  assert(texto.contains('Pergunta'));
  assert(texto.contains('Painel'));
  assert(texto.contains('Motor trifásico'));
  final descricao = descricaoDaImagemParaModelo(_imagem(legenda: 'Placa'));
  assert(descricao.contains('Imagem anexada: painel'), descricao);
  assert(descricao.contains('Legenda: Placa'), descricao);
  assert(descricao.contains('Wikimedia Commons'), descricao);
  assert(resumoDoCartao(_cartao()).contains('Motor trifásico'));
  assert(resumoDoCartao(_cartao(tipo: TipoPalco.noticia)).startsWith('Notícia:'));
  final semLegenda = descricaoDaImagemParaModelo(_imagem());
  assert(!semLegenda.contains('Legenda:'), semLegenda);
}

void _conteudoParaProvedor() {
  final bytes = Uint8List.fromList([1, 2, 3, 4]);
  final turno = MensagemTipoParaProvedor(
    autor: 'user',
    blocos: <BlocoConversa>[const BlocoTexto('O que mostra?'), _imagem()],
  );
  // Sem permissão: só texto, imagem não é enviada.
  final semPermissao = conteudoParaProvedor(turno);
  assert(semPermissao['content'] is String);
  assert((semPermissao['content'] as String).contains('[Imagem]'));
  // Com permissão e bytes: partes com image_url em base64.
  final comPermissao = conteudoParaProvedor(
    turno,
    permitirImagem: true,
    bytesDoTurno: bytes,
  );
  final partes = comPermissao['content'] as List;
  assert(partes.length == 2, '$partes');
  final imagem = partes[1] as Map;
  assert(imagem['type'] == 'image_url');
  final url = (imagem['image_url'] as Map)['url'] as String;
  assert(url.startsWith('data:image/jpeg;base64,'), url);
  // Sem os bytes do turno, cai para texto (não inventa imagem).
  final semBytes = conteudoParaProvedor(turno, permitirImagem: true);
  assert(semBytes['content'] is String);

  final base = <Map<String, String>>[
    {'role': 'user', 'content': 'pergunta antiga'},
    {'role': 'assistant', 'content': 'resposta antiga'},
    {'role': 'user', 'content': 'e agora?'},
  ];
  final comImagem = mensagensParaProvedor(
    base,
    blocosDoTurno: turno.blocos,
    permitirImagem: true,
    bytesDoTurno: bytes,
  );
  assert(comImagem.length == 3);
  assert(comImagem[0]['content'] is String, 'imagem antiga não é reenviada');
  assert(comImagem[2]['content'] is List, 'só o último turno leva a imagem');
  final semImagem = mensagensParaProvedor(
    base,
    blocosDoTurno: [const BlocoTexto('só texto')],
    permitirImagem: true,
    bytesDoTurno: bytes,
  );
  assert(semImagem[2]['content'] is String);
  final desligada = mensagensParaProvedor(
    base,
    blocosDoTurno: turno.blocos,
    bytesDoTurno: bytes,
  );
  assert(desligada[2]['content'] is String);
}
