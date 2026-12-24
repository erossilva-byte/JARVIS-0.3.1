# Contrato da Fase 8: segurança, qualidade e medição do agente.
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"
LIB = APP / "lib"
TESTES = RAIZ / "tests"

def ler(caminho):
    return caminho.read_text(encoding="utf-8") if caminho.is_file() else ""

def exigir(condicao, mensagem):
    if not condicao:
        raise SystemExit(f"FALHA: {mensagem}")

dart_core = ler(TESTES / "test_dart_core.py")

# Núcleo puro.
seg = ler(LIB / "core" / "seguranca_qualidade_medicao.dart")
for termo, desc in (
    ("enum RiscoAcao", "níveis de risco"),
    ("requerConfirmacao", "confirmação por risco"),
    ("padroesInjecaoPrompt", "padrões de injeção"),
    ("FiltroInjecaoPrompt", "filtro de injeção"),
    ("analisar", "análise de injeção"),
    ("bloqueia", "bloqueio de injeção"),
    ("GuardaSsrf", "guarda SSRF"),
    ("urlSegura", "validação de URL"),
    ("LimitadorTaxa", "limitador de taxa"),
    ("AuditoriaAgente", "auditoria"),
    ("RegistroAuditoria", "registro de auditoria"),
    ("CapacidadeAgente", "capacidade com risco"),
    ("GuardrailAgente", "guardrail"),
    ("RevisaoPrivacidade", "revisão de privacidade"),
    ("saidaPermitida", "saída de dados com consentimento"),
    ("PainelDiagnostico", "painel de diagnóstico"),
    ("ResultadoTesteAparelho", "resultado de teste em aparelho"),
    ("MedicaoApp", "medição do app"),
    ("AvaliadorRotasFerramentas", "avaliador de rotas e ferramentas"),
    ("ResultadoAvaliacao", "resultado de avaliação"),
    ("testesAparelhoEsperados", "testes de aparelho esperados"),
):
    exigir(termo in seg, f"seguranca_qualidade_medicao.dart sem {desc}")
for proibido in ("package:flutter", "dart:io", "http.", "SharedPreferences"):
    exigir(proibido not in seg,
           f"seguranca_qualidade_medicao.dart (puro) não pode usar {proibido}")

# Cópias equivalentes.
for nome in ("seguranca_agente.dart", "seguranca_qualidade.dart", "injecao_prompt.dart",
             "privacidade.dart", "diagnostico.dart", "avaliacao.dart",
             "qualidade.dart", "medicao.dart", "fase_8.dart"):
    copia = ler(LIB / "core" / nome)
    exigir("class PainelDiagnostico" in copia and "class FiltroInjecaoPrompt" in copia,
           f"{nome} precisa ser cópia do núcleo da Fase 8")

# Serviço.
serv = ler(LIB / "services" / "seguranca_qualidade_service.dart")
for termo, desc in (
    ("class SegurancaQualidadeService", "serviço da Fase 8"),
    ("entradaSegura", "entrada segura"),
    ("urlSegura", "URL segura"),
    ("dentroDoLimite", "limite de taxa"),
    ("registrarAcao", "auditoria"),
    ("registrarTeste", "teste em aparelho"),
):
    exigir(termo in serv, f"seguranca_qualidade_service.dart sem {desc}")

# Teste puro registrado.
exigir("tool/seguranca_qualidade_medicao_test.dart" in dart_core,
       "teste puro da Fase 8 não registrado em test_dart_core.py")
exigir((APP / "tool" / "seguranca_qualidade_medicao_test.dart").is_file(),
       "teste puro da Fase 8 ausente")
fonte = ler(APP / "tool" / "seguranca_qualidade_medicao_test.dart")
for termo in ("FiltroInjecaoPrompt", "GuardaSsrf", "LimitadorTaxa", "AuditoriaAgente",
              "PainelDiagnostico", "AvaliadorRotasFerramentas", "RevisaoPrivacidade"):
    exigir(termo in fonte, f"teste da Fase 8 sem {termo}")

# Documentação.
fase8_doc = RAIZ / "docs" / "FASE-8-SEGURANCA-QUALIDADE-MEDICAO.md"
exigir(fase8_doc.is_file(), "documento da Fase 8 ausente")
relatorio = RAIZ / "docs" / "relatorios" / "2026-12-24_fase-8.md"
exigir(relatorio.is_file(), "relatório da Fase 8 ausente")

print("OK: Fase 8 — segurança, qualidade e medição do agente.")
