#!/usr/bin/env python3
"""Contrato da Fase 3 — modelo pt-BR de ativação e detector híbrido refinado.

Fase 3 (modelo pt-BR e detector híbrido):
1. `core/modelo_kws.dart` é puro e define ModeloKws (gigaSpeech, ptBr),
   CatalogoModeloKws (ordem de preferência, chave, padrão), SelecaoModeloKws
   (primeiro, avisos) com fallback explícito e sem conjunto padrão silencioso.
2. `tools/baixar_modelo_kws_ptbr.py` existe e é honesto sobre o estado
   pendente (URL/SHA-256/tamanho a preencher), espelhando
   baixar_modelo_asr.py.
3. `grafias_ultron.dart` ganha grafias pt-BR (ultrô, ultrom, ultro) além
   das já existentes.
4. `tool/modelo_kws_ptbr_test.dart` existe e está registrado em
   tests/test_dart_core.py.
5. A versão é 3.16.0/316000 (fechamento da Fase 3).
"""
from __future__ import annotations

import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"
LIB = APP / "lib"
TESTES = RAIZ / "tests"

falhas: list[str] = []


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        falhas.append(mensagem)


def ler(caminho: Path) -> str:
    if not caminho.is_file():
        falhas.append(f"{caminho.relative_to(RAIZ)} não encontrado")
        return ""
    return caminho.read_text(encoding="utf-8")


# ---------------------------------------------------------------- Modelo KWS
modelo = ler(LIB / "core" / "modelo_kws.dart")
exigir("enum ModeloKws" in modelo, "falta enum ModeloKws")
exigir("gigaSpeech" in modelo and "ptBr" in modelo,
       "ModeloKws precisa ter gigaSpeech e ptBr")
exigir("class CatalogoModeloKws" in modelo, "falta CatalogoModeloKws")
exigir("ordemDePreferencia" in modelo, "falta ordemDePreferencia")
exigir("chaveModeloAtivo" in modelo and "jarvis.kws.modelo" in modelo,
       "falta chave jarvis.kws.modelo")
exigir("class SelecaoModeloKws" in modelo, "falta SelecaoModeloKws")
exigir("static ModeloKws primeiro(" in modelo, "falta SelecaoModeloKws.primeiro")
exigir("avisoPtBrIndisponivel" in modelo, "falta avisoPtBrIndisponivel")
exigir("avisoNenhumModelo" in modelo, "falta avisoNenhumModelo")
exigir("conjunto padrão" in modelo or "conjunto padrão" in modelo.lower()
       or "padrão silencioso" in modelo or "Nada foi gravado com conjunto padrão" in modelo,
       "avisoNenhumModelo deve dizer que não usa conjunto padrão")
exigir("padrao = ModeloKws.gigaSpeech" in modelo or "padrao=ModeloKws.gigaSpeech" in modelo
       or "static const ModeloKws padrao = ModeloKws.gigaSpeech" in modelo,
       "padrão precisa ser gigaSpeech")

# ---------------------------------------------------------------- Script
script = ler(RAIZ / "tools" / "baixar_modelo_kws_ptbr.py")
exigir("PENDENTE = True" in script, "script precisa marcar PENDENTE = True (honesto)")
exigir("sha256_de" in script, "script precisa ter sha256_de")
exigir("kws-ptbr.onnx" in script, "script precisa nomear kws-ptbr.onnx")
exigir("def principal" in script, "script precisa de principal()")

# ---------------------------------------------------------------- Grafias
grafias = ler(LIB / "core" / "grafias_ultron.dart")
for g in ("ultrô", "ultrom", "ultro"):
    exigir(f"'{g}'" in grafias, f"grafias_ultron.dart sem '{g}' (pt-BR)")
# grafias originais preservadas
for g in ("ultron", "ultran", "altron"):
    exigir(f"'{g}'" in grafias, f"grafias_ultron.dart perdeu '{g}'")

# ---------------------------------------------------------------- Teste Dart
teste = ler(APP / "tool" / "modelo_kws_ptbr_test.dart")
exigir("modelo_kws.dart" in teste, "teste não importa modelo_kws.dart")
dart_core = ler(TESTES / "test_dart_core.py")
exigir("modelo_kws_ptbr_test.dart" in dart_core,
       "teste Dart não registrado em test_dart_core.py")

