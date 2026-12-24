#!/usr/bin/env python3
"""Contrato das Fases 0 e 1 do roteiro — versão/Release, ULTRON e KWS.

Fase 0 (versão e Release):

1. versão 3.13.0 e versionCode 313000 (maior que o 307000 da 3.7.0 publicada)
   em VERSAO.json, pubspec, package.json, package-lock, app.js, index.html,
   LEIA-ME e CHANGELOG, com build ainda `pendente` (nada de status falso);
2. esteira Android dispara com tag `android-v*`; a do PC continua com `v*`;
   a conferência aceita `android-v`, `v` e a forma nua, e recusa outro prefixo;
3. documentação registra a base real (2.2.0), a release 3.7.0 sem fonte e o
   escopo do legado web/Electron; `MODO-OFFLINE.md` sem título 1.1.0.

Fase 1 (ULTRON e motor KWS):

4. `keywords_ultron.txt` e `variantesUltron` usam a tokenização oficial
   (`▁A L T RO N` para ALTRON) e batem com a fixture gerada pelo sherpa-onnx;
5. sensibilidade do ULTRON é mais exigente (ajuste -10, 65% no lugar de 75%);
6. guarda de modo normalizada e tolerante (distância ≤ 1 em alvos com 5+
   letras), no Dart e no Kotlin, sem cruzar personas (regra conferida aqui em
   Python contra as palavras reais dos dois conjuntos);
7. `JarvisKwsEngine` recusa iniciar quando o modo manda linhas de hotword e
   nenhuma pode ser gravada; o serviço avisa quando o ULTRON cai para o
   conjunto do JARVIS;
8. o contrato roda no `test:all` e a fixture/gerador existem.
"""

from __future__ import annotations

import json
import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"
LIB = APP / "lib"
ASSETS = APP / "assets" / "hotwords"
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


# ---------------------------------------------------------------- Fase 0
versao = json.loads(ler(RAIZ / "VERSAO.json"))
exigir(versao.get("version") == "3.13.0", "VERSAO.json fora da 3.13.0")
exigir(versao.get("versao") == "3.13.0", "campo 'versao' do VERSAO.json fora da 3.13.0")
exigir(versao.get("versionCode") == 313000,
       "versionCode precisa ser 313000 (maior que o 307000 da 3.7.0)")
exigir(313000 > 307000, "versionCode precisa superar o 307000 publicado")
exigir(versao.get("build", {}).get("resultado") == "pendente",
       "build 3.13.0 não pode ser declarado concluído sem compilação real")

pubspec = ler(APP / "pubspec.yaml")
exigir(re.search(r"^version:\s*3\.13\.0\+313000\s*$", pubspec, re.M) is not None,
       "pubspec.yaml fora da 3.13.0+313000")
pacote = json.loads(ler(RAIZ / "package.json"))
exigir(pacote.get("version") == "3.13.0", "package.json fora da 3.13.0")
bloqueio = json.loads(ler(RAIZ / "package-lock.json"))
exigir(bloqueio.get("version") == "3.13.0", "package-lock.json fora da 3.13.0")
exigir(bloqueio.get("packages", {}).get("", {}).get("version") == "3.13.0",
       "package-lock.json (packages['']) fora da 3.13.0")
exigir("const VERSAO_APP = '3.13.0';" in ler(RAIZ / "app.js"),
       "app.js com VERSAO_APP fora da 3.13.0")
exigir("v2.2.0" not in ler(RAIZ / "index.html"), "index.html ainda mostra v2.2.0")
exigir("v3.13.0" in ler(RAIZ / "index.html"), "index.html sem o chip v3.13.0")
changelog = ler(RAIZ / "CHANGELOG.md")
exigir(changelog.lstrip().startswith("## 3.13.0"), "CHANGELOG sem a seção 3.13.0 no topo")
leia = ler(RAIZ / "LEIA-ME.md")
exigir(leia.startswith("# J.A.R.V.I.S. Nova 3.13.0"), "LEIA-ME com título fora da 3.13.0")
for termo in ("versionCode 313000", "android-v*", "legado", "2.2.0", "3.7.0"):
    exigir(termo in leia, f"LEIA-ME não registra {termo!r}")

android_yaml = ler(RAIZ / ".github/workflows/flutter-release-apk.yml")
exigir(re.search(r"^on:\n(?:.*\n)*?  push:\n    tags: \['android-v\*'\]",
                 android_yaml, re.M) is not None,
       "esteira Android não dispara com tag android-v*")
exigir("      tags: ['v*']" not in android_yaml,
       "esteira Android ainda dispara com tag v*")
exigir("android-v*) TAG=\"${GITHUB_REF_NAME#android-v}\"" in android_yaml
       and "v*) TAG=\"${GITHUB_REF_NAME#v}\"" in android_yaml,
       "esteira Android não trata os prefixos android-v e v")
