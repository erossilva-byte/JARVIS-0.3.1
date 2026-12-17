/// Modos táticos com ferramentas filtradas — Fase 7 do roteiro.
///
/// A tabela da fase pede “modo engenharia” diferente de “modo estudos”. Este
/// arquivo define os modos e a política de quais ferramentas cada um libera.
///
/// O filtro vale para **telas e caminhos de voz**: o mapa da voz mostra só o
/// que o modo libera, e `AbrirTela` recusa a tela bloqueada em vez de abrir.
/// As intenções do aparelho (ligar, mensagem, música) continuam valendo por
/// enquanto — está dito no cartão e no relatório, sem fingir bloqueio total.
///
/// O grupo **sistema** (ajustes, segurança, mapa da voz… ) fica liberado em
/// todos os modos: sem isso a pessoa não conseguiria trocar de modo de novo.
///
/// Dart puro, testável sem emulador.
library;

import 'lexico.dart';
import 'pedido_abrir.dart';

/// Grupos de ferramentas que um modo pode liberar ou bloquear.
enum GrupoDeFerramentas {
  conversa('conversa'),
  comunicacao('ligações e mensagens'),
  aparelho('aparelho e tela'),
  pessoas('fichas de pessoas'),
  arquivos('arquivos'),
  engenharia('engenharia e circuitos'),
  programacao('programação'),
  memoria('memória'),
  midia('música e áudio'),
  tarefas('tarefas e rotinas'),
  palco('palco e pesquisa'),
  sistema('sistema e ajustes');

  const GrupoDeFerramentas(this.nome);

  final String nome;
}

/// Os modos disponíveis.
enum ModoTatico {
  livre(
    'Livre',
    'Tudo liberado, como o app sempre foi.',
    {
      GrupoDeFerramentas.conversa,
      GrupoDeFerramentas.comunicacao,
      GrupoDeFerramentas.aparelho,
      GrupoDeFerramentas.pessoas,
      GrupoDeFerramentas.arquivos,
      GrupoDeFerramentas.engenharia,
      GrupoDeFerramentas.programacao,
      GrupoDeFerramentas.memoria,
      GrupoDeFerramentas.midia,
      GrupoDeFerramentas.tarefas,
      GrupoDeFerramentas.palco,
      GrupoDeFerramentas.sistema,
    },
  ),
  engenharia(
    'Engenharia',
    'Circuitos, CADeSIMU, cálculo e programação. Sem música, fichas ou palco.',
    {
      GrupoDeFerramentas.conversa,
      GrupoDeFerramentas.aparelho,
      GrupoDeFerramentas.arquivos,
      GrupoDeFerramentas.engenharia,
      GrupoDeFerramentas.programacao,
      GrupoDeFerramentas.memoria,
      GrupoDeFerramentas.sistema,
    },
  ),
  estudos(
    'Estudos',
    'Memória, arquivos, palco e leitura. Sem aparelho, engenharia ou música.',
    {
      GrupoDeFerramentas.conversa,
      GrupoDeFerramentas.arquivos,
      GrupoDeFerramentas.programacao,
      GrupoDeFerramentas.memoria,
      GrupoDeFerramentas.palco,
      GrupoDeFerramentas.sistema,
    },
  ),
  casa(
    'Casa',
    'Ligações, mensagens, música, tarefas e aparelho. Sem engenharia ou arquivos.',
    {
      GrupoDeFerramentas.conversa,
      GrupoDeFerramentas.comunicacao,
      GrupoDeFerramentas.aparelho,
      GrupoDeFerramentas.pessoas,
      GrupoDeFerramentas.memoria,
      GrupoDeFerramentas.midia,
      GrupoDeFerramentas.tarefas,
      GrupoDeFerramentas.sistema,
    },
  );

  const ModoTatico(this.nome, this.resumo, this.grupos);

  final String nome;
  final String resumo;
  final Set<GrupoDeFerramentas> grupos;

  /// O grupo está liberado neste modo?
  bool permite(GrupoDeFerramentas grupo) => grupos.contains(grupo);

