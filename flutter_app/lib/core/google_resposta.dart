/// Resposta estruturada das ferramentas Google (Fase 4).
///
/// Toda ponte (Gmail, Agenda, Tarefas) responde no mesmo formato:
/// `ok`, `dados`, `erro` e `codigo`. A tela e o roteador nunca precisam
/// adivinhar o resultado nem esconder a falha.
library;

/// Códigos de erro conhecidos.
class CodigoGoogle {
  const CodigoGoogle._();
  static const String ok = 'ok';
  static const String semConta = 'sem_conta';
  static const String semEscopo = 'sem_escopo';
  static const String precisaRenovar = 'precisa_renovar';
  static const String semPermissao = 'sem_permissao';
  static const String naoEncontrado = 'nao_encontrado';
  static const String limite = 'limite';
  static const String rede = 'rede';
  static const String invalido = 'invalido';
  static const String naoConfigurado = 'nao_configurado';
  static const String desconhecido = 'desconhecido';
}

/// Resposta estruturada padrão.
class RespostaGoogle {
  const RespostaGoogle({
    required this.ok,
    this.dados,
    this.erro = '',
    this.codigo = CodigoGoogle.ok,
  });

  const RespostaGoogle.ok(this.dados)
      : ok = true,
        erro = '',
        codigo = CodigoGoogle.ok;

  const RespostaGoogle.erro(this.codigo, this.erro)
      : ok = false,
        dados = null;

  final bool ok;
  final Object? dados;
  final String erro;
  final String codigo;

  Map<String, Object?> paraJson() => {
        'ok': ok,
        'dados': dados,
        'erro': erro,
        'codigo': codigo,
      };

  static RespostaGoogle deJson(Object? bruto) {
    if (bruto is! Map) {
      return const RespostaGoogle.erro(
          CodigoGoogle.invalido, 'Resposta da ponte veio vazia ou torta.');
    }
    final ok = bruto['ok'] == true;
    final codigo = (bruto['codigo'] ?? (ok ? CodigoGoogle.ok : CodigoGoogle.desconhecido))
        .toString();
    return RespostaGoogle(
      ok: ok,
      dados: bruto['dados'],
      erro: (bruto['erro'] ?? '').toString(),
      codigo: codigo,
    );
  }

  /// Traduz um status HTTP da API Google para código e frase honesta.
  static RespostaGoogle deHttp(int status, {String corpo = ''}) {
    final resumo = corpo.length > 180 ? '${corpo.substring(0, 180)}…' : corpo;
    if (status == 401) {
      return const RespostaGoogle.erro(CodigoGoogle.precisaRenovar,
          'A conta Google recusou o acesso (401). Vou renovar o token.');
    }
    if (status == 403) {
      return const RespostaGoogle.erro(CodigoGoogle.semPermissao,
          'A conta Google negou essa ação (403). Falta um escopo ou a conta não permite.');
    }
    if (status == 404) {
      return const RespostaGoogle.erro(CodigoGoogle.naoEncontrado,
          'O item não existe mais na conta Google (404).');
    }
    if (status == 429) {
      return const RespostaGoogle.erro(CodigoGoogle.limite,
          'O Google recusou por excesso de pedidos (429). Aguarde e tente de novo.');
    }
    if (status >= 500) {
      return RespostaGoogle.erro(CodigoGoogle.rede,
          'O Google está instável agora (HTTP $status). Tente mais tarde.');
    }
    if (status >= 200 && status < 300) {
      return const RespostaGoogle.ok(null);
    }
    return RespostaGoogle.erro(
        CodigoGoogle.desconhecido,
        'A conta Google respondeu HTTP $status${resumo.isEmpty ? '' : ': $resumo'}');
  }
}