exigir("ci/conferir_versao.py" in android_yaml, "esteira Android não usa o portão de versão")
pc_yaml = ler(RAIZ / ".github/workflows/release-pc.yml")
exigir("tags: ['v*']" in pc_yaml, "release-pc.yml perdeu o disparo por tag v*")
conferir = ler(RAIZ / "ci/conferir_versao.py")
exigir('limpa.startswith("android-v")' in conferir,
       "ci/conferir_versao.py não aceita prefixo android-v")
conferir_teste = ler(TESTES / "test_conferir_versao.py")
exigir('tag="android-v2.2.0"' in conferir_teste, "teste do portão sem caso android-v")
exigir("tag com prefixo desconhecido" in conferir_teste,
       "teste do portão não recusa prefixo desconhecido")
exigir(ler(RAIZ / "MODO-OFFLINE.md").startswith("# Modo Offline — J.A.R.V.I.S. Nova 3.13.0"),
       "MODO-OFFLINE.md ainda com título de versão antiga")

# ---------------------------------------------------------------- Fase 1
fixture_path = APP / "test" / "fixtures" / "kws" / "hotwords_esperadas.json"
exigir(fixture_path.is_file(), "falta a fixture hotwords_esperadas.json")
fixture = json.loads(fixture_path.read_text(encoding="utf-8")) if fixture_path.is_file() else {}
palavras = fixture.get("palavras", {})
exigir(palavras.get("ALTRON") == "▁A L T RO N",
       "fixture oficial do ALTRON precisa ser ▁A L T RO N")
exigir(palavras.get("ULTRON") == "▁ UL T RO N" and palavras.get("UTRON") == "▁ U T RO N",
       "fixture oficial de ULTRON/UTRON divergente")
exigir(fixture.get("versao_sherpa_onnx") == "1.13.8",
       "fixture precisa registrar sherpa-onnx 1.13.8")

asset_ultron = [linha.strip() for linha in ler(ASSETS / "keywords_ultron.txt").splitlines()
                if linha.strip() and not linha.strip().startswith("#")]
exigir([" ".join(l.split()) for l in asset_ultron] == fixture.get("ultron_linhas"),
       "keywords_ultron.txt diverge da fixture oficial")
exigir("▁ AL T RO N" not in ler(ASSETS / "keywords_ultron.txt").split("\n")[:-5],
       "keywords_ultron.txt ainda tem a linha antiga do ALTRON")

tokens = {linha.split()[0] for linha in
          ler(APP / "test" / "fixtures" / "kws" / "tokens.txt").splitlines() if linha.split()}
for linha in asset_ultron:
    for token in linha.split():
        exigir(token in tokens, f"token «{token}» do ULTRON fora do tokens.txt")

dart = ler(LIB / "core" / "hotword_por_modo.dart")
exigir("static const int ajusteDeSensibilidadeUltron = -10;" in dart,
       "ajuste do ULTRON precisa ser -10 (mais exigente)")
exigir("tokens: '▁A L T RO N'," in dart, "variantesUltron.altron fora da fixture")
exigir("static int sensibilidadeDe(Persona persona, int base)" in dart,
       "falta sensibilidadeDe no núcleo Dart")
exigir("alvo.length >= 5 && _distanciaAteUm(chave, alvo)" in dart,
       "guarda Dart não aplica distância ≤ 1 só em alvos com 5+ letras")
exigir("_chaveHotword(ouvido)" in dart and "_chaveHotword(linha)" in dart,
       "guarda Dart não normaliza ouvido e linha")

kotlin = ler(APP / "android" / "KwsForegroundService.kt")
exigir("private const val LIMIAR_EXTRA_ULTRON = -10" in kotlin,
       "LIMIAR_EXTRA_ULTRON precisa ser -10 no Kotlin")
exigir("LIMIAR_EXTRA_ULTRON = 10" not in kotlin,
       "Kotlin ainda usa o ajuste positivo de 10")
exigir("private fun normalizarHotword(texto: String): String" in kotlin,
       "Kotlin sem normalizarHotword")
exigir("private fun distanciaAteUm(a: String, b: String): Boolean" in kotlin,
       "Kotlin sem distanciaAteUm")
exigir("alvo == chave || (alvo.length >= 5 && distanciaAteUm(chave, alvo))" in kotlin,
       "guarda Kotlin não aplica distância ≤ 1 só em alvos com 5+ letras")
exigir("fun estaUsandoConjuntoDoJarvis(context: Context): Boolean" in kotlin,
       "Kotlin sem detecção da queda para o conjunto do JARVIS")
exigir("Modo ULTRON sem conjunto próprio: ouvindo o conjunto do JARVIS" in kotlin,
       "serviço não avisa quando o ULTRON cai para o conjunto do JARVIS")
