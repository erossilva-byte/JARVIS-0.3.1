/// Roteador único do JARVIS (bloco 7A da Fase 7).
///
/// Antes, cada família de pedido tinha o seu interpretador e a tela decidia a
/// ordem no meio de `_enviar`. Aqui existe uma decisão só: dado o texto, qual
/// ferramenta do registro responde — ou `null`, que manda o pedido para a
/// conversa/pergunta livre. O roteador não executa nada: devolve a rota, e quem
/// executa é `services/executor_ferramentas.dart`.
///
/// A ordem importa e é a mesma que a tela já usava:
/// palco → tela do JARVIS → apelido → ficha → app com ação → briefing (Fase 5)
/// → Google/e-mail/agenda (Fase 4) → busca web (7D) → comando Android →
/// mídia → plano Hermes.
library;

import 'aparelho.dart' show interpretarSpotify;
import 'comandos_android.dart';
import 'ferramentas.dart';
import 'ferramentas_fase4.dart';
import 'ferramentas_fase5.dart';
import 'hermes_plano.dart';
import 'midia_voz.dart';
import 'musica_do_aparelho.dart' show interpretarRetomada;
import 'palco.dart';
import 'sandbox_codigo.dart';
import 'web_busca.dart';
import 'pedido_abrir.dart';
import 'pedido_apelido.dart';
import 'pedido_app.dart';
import 'pedido_ficha.dart';

/// Família de origem da rota (quem reconheceu o pedido).
enum OrigemRota {
  palco('palco'),
  tela('tela'),
  apelido('apelido'),
  ficha('ficha'),
  appComAcao('app_acao'),
  fase5('fase5'),
  fase4('fase4'),
  android('android'),
  midia('midia'),
  hermes('hermes'),
  web('web'),
  codigo('codigo');

  const OrigemRota(this.chave);

  final String chave;
}

/// A rota decidida: ferramenta, comando interpretado e origem.
class RotaRoteador {
  const RotaRoteador({
    required this.origem,
    required this.ferramenta,
    required this.comando,
    this.parametros = const {},
    this.textoOriginal = '',
  });

  final OrigemRota origem;
  final FerramentaRegistro ferramenta;

  /// Comando já interpretado pela família de origem (tipo concreto).
  final Object? comando;
  final Map<String, Object?> parametros;
  final String textoOriginal;

  bool get exigeConfirmacao => ferramenta.exigeConfirmacao;

  /// Chamada pronta para validação e recibo.
  ChamadaFerramenta get chamada => ChamadaFerramenta(
        ferramenta: ferramenta.id,
        parametros: parametros,
        textoOriginal: textoOriginal,
      );

  /// Descrição curta para o histórico.
  String get descricao {
    final c = comando;
    if (c is ComandoFase5) return c.descricao;
    if (c is ComandoFase4) return c.descricao;
    return ferramenta.nome;
  }

  @override
  String toString() => 'RotaRoteador(${origem.name} → ${ferramenta.id})';
}

/// Nome do tipo da rota única; existe para o contrato e para quem lê a tela.
typedef RotaUnica = RotaRoteador;

RotaRoteador _rota(
  OrigemRota origem,
  String ferramentaId,
  Object? comando,
  Map<String, Object?> parametros,
  String texto,
) {
  final ferramenta = ferramentaPorId(ferramentaId);
  if (ferramenta == null) {
    throw StateError('Ferramenta da rota não está no registro: $ferramentaId');
  }
  return RotaRoteador(
    origem: origem,
    ferramenta: ferramenta,
    comando: comando,
    parametros: parametros,
    textoOriginal: texto,
  );
}

/// Rota de um comando da Fase 4 já interpretado.
RotaRoteador rotaDaFerramenta4(ComandoFase4 comando, {String textoOriginal = ''}) =>
    _rota(
      OrigemRota.fase4,
      comando.ferramenta.id,
      comando,
      comando.parametros,
      textoOriginal.isEmpty ? comando.textoOriginal : textoOriginal,
    );

/// Rota de um comando da Fase 5 já interpretado.
RotaRoteador rotaDaFerramenta5(ComandoFase5 comando, {String textoOriginal = ''}) =>
    _rota(
      OrigemRota.fase5,
      comando.ferramenta.id,
      comando,
      {'secao': comando.secao?.chave ?? ''},
      textoOriginal.isEmpty ? comando.textoOriginal : textoOriginal,
    );

Map<String, Object?> _parametrosAndroid(ComandoAndroid comando) {
  return switch (comando) {
    ComandoAlarme(:final hora, :final minuto) => {
        'resumo': comando.resumo,
        'hora': hora,
        'minuto': minuto,
      },
    ComandoVolume(:final percentual, :final delta, :final duracaoMinutos) => {
        'resumo': comando.resumo,
        if (percentual != null) 'percentual': percentual,
        if (delta != null) 'delta': delta,
        if (duracaoMinutos != null) 'duracaoMinutos': duracaoMinutos,
      },
    ComandoAbrirApp(:final nome) => {'resumo': comando.resumo, 'nome': nome},
    _ => {'resumo': comando.resumo},
  };
}

final _pedidoDePlano = RegExp(
    r'\b(planeja|planejar|planeje|planejamento|passo a passo)\b');