  /// Grupos que este modo bloqueia, na ordem fixa do enum.
  List<GrupoDeFerramentas> get bloqueados => [
        for (final grupo in GrupoDeFerramentas.values)
          if (!grupos.contains(grupo)) grupo,
      ];

  /// Nome pelo registro gravado; desconhecido devolve o modo livre.
  static ModoTatico porNome(String? valor) {
    final alvo = (valor ?? '').trim().toLowerCase();
    for (final modo in values) {
      if (modo.name == alvo) return modo;
    }
    return ModoTatico.livre;
  }
}

/// A qual grupo cada tela pertence.
///
/// Tela sem grupo próprio (segurança, ajustes, atualizações…) cai em
/// [GrupoDeFerramentas.sistema] e fica liberada em todos os modos.
GrupoDeFerramentas grupoDaTela(TelaJarvis tela) => switch (tela) {
      TelaJarvis.visao => GrupoDeFerramentas.aparelho,
      TelaJarvis.palco => GrupoDeFerramentas.palco,
      TelaJarvis.memoria => GrupoDeFerramentas.memoria,
      TelaJarvis.pessoas => GrupoDeFerramentas.pessoas,
      TelaJarvis.tarefas => GrupoDeFerramentas.tarefas,
      TelaJarvis.programacao => GrupoDeFerramentas.programacao,
      TelaJarvis.arquivos => GrupoDeFerramentas.arquivos,
      TelaJarvis.cadesimu ||
      TelaJarvis.circuito ||
      TelaJarvis.projetista =>
        GrupoDeFerramentas.engenharia,
      _ => GrupoDeFerramentas.sistema,
    };

/// A qual grupo cada intenção de voz pertence.
GrupoDeFerramentas grupoDaIntencao(Intencao intencao) => switch (intencao) {
      Intencao.ligar ||
      Intencao.encerrarLigacao ||
      Intencao.mensagem ||
      Intencao.responderNotificacao =>
        GrupoDeFerramentas.comunicacao,
      Intencao.musicaTocar ||
      Intencao.musicaPausar ||
      Intencao.musicaContinuar ||
      Intencao.musicaProxima ||
      Intencao.musicaAnterior =>
        GrupoDeFerramentas.midia,
      Intencao.lanterna ||
      Intencao.volume ||
      Intencao.rota ||
      Intencao.alarme ||
      Intencao.abrirApp ||
      Intencao.tocarElemento ||
      Intencao.digitar ||
      Intencao.rolarTela ||
      Intencao.lerTela =>
        GrupoDeFerramentas.aparelho,
      Intencao.parar => GrupoDeFerramentas.sistema,
    };

/// O modo em vigor. Estático, como `PersonaAtiva` e `Discreicao`: quem abre a
/// tela precisa da resposta na hora.
class ModoTaticoAtivo {
  ModoTaticoAtivo._();

  static ModoTatico _modo = ModoTatico.livre;

  static ModoTatico get modo => _modo;

  static void definir(ModoTatico modo) => _modo = modo;

  /// Só para teste: volta ao modo livre.
  static void reiniciarParaTeste() => _modo = ModoTatico.livre;

  static bool permiteTela(TelaJarvis tela) => modo.permite(grupoDaTela(tela));

  static bool permiteIntencao(Intencao intencao) =>
      modo.permite(grupoDaIntencao(intencao));

  /// Frase de recusa quando a tela está fora do modo; `null` quando pode abrir.
  static String? bloqueioDaTela(TelaJarvis tela) {
    if (permiteTela(tela)) return null;
    return 'O modo ${modo.nome} não abre ${tela.rotulo}: o grupo '
        '“${grupoDaTela(tela).nome}” está fora deste modo. Para liberar, '
        'troque para o modo Livre no mapa da voz.';
  }

  /// Frase de recusa quando a intenção está fora do modo; `null` quando pode.
  static String? bloqueioDaIntencao(Intencao intencao) {
    if (permiteIntencao(intencao)) return null;
    return 'O modo ${modo.nome} não faz ${rotuloDaIntencao(intencao)}: o grupo '
        '“${grupoDaIntencao(intencao).nome}” está fora deste modo. Troque para '
        'o modo Livre no mapa da voz.';
  }
}
