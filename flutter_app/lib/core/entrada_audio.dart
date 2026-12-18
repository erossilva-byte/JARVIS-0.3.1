/// Roteador de entrada de áudio — Fase 7 do roteiro.
///
/// O roteiro pede o `AudioInputRouter` do ULTRON: escolher de onde o assistente
/// ouve — microfone do aparelho, fone com fio ou Bluetooth. O JARVIS usava
/// sempre o microfone padrão do sistema, mesmo com fone conectado.
///
/// As regras ficam aqui, em Dart puro:
///
/// - **automático** — quando há fone ou Bluetooth, prefere o acessório; senão,
///   o microfone do aparelho (com o aparelho sempre disponível como último
///   recurso);
/// - **escolha explícita** — vale só se a entrada existir agora; desconectou,
///   volta ao automático, em vez de ficar surdo;
/// - **leitura honesta** — a lista vem do Android; nada é inventado e um tipo
///   repetido aparece uma vez só.
///
/// Este arquivo não abre microfone: ele decide qual pedir.
library;

/// De onde o assistente ouve.
enum EntradaDeAudio {
  aparelho,
  fone,
  bluetooth,
}

/// Uma entrada que o Android informou.
class EntradaDisponivel {
  const EntradaDisponivel({required this.tipo, required this.nome});

  final EntradaDeAudio tipo;

  /// Nome dado pelo Android (“Microfone do aparelho”, “Fone com fio”…).
  final String nome;

  /// Lê `{tipo, nome}`; tipo desconhecido devolve `null`.
  static EntradaDisponivel? deMapa(Object? dados) {
    if (dados is! Map) return null;
    final tipo = RoteadorDeEntrada.porNome('${dados['tipo'] ?? ''}');
    if (tipo == null) return null;
    final nome = dados['nome'];
    return EntradaDisponivel(
      tipo: tipo,
      nome: nome is String && nome.trim().isNotEmpty
          ? nome.trim()
          : RoteadorDeEntrada.rotulo(tipo),
    );
  }
}

class RoteadorDeEntrada {
  const RoteadorDeEntrada._();

  /// Valor guardado quando a escolha é “automático”.
  static const String automatico = 'auto';

  /// Quando não há escolha explícita: acessório antes do aparelho.
  ///
  /// Bluetooth vem primeiro porque é o caso comum de quem usa fone sem fio; o
  /// fone com fio, depois; o aparelho é o último recurso e nunca falta.
  static const List<EntradaDeAudio> ordemAutomatica = [
    EntradaDeAudio.bluetooth,
    EntradaDeAudio.fone,
    EntradaDeAudio.aparelho,
  ];

  /// Nome interno, o mesmo que o Android grava nas preferências.
  static String nome(EntradaDeAudio entrada) => entrada.name;

  /// Rótulo para a tela.
  static String rotulo(EntradaDeAudio entrada) => switch (entrada) {
        EntradaDeAudio.aparelho => 'Microfone do aparelho',
        EntradaDeAudio.fone => 'Fone com fio',
        EntradaDeAudio.bluetooth => 'Bluetooth',
      };

  /// Converte o nome gravado; `null` quando não é uma entrada conhecida.
  static EntradaDeAudio? porNome(String valor) {
    final limpo = valor.trim().toLowerCase();
    for (final entrada in EntradaDeAudio.values) {
      if (entrada.name == limpo) return entrada;
    }
    return null;
  }

  /// A escolha é automática?
  static bool ehAutomatica(String preferida) =>
      preferida.trim().isEmpty || preferida.trim().toLowerCase() == automatico;

  /// Lê a lista do Android, sem repetir tipo e sem aceitar lixo.
  static List<EntradaDisponivel> lerDispositivos(Object? bruto) {
    if (bruto is! List) return const [];
    final vistos = <EntradaDeAudio>{};
    final saida = <EntradaDisponivel>[];
    for (final entrada in bruto) {
      final item = EntradaDisponivel.deMapa(entrada);
      if (item == null || !vistos.add(item.tipo)) continue;
      saida.add(item);
    }
    return saida;
  }

  /// A entrada que vale agora.
  ///
  /// A escolha explícita só vale se o aparelho ainda tem aquela entrada; sem
  /// ela, o automático decide. Sem nenhuma entrada na lista, devolve `null` —
  /// o chamador diz que não há como ouvir, em vez de fingir um microfone.
  static EntradaDeAudio? resolver({
    required String preferida,
    required List<EntradaDisponivel> disponiveis,
  }) {
    if (disponiveis.isEmpty) return null;
    final tipos = {for (final item in disponiveis) item.tipo};
    if (!ehAutomatica(preferida)) {
      final escolhida = porNome(preferida);
      if (escolhida != null && tipos.contains(escolhida)) return escolhida;
    }
    for (final entrada in ordemAutomatica) {
      if (tipos.contains(entrada)) return entrada;
    }
    return disponiveis.first.tipo;
  }

  /// A escolha explícita ainda existe no aparelho?
  static bool escolhaDisponivel({
    required String preferida,
    required List<EntradaDisponivel> disponiveis,
  }) {
    if (ehAutomatica(preferida)) return true;
    final escolhida = porNome(preferida);
    if (escolhida == null) return false;
    return disponiveis.any((item) => item.tipo == escolhida);
  }

  /// Resumo de uma linha: “ouvindo pelo Bluetooth · 2 entrada(s) · automático”.
  static String resumo({
    required String preferida,
    required List<EntradaDisponivel> disponiveis,
  }) {
    final emUso = resolver(preferida: preferida, disponiveis: disponiveis);
    if (emUso == null) {
      return 'Nenhuma entrada de áudio informada pelo aparelho.';
    }
    final modo = ehAutomatica(preferida)
        ? 'automático'
        : (escolhaDisponivel(preferida: preferida, disponiveis: disponiveis)
            ? 'escolhido'
            : 'escolha indisponível, usando o automático');
    return 'ouvindo pelo ${rotulo(emUso).toLowerCase()} · '
        '${disponiveis.length} entrada(s) · $modo';
  }

  /// O que a tela oferece: automático e cada entrada presente, na ordem fixa.
  static List<EntradaDeAudio> opcoes(List<EntradaDisponivel> disponiveis) {
    final tipos = {for (final item in disponiveis) item.tipo};
    return [
      for (final entrada in EntradaDeAudio.values)
        if (tipos.contains(entrada)) entrada,
    ];
  }
}