final _planoNoInicio = RegExp(r'^(?:faz|faca|monta|monte|cria|crie|quero|preciso|'
    r'me da|me de)\s+(?:um\s+)?plano\b');

/// Decide a rota única do texto. Devolve `null` quando nenhuma família
/// reconhece o pedido — nesse caso a conversa/pergunta livre responde.
///
/// Determinístico: o mesmo texto cai sempre na mesma ferramenta. Pedido que
/// não é ação (pergunta, conversa) não vira rota.
RotaRoteador? decidirRota(String texto) {
  final limpo = texto.trim();
  if (limpo.length < 2) return null;

  // Palco primeiro: “mostra fotos de…” e “traz as últimas notícias de…”.
  final palco = pedidoPalco(limpo);
  if (palco != null) {
    return _rota(
      OrigemRota.palco,
      'palco.buscar',
      palco,
      {'tipo': palco.tipo.name, 'consulta': palco.consulta},
      limpo,
    );
  }

  // Tela do próprio JARVIS antes de abrir app.
  final abrir = pedidoAbrir(limpo);
  if (abrir != null) {
    return _rota(
      OrigemRota.tela,
      'tela.abrir',
      abrir,
      {'tela': abrir.tela.chave, 'assunto': abrir.assunto},
      limpo,
    );
  }

  // Apelido e ficha têm marcador explícito; vêm antes do comando de app.
  final apelido = pedidoApelido(limpo);
  if (apelido != null) {
    return _rota(
      OrigemRota.apelido,
      'contato.apelido',
      apelido,
      {
        'nome': apelido.nome,
        'apelido': apelido.apelido,
        'esquecer': apelido.esquecer,
      },
      limpo,
    );
  }
  final ficha = pedidoDeFicha(limpo);
  if (ficha != null) {
    return _rota(
      OrigemRota.ficha,
      'pessoa.ficha',
      ficha,
      {'nome': ficha.nome},
      limpo,
    );
  }

  // App de terceiro já na ação, antes do abrir app pela lista.
  final app = pedidoAppComAcao(limpo);
  if (app != null) {
    return _rota(
      OrigemRota.appComAcao,
      'app.acao',
      app,
      {
        'app': app.app.chave,
        'acao': app.acao.chave,
        'alvo': app.alvo,
      },
      limpo,
    );
  }

  // Briefing (Fase 5) antes do abrir app: “desligar aviso de e-mail” não é app.
  final briefing = interpretarComandoFase5(limpo);
  if (briefing != null) return rotaDaFerramenta5(briefing, textoOriginal: limpo);

  // E-mail, agenda, tarefas e manchetes (Fase 4).
  final google = interpretarComandoFase4(limpo);
  if (google != null) return rotaDaFerramenta4(google, textoOriginal: limpo);

  // Busca web com citação (7D). Fica depois das famílias locais para não
  // roubar “pesquisa do IBGE” de outra rota quando houver uma mais específica.
  final consultaWeb = consultaDeBuscaWeb(limpo);
  if (consultaWeb != null) {
    return _rota(
      OrigemRota.web,
      'web.buscar',
      consultaWeb,
      {'consulta': consultaWeb},
      limpo,
    );
  }

  // Sandbox de código delegado ao PC pareado (7E). Só quando o pedido traz o
  // código depois de “sandbox:” — conversa sobre sandbox não vira rota.
  final pedidoSandbox = pedidoDeSandboxNoTexto(limpo);
  if (pedidoSandbox != null) {
    return _rota(
      OrigemRota.codigo,
      'codigo.executar',
      pedidoSandbox,
      {
        'linguagem': pedidoSandbox.linguagem.id,
        'codigo': pedidoSandbox.codigo,
      },
      limpo,
    );
  }

  // Comandos Android de baixo risco.
  final android = InterpretadorComandos.interpretar(limpo);
  if (android != null) {
    final nome = switch (android) {
      ComandoLanterna() => 'lanterna',
      ComandoVolume() => 'volume',
      ComandoAbrirApp() => 'abrir_app',
      ComandoAlarme() => 'alarme',
      ComandoLocalizacao() => 'localizacao',
    };
    return _rota(
      OrigemRota.android,
      'android.$nome',
      android,
      _parametrosAndroid(android),
      limpo,
    );
  }

  // Música do aparelho: tocar, pausar, faixa, playlist, retomar.
  final midia = interpretarMidia(limpo) ??
      interpretarSpotify(limpo) ??
      interpretarRetomada(limpo);
  if (midia != null) {
    return _rota(
      OrigemRota.midia,
      'midia.controlar',
      midia,
      {'resumo': 'controlar a música'},
      limpo,
    );
  }

  // Plano do Hermes só quando o pedido é explicitamente planejar.
  final simples = _semAcento(limpo);
  if (_pedidoDePlano.hasMatch(simples) || _planoNoInicio.hasMatch(simples)) {
    return _rota(
      OrigemRota.hermes,
      'hermes.plano',
      planejarPedido(limpo),
      {'pedido': limpo},
      limpo,
    );
  }

  return null;
}

const _de = 'áàâãäéèêëíìîïóòôõöúùûüç';
const _para = 'aaaaaeeeeiiiiooooouuuuc';

String _semAcento(String texto) {
  final saida = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final c = String.fromCharCode(rune);
    final i = _de.indexOf(c);
    saida.write(i < 0 ? c : _para[i]);
  }
  return saida.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}