# ---------------------------------------------------------------- TTS local
tts = ler(LIB / "core" / "tts_local.dart")
exigir("enum PerfilTts" in tts, "falta PerfilTts")
exigir("enum FonteFala" in tts, "falta FonteFala")
exigir("class OrdemFala" in tts, "falta OrdemFala")
exigir("cacheExterno" in tts and "ttsLocal" in tts and "ttsAparelho" in tts,
       "FonteFala precisa ter cacheExterno, ttsLocal, ttsAparelho")
exigir("podeTrocarNoMeio" in tts, "falta podeTrocarNoMeio")

# ---------------------------------------------------------------- Locutor Fase 3
loc = ler(LIB / "core" / "locutor_fase3.dart")
exigir("class LocutorFase3" in loc, "falta LocutorFase3")
exigir("audioQualidadeOk" in loc, "falta audioQualidadeOk")
exigir("limiarPiso" in loc, "falta limiarPiso")
exigir("textoFallbackPin" in loc, "falta textoFallbackPin")
exigir("ResultadoLocutorFinal" in loc, "falta ResultadoLocutorFinal")

# ---------------------------------------------------------------- Detector híbrido
det = ler(LIB / "core" / "detector_hibrido.dart")
exigir("class DetectorHibrido" in det, "falta DetectorHibrido")
exigir("combinar" in det, "falta combinar")
exigir("porKws" in det, "falta porKws")

# ---------------------------------------------------------------- Kotlin sincronizado
kotlin_grafias = ler(APP / "android" / "JarvisDetectorHibrido.kt")
exigir('"ultrô"' in kotlin_grafias and '"ultrom"' in kotlin_grafias and '"ultro"' in kotlin_grafias,
       "Kotlin GrafiasUltron precisa ter grafias pt-BR (ultrô, ultrom, ultro)")

kotlin_tts = ler(APP / "android" / "JarvisTtsLocal.kt")
exigir("object JarvisTtsLocal" in kotlin_tts, "falta JarvisTtsLocal.kt")
exigir("disponivel" in kotlin_tts, "JarvisTtsLocal precisa de disponivel()")

# ---------------------------------------------------------------- Fase 3 integrada no Android
detector_kotlin = ler(APP / "android" / "DetectorHibrido.kt")
exigir("object DetectorHibrido" in detector_kotlin, "falta DetectorHibrido.kt (Android)")
exigir("fun porKws" in detector_kotlin and "fun combinar" in detector_kotlin,
       "DetectorHibrido.kt precisa de porKws e combinar")
exigir("fun resumo" in detector_kotlin, "DetectorHibrido.kt precisa de resumo")

locutor_kotlin = ler(APP / "android" / "LocutorFase3.kt")
exigir("object LocutorFase3" in locutor_kotlin, "falta LocutorFase3.kt (Android)")
exigir("fun audioQualidadeOk" in locutor_kotlin, "LocutorFase3.kt precisa de audioQualidadeOk")
exigir("const val LIMIAR_PISO" in locutor_kotlin or "LIMIAR_PISO" in locutor_kotlin,
       "LocutorFase3.kt precisa de LIMIAR_PISO")
exigir("TEXTO_FALLBACK_PIN" in locutor_kotlin, "LocutorFase3.kt precisa de TEXTO_FALLBACK_PIN")

# integração no caminho Android
servico = ler(APP / "android" / "KwsForegroundService.kt")
exigir("DetectorHibrido.combinar" in servico,
       "KwsForegroundService.kt não usa DetectorHibrido.combinar")
exigir("LocutorFase3" in (RAIZ / "flutter_app" / "android" / "JarvisLocutor.kt").read_text(encoding="utf-8") if (RAIZ / "flutter_app" / "android" / "JarvisLocutor.kt").is_file() else "",
       "JarvisLocutor.kt não integra LocutorFase3")

# ---------------------------------------------------------------- Testes Dart registrados
for nome in ("tts_local_test.dart", "locutor_fase3_test.dart",
             "detector_hibrido_test.dart", "modelo_kws_ptbr_test.dart"):
    exigir(nome in dart_core, f"{nome} não registrado em test_dart_core.py")

# ---------------------------------------------------------------- Versão
import json
versao = json.loads(ler(RAIZ / "VERSAO.json"))
exigir(versao.get("version") == "3.16.0", "versão precisa ser 3.16.0 (fechamento da Fase 3)")
exigir(versao.get("versionCode") == 316000, "versionCode precisa ser 316000")

if falhas:
    for f in falhas:
        print(f"FALHA: {f}")
    print(f"\nFase 3: {len(falhas)} problema(s).")
    raise SystemExit(1)
print("OK: Fase 3 — modelo KWS pt-BR (seleção, preferência, fallback honesto), "
      "grafias pt-BR e script pendente documentado.")
