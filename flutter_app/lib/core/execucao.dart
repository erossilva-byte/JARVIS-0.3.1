/// Máquina de estados da execução no aparelho (Fase 1 do roteiro).
///
/// Até aqui cada ação tinha o seu próprio caminho: a ligação pedia ao Android e
/// repetia a resposta, a mensagem escolhia entre notificação e acessibilidade e
/// juntava o texto no fim. Nenhuma das duas dizia em que etapa parou quando dava
/// errado, e nenhuma tinha uma regra única de "só posso dizer que deu certo
/// depois de ver o efeito".
///
/// Este arquivo guarda essa regra. Dart puro: sem Flutter, sem Android e sem
/// rede, para poder ser testado sem emulador. Quem executa é o serviço
/// (`services/tarefas_da_voz.dart`) e o Kotlin; aqui só se registra o caminho.
///
/// As sete etapas, na ordem:
/// `preparar → acharAlvo → abrir → conferir → tocar → verificarEfeito → relatar`
/// (a ordem vem do plano, porque nem toda ação tem toque: a ligação é discada
/// pelo Android e não tem botão para apertar).
///
/// Regra que vale para toda ação nova:
/// 1. o plano diz quais etapas existem, sem inventar etapa que não aconteceu;
/// 2. [Execucao.concluir] só aceita a próxima etapa — pular é erro de código;
/// 3. [Execucao.podeRelatarSucesso] só é verdadeiro com `verificarEfeito` e
///    `relatar` cumpridos, e nenhuma falha registrada.
library;

/// As sete etapas de uma execução.
enum Etapa {
  /// O pedido foi entendido e o argumento (destino, texto, faixa) é exato.
  preparar,

  /// O alvo foi localizado: contato, número, notificação, botão.
  acharAlvo,

  /// O app ou a conversa foi aberto, ou a ligação foi pedida ao Android.
  abrir,

  /// O que está na tela é o que foi pedido (texto, destinatário, alvo).
  conferir,

  /// O toque saiu — ou a ação equivalente, no caso de quem não tem botão.
  tocar,

  /// O efeito foi observado: o Android confirmou a chamada, o envio saiu.
  verificarEfeito,

  /// A verdade foi dita ao usuário, com o que faltou quando faltou.
  relatar,
}

/// Nome da etapa para histórico e para a tela; nunca é frase de fala.
String rotuloDaEtapa(Etapa etapa) => switch (etapa) {
      Etapa.preparar => 'preparar',
      Etapa.acharAlvo => 'achar o alvo',
      Etapa.abrir => 'abrir',
      Etapa.conferir => 'conferir',
      Etapa.tocar => 'tocar',
      Etapa.verificarEfeito => 'verificar o efeito',
      Etapa.relatar => 'relatar',
    };

/// Um passo do plano, com a descrição do que ele significa naquela ação.
class PassoDaExecucao {
  const PassoDaExecucao(this.etapa, this.descricao);

  final Etapa etapa;

  /// Frase curta do que este passo faz nesta ação ("abrir a conversa da Ana").
  final String descricao;

  @override
  String toString() => '${rotuloDaEtapa(etapa)}: $descricao';
}

/// A ordem em que uma ação acontece, decidida antes de executar.
class PlanoDeExecucao {
  const PlanoDeExecucao(this.passos);

  final List<PassoDaExecucao> passos;

  List<Etapa> get ordem => [for (final passo in passos) passo.etapa];

  bool get temToque => ordem.contains(Etapa.tocar);

  bool get temConferencia => ordem.contains(Etapa.conferir);

  /// Ligação: o Android disca e completa; não há botão para o app apertar.
  ///
  /// [procurarContato] fica falso quando o destino já é um número: não existe
  /// alvo para procurar, e inventar essa etapa faria o caminho mentir.
  static PlanoDeExecucao ligacao({
    required String destino,
    bool procurarContato = true,
  }) {
    final alvo = destino.trim().isEmpty ? 'o destino' : destino.trim();
    return PlanoDeExecucao([
      PassoDaExecucao(Etapa.preparar, 'entendi ligar para $alvo'),
      if (procurarContato)
        PassoDaExecucao(Etapa.acharAlvo, 'procurar $alvo nos contatos'),
      PassoDaExecucao(Etapa.abrir, 'pedir a ligação ao Android'),
      PassoDaExecucao(Etapa.verificarEfeito, 'confirmar que a chamada começou'),
      const PassoDaExecucao(Etapa.relatar, 'dizer para quem está ligando'),
    ]);
  }

