/// Modelo de palavra de ativação (KWS) — Fase 3 do roteiro.
///
/// Até a Fase 2 o detector usava só o GigaSpeech 3.3M (inglês, 500 tokens
/// BPE). A Fase 3 adiciona um modelo treinado/ajustado para pt-BR, com
/// fallback explícito para o GigaSpeech quando o pt-BR não carregar ou não
/// estiver disponível. Nunca fica surdo: se nenhum modelo carregar, o serviço
/// avisa na notificação e desliga a ativação em vez de usar conjunto padrão.
///
/// Dart puro: o Android lê a mesma chave de preferência.
library;

/// Modelos de KWS conhecidos pelo app.
enum ModeloKws {
  /// sherpa-onnx-kws-zipformer-gigaspeech-3.3M (inglês). Padrão até a Fase 2.
  gigaSpeech,

  /// Modelo pt-BR (a obter/treinar). Fase 3.
  ptBr,
}

/// Metadados e regras de seleção do modelo de KWS.
class ModeloKwsInfo {
  const ModeloKwsInfo({
    required this.modelo,
    required this.nomeArquivo,
    required this.sha256Esperado,
    required this.tamanhoEsperado,
    required this.idioma,
  });

  final ModeloKws modelo;
  final String nomeArquivo;
  final String sha256Esperado;
  final int tamanhoEsperado;
  final String idioma;

  bool get temSha256 => sha256Esperado.length == 64;
  bool get temTamanho => tamanhoEsperado > 0;
}

/// Catálogo dos modelos de KWS conhecidos.
class CatalogoModeloKws {
  const CatalogoModeloKws._();

  /// GigaSpeech (inglês) — sempre disponível, embutido no APK.
  static const ModeloKwsInfo gigaSpeech = ModeloKwsInfo(
    modelo: ModeloKws.gigaSpeech,
    nomeArquivo: 'sherpa-onnx-kws-zipformer-gigaspeech-3.3M-2024-01-01',
    sha256Esperado: '',
    tamanhoEsperado: 0,
    idioma: 'en',
  );

  /// pt-BR — obtido por download (pendente de URL e SHA-256 reais).
  ///
  /// Para preencher quando um modelo pt-BR for publicado:
  ///   1. Fine-tune do Zipformer GigaSpeech/WenetSpeech em dados pt-BR
  ///      (icefall) e exporte para ONNX (ver tools/baixar_modelo_kws_ptbr.py).
  ///   2. Rode tools/calcular_sha256_modelo.py sobre o arquivo e cole
  ///      sha256Esperado e tamanhoEsperado abaixo.
  ///   3. Defina nomeArquivo = nome do arquivo publicado (ex.: 'kws-ptbr-v1').
  /// Enquanto pendente, ptBrDisponivel = false e o detector usa GigaSpeech.
  static const ModeloKwsInfo ptBr = ModeloKwsInfo(
    modelo: ModeloKws.ptBr,
    nomeArquivo: 'kws-ptbr-v1',
    sha256Esperado: '',
    tamanhoEsperado: 0,
    idioma: 'pt-BR',
  );

  static ModeloKwsInfo infoDe(ModeloKws modelo) =>
      modelo == ModeloKws.ptBr ? ptBr : gigaSpeech;

  /// Ordem de preferência: pt-BR primeiro se disponível, senão GigaSpeech.
  static List<ModeloKws> ordemDePreferencia({required bool ptBrDisponivel}) {
    if (ptBrDisponivel) return const [ModeloKws.ptBr, ModeloKws.gigaSpeech];
    return const [ModeloKws.gigaSpeech];
  }

  /// Chave de preferência onde o modelo ativo fica.
  static const String chaveModeloAtivo = 'jarvis.kws.modelo';

  /// Modelo padrão quando nada foi escolhido.
  static const ModeloKws padrao = ModeloKws.gigaSpeech;
}

/// Resultado da tentativa de carregar um modelo.
class ResultadoCarregamentoKws {
  const ResultadoCarregamentoKws({
    required this.modelo,
    required this.ok,
    required this.motivo,
  });

  final ModeloKws modelo;
  final bool ok;
  final String motivo;

  bool get usouFallback => !ok;
}

/// Regra pura de seleção: dado o modelo preferido e a disponibilidade, diz
/// qual modelo tentar primeiro e se o fallback é aceitável.
class SelecaoModeloKws {
  const SelecaoModeloKws._();

  /// Modelo a tentar primeiro.
  static ModeloKws primeiro({
    required ModeloKws preferido,
    required bool ptBrDisponivel,
  }) {
    if (preferido == ModeloKws.ptBr && ptBrDisponivel) {
      return ModeloKws.ptBr;
    }
    return ModeloKws.gigaSpeech;
  }

  /// Texto de aviso quando o pt-BR não está disponível.
  static String avisoPtBrIndisponivel() =>
      'Modelo de ativação em português não disponível neste aparelho. '
      'Usando o modelo em inglês (GigaSpeech). A precisão em pt-BR pode ser '
      'menor. Baixe o modelo pt-BR em Ajustes ▸ Ativação.';

  /// Texto quando nenhum modelo carrega.
  static String avisoNenhumModelo() =>
      'Nenhum modelo de ativação carregou. A ativação por voz está desligada '
      'até que um modelo seja instalado. Nada foi gravado com conjunto padrão.';
}