exigir("val extra = if (modoAtual(context) == \"ultron\") LIMIAR_EXTRA_ULTRON else 0" in kotlin,
       "sensibilidadeDoModo no Kotlin não soma o ajuste do ULTRON")

java = ler(RAIZ / "JarvisKwsEngine.java")
exigir("int gravadas = gravarPalavrasChave(dir);" in java,
       "JarvisKwsEngine não guarda o retorno de gravarPalavrasChave")
exigir("linhasHotword != null && !linhasHotword.trim().isEmpty() && gravadas <= 0" in java
       and "throw new IllegalStateException(" in java,
       "motor KWS não falha explicitamente quando o conjunto do modo não grava")
exigir("o detector não inicia com outro conjunto" in java,
       "erro do motor não explica que não usa outro conjunto")

# Regra da guarda (referência em Python, a mesma do Dart e do Kotlin).
def chave(texto: str) -> str:
    texto = texto.replace("▁", "").upper()
    return "".join(c for c in texto if "A" <= c <= "Z")


def distancia_ate_um(a: str, b: str) -> bool:
    if abs(len(a) - len(b)) > 1:
        return False
    if len(a) == len(b):
        return sum(1 for x, y in zip(a, b) if x != y) == 1
    curto, longo = (a, b) if len(a) < len(b) else (b, a)
    i = j = 0
    pulou = False
    while i < len(curto) and j < len(longo):
        if curto[i] == longo[j]:
            i += 1
            j += 1
            continue
        if pulou:
            return False
        pulou = True
        j += 1
    return True


def aceita(ouvido: str, linhas: list[str]) -> bool:
    ch = chave(ouvido)
    if not ch:
        return False
    for linha in linhas:
        alvo = chave(linha)
        if alvo and (alvo == ch or (len(alvo) >= 5 and distancia_ate_um(ch, alvo))):
            return True
    return False


ultron_linhas = fixture.get("ultron_linhas", [])
jarvis_linhas = [linha.strip() for linha in ler(ASSETS / "keywords_jarvis.txt").splitlines()
                 if linha.strip() and not linha.strip().startswith("#")]
for ouvido in ("ULTRON", "UTRON", "ALTRON", "▁ UL T RO N", "▁A L T RO N", "ULTRO"):
    exigir(aceita(ouvido, ultron_linhas), f"regra do ULTRON deveria aceitar {ouvido!r}")
for ouvido in ("JARVIS", "▁ JA R VI S", "JARVES", "CHARLES", "▁CHA R LES"):
    exigir(aceita(ouvido, jarvis_linhas), f"regra do JARVIS deveria aceitar {ouvido!r}")
for ouvido in ("JARVIS", "▁ JA R VI S", "JARVES", "CHARLES", "JAVA"):
    exigir(not aceita(ouvido, ultron_linhas), f"ULTRON não pode aceitar {ouvido!r}")
for ouvido in ("ULTRON", "UTRON", "ALTRON", "▁ UL T RO N", "ULTRO"):
    exigir(not aceita(ouvido, jarvis_linhas), f"JARVIS não pode aceitar {ouvido!r}")
exigir(not aceita("ALTRAM", ultron_linhas), "duas letras de diferença precisam ser recusadas")
exigir(aceita("JAVA", jarvis_linhas) is False, "alvo curto não aceita distância")

dart_teste = ler(APP / "tool" / "hotword_modo_test.dart")
exigir("iguais(65, HotwordDoModo.sensibilidadeDe(Persona.ultron, 75)" in dart_teste,
       "teste Dart do ULTRON não espera 65%")
exigir("contains('65%')" in dart_teste, "teste Dart do resumo não espera 65%")
exigir("-- guarda tolerante (Fase 1)" in dart_teste or "guarda tolerante (Fase 1)" in dart_teste,
       "teste Dart sem casos da guarda tolerante")
exigir("contains('85%')" not in ler(APP / "test" / "hotword_ultron_card_test.dart"),
       "teste do cartão ULTRON ainda espera 85%")

gerador = ler(RAIZ / "tools" / "gerar_fixture_hotwords.py")
exigir("text2token" in gerador and "hotwords_esperadas.json" in gerador,
       "gerador da fixture não usa o tokenizador oficial")
exigir("tests/test_fases_0_1.py" in pacote.get("scripts", {}).get("test:all", ""),
       "este contrato precisa rodar em npm run test:all")

if falhas:
    for f in falhas:
        print(f"FALHA: {f}")
    print(f"\nFases 0 e 1: {len(falhas)} problema(s).")
    raise SystemExit(1)
print("OK: Fases 0 e 1 — versão 3.13.0/313000, esteira android-v*, ULTRON mais "
      "exigente, tokenização oficial, guarda tolerante e KWS sem fallback mudo.")