  /// Mensagem: por notificação (RemoteInput) ou pela conversa do app.
  ///
  /// Na notificação não há app para abrir nem botão na tela do JARVIS: o toque
  /// é o próprio responder da notificação. Pela conversa, o app abre, o texto é
  /// conferido na tela e o toque é no botão Enviar.
  static PlanoDeExecucao mensagem({
    required String destino,
    required String app,
    required bool porNotificacao,
  }) {
    final alvo = destino.trim().isEmpty ? 'o destinatário' : destino.trim();
    if (porNotificacao) {
      return PlanoDeExecucao([
        PassoDaExecucao(Etapa.preparar, 'entendi a mensagem para $alvo'),
        PassoDaExecucao(Etapa.acharAlvo, 'achar a notificação de $alvo no $app'),
        const PassoDaExecucao(
            Etapa.conferir, 'conferir que a notificação é da pessoa certa'),
        const PassoDaExecucao(Etapa.tocar, 'responder pela notificação'),
        const PassoDaExecucao(
            Etapa.verificarEfeito, 'confirmar que o Android aceitou a resposta'),
        PassoDaExecucao(Etapa.relatar, 'dizer que a mensagem saiu sem abrir o app'),
      ]);
    }
    return PlanoDeExecucao([
      PassoDaExecucao(Etapa.preparar, 'entendi a mensagem para $alvo'),
      PassoDaExecucao(Etapa.abrir, 'abrir a conversa com $alvo no $app'),
      const PassoDaExecucao(Etapa.acharAlvo, 'achar o botão Enviar do app certo'),
      const PassoDaExecucao(
          Etapa.conferir, 'conferir o texto exato na tela antes de tocar'),
      const PassoDaExecucao(Etapa.tocar, 'tocar em Enviar'),
      const PassoDaExecucao(
          Etapa.verificarEfeito, 'confirmar que o texto saiu da tela'),
      PassoDaExecucao(Etapa.relatar, 'dizer o que aconteceu em $app'),
    ]);
  }

  /// Música: tocar, pausar, continuar, avançar, voltar, reiniciar, playlist.
  ///
  /// Quem muda o player é o Android (tecla de mídia ou intent do app); não há
  /// botão do JARVIS para apertar, então o plano não tem etapa de toque. O
  /// efeito que se pode confirmar é o player **aceitar** a ação — dizer que a
  /// música parou seria afirmar mais do que se viu.
  ///
  /// [soLeitura] é o pedido "o que está tocando": nada é mandado ao player,
  /// só se lê a sessão de mídia, então não existe etapa de abrir.
  static PlanoDeExecucao musica({
    required String acao,
    String alvo = '',
    bool soLeitura = false,
    bool tocar = false,
  }) {
    final pedido = acao.trim().isEmpty ? 'mexer na música' : acao.trim();
    if (soLeitura) {
      return PlanoDeExecucao([
        PassoDaExecucao(Etapa.preparar, 'entendi: $pedido'),
        const PassoDaExecucao(
            Etapa.conferir, 'ler a sessão de mídia do Android'),
        const PassoDaExecucao(
            Etapa.verificarEfeito, 'conferir que vieram título e artista'),
        const PassoDaExecucao(Etapa.relatar, 'dizer o que está tocando'),
      ]);
    }
    final faixa = alvo.trim();
    return PlanoDeExecucao([
      PassoDaExecucao(Etapa.preparar, 'entendi: $pedido'),
      PassoDaExecucao(
          Etapa.acharAlvo,
          faixa.isEmpty
              ? 'achar o player que está tocando'
              : 'achar $faixa no player'),
      const PassoDaExecucao(Etapa.abrir, 'mandar a ação para o player'),
      if (tocar)
        const PassoDaExecucao(Etapa.tocar,
            'tocar no primeiro resultado da busca se o app não confirmar'),
      PassoDaExecucao(Etapa.verificarEfeito,
          tocar
              ? 'confirmar que a sessão de mídia ficou tocando a faixa'
              : 'confirmar que o player aceitou a ação'),
      const PassoDaExecucao(
          Etapa.relatar, 'dizer o que aconteceu com a música'),
    ]);
  }

  /// Encerrar a ligação: o Android derruba a chamada, não há botão do Jarvis.
  ///
  /// O efeito confirmável é `TelecomManager.isInCall` virar falso; sem isso a
  /// resposta diz que a chamada continua.
  static PlanoDeExecucao encerrarLigacao() {
    return PlanoDeExecucao([
      const PassoDaExecucao(Etapa.preparar, 'entendi encerrar a ligação'),
      const PassoDaExecucao(Etapa.conferir, 'conferir se há chamada ativa'),
      const PassoDaExecucao(Etapa.abrir, 'pedir ao Android para encerrar'),
      const PassoDaExecucao(
          Etapa.verificarEfeito, 'conferir que a chamada terminou'),
      const PassoDaExecucao(
          Etapa.relatar, 'dizer o que aconteceu com a chamada'),
    ]);
  }

