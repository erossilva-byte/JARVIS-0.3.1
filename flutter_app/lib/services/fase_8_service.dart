import '../core/seguranca_qualidade_medicao.dart';

/// Serviço de segurança, qualidade e medição do agente.
class SegurancaQualidadeService {
  SegurancaQualidadeService({
    FiltroInjecaoPrompt? filtro,
    GuardaSsrf? guardaSsrf,
    LimitadorTaxa? limitador,
    AuditoriaAgente? auditoria,
    PainelDiagnostico? painel,
  })  : _filtro = filtro ?? const FiltroInjecaoPrompt(),
        _guardaSsrf = guardaSsrf ?? const GuardaSsrf(),
        _limitador = limitador ?? LimitadorTaxa(),
        _auditoria = auditoria ?? AuditoriaAgente(),
        _painel = painel ?? PainelDiagnostico();

  final FiltroInjecaoPrompt _filtro;
  final GuardaSsrf _guardaSsrf;
  final LimitadorTaxa _limitador;
  final AuditoriaAgente _auditoria;
  final PainelDiagnostico _painel;

  FiltroInjecaoPrompt get filtro => _filtro;
  GuardaSsrf get guardaSsrf => _guardaSsrf;
  LimitadorTaxa get limitador => _limitador;
  AuditoriaAgente get auditoria => _auditoria;
  PainelDiagnostico get painel => _painel;

  RevisaoPrivacidade get privacidade => const RevisaoPrivacidade();
  GuardrailAgente get guardrail => const GuardrailAgente();
  AvaliadorRotasFerramentas get avaliador => const AvaliadorRotasFerramentas();

  bool entradaSegura(String texto) => !_filtro.bloqueia(texto);
  bool urlSegura(String url) => _guardaSsrf.urlSegura(url);
  bool dentroDoLimite(String chave) => _limitador.permite(chave);

  void registrarAcao(RegistroAuditoria registro) => _auditoria.registrar(registro);
  void registrarMedicao(MedicaoApp medicao) => _painel.registrarMedicao(medicao);
  void registrarTeste(ResultadoTesteAparelho teste) =>
      _painel.registrarTeste(teste);
}