  /// Rota: o app de navegação abre, e o JARVIS toca em «Iniciar» se o app pedir.
  ///
  /// O efeito confirmável é a navegação começar (o botão «Iniciar» sumir ou
  /// aparecer a marca de rota em andamento), não só o app aceitar o link.
  static PlanoDeExecucao rota({
    required String destino,
    required String app,
  }) {
    final alvo = destino.trim().isEmpty ? 'o destino' : destino.trim();
    final nome = app.trim().isEmpty ? 'app de rota' : app.trim();
    return PlanoDeExecucao([
      PassoDaExecucao(Etapa.preparar, 'entendi ir até $alvo'),
      PassoDaExecucao(Etapa.acharAlvo, 'resolver $alvo para o $nome'),
      PassoDaExecucao(Etapa.abrir, 'abrir o $nome na navegação'),
      const PassoDaExecucao(Etapa.tocar, 'tocar em «Iniciar» se o app pedir'),
      PassoDaExecucao(Etapa.verificarEfeito, 'confirmar que a navegação começou'),
      PassoDaExecucao(Etapa.relatar, 'dizer o que aconteceu com a rota'),
    ]);
  }

  /// Abrir app: no máximo já numa tela (conversa, rascunho, busca).
  static PlanoDeExecucao abrirApp({
    required String nome,
    String alvo = '',
  }) {
    final app = nome.trim().isEmpty ? 'o app' : nome.trim();
    final onde = alvo.trim();
    return PlanoDeExecucao([
      PassoDaExecucao(Etapa.preparar,
          onde.isEmpty ? 'entendi abrir $app' : 'entendi abrir $app $onde'),
      PassoDaExecucao(Etapa.acharAlvo, 'achar $app entre os apps instalados'),
      PassoDaExecucao(Etapa.abrir,
          onde.isEmpty
              ? 'pedir a abertura ao Android'
              : 'pedir ao Android para abrir $app $onde'),
      PassoDaExecucao(Etapa.verificarEfeito,
          'confirmar que o Android aceitou abrir $app'),
      PassoDaExecucao(Etapa.relatar, 'dizer o que o Android respondeu'),
    ]);
  }
}

class Execucao {
  Execucao(this.plano, {this.pedido = ''});

  final PlanoDeExecucao plano;

  /// O que o usuário pediu, para o histórico não perder o contexto.
  final String pedido;

  final List<Etapa> _cumpridas = <Etapa>[];
  String? _falha;
  Etapa? _falhouEm;

  /// Etapas cumpridas, na ordem.
  List<Etapa> get cumpridas => List.unmodifiable(_cumpridas);

  /// Motivo da falha; nulo enquanto nada falhou.
  String? get falha => _falha;

  /// Em que etapa parou quando falhou.
  Etapa? get falhouEm => _falhouEm;

  bool get falhou => _falha != null;

  /// Próxima etapa esperada; nulo quando terminou ou falhou.
  Etapa? get atual {
    if (falhou) return null;
    final ordem = plano.ordem;
    if (_cumpridas.length >= ordem.length) return null;
    return ordem[_cumpridas.length];
  }

  bool get terminou => !falhou && _cumpridas.length == plano.ordem.length;

  /// Cumpre a próxima etapa. Pular etapa devolve `false` e não muda nada.
  bool concluir([Etapa? etapa]) {
    if (falhou) return false;
    final esperada = atual;
    if (esperada == null) return false;
    if (etapa != null && etapa != esperada) return false;
    _cumpridas.add(esperada);
    return true;
  }

  /// Registra a falha na etapa atual (ou na indicada) e para a execução.
  bool falharEm(String motivo, {Etapa? etapa}) {
    if (falhou) return false;
    final onde = etapa ?? atual;
    if (onde == null) return false;
    _falha = motivo.trim().isEmpty ? 'a ação não foi concluída' : motivo.trim();
    _falhouEm = onde;
    return true;
  }

  /// Cumpre o resto do caminho de uma vez, quando o Android já confirmou tudo.
  /// Devolve `true` quando pelo menos uma etapa foi cumprida.
  bool concluirTudo() {
    var andou = false;
    while (concluir()) {
      andou = true;
    }
    return andou;
  }

  /// O efeito foi observado: é a única base para dizer que deu certo.
  bool get efeitoVerificado =>
      !falhou && _cumpridas.contains(Etapa.verificarEfeito);

  /// Só é verdadeiro depois de verificar o efeito **e** relatar.
  bool get podeRelatarSucesso => efeitoVerificado && _cumpridas.contains(Etapa.relatar);

  /// Caminho legível para o histórico, com o ponto de parada quando falhou.
  String get caminho {
    final partes = [for (final etapa in _cumpridas) rotuloDaEtapa(etapa)];
    if (falhou) {
      partes.add('${rotuloDaEtapa(_falhouEm ?? Etapa.relatar)} (parou)');
    }
    return partes.join(' → ');
  }

  /// Resumo para a tela: o caminho e, quando houver, o motivo.
  String get resumo {
    final base = caminho.isEmpty ? 'nada executado' : caminho;
    return falha == null ? base : '$base — $falha';
  }
}
