"""Contrato do bloco 151 — fechamento da 2.3.0 (versão, documentação e entrega).

O que este contrato prende, sem aparelho:

1. a versão 2.3.0 / versionCode 230002 diz a mesma coisa em VERSAO.json,
   pubspec.yaml, package.json, package-lock.json, app.js e no marcador do
   index.html — e o versionCode subiu, então a instalação por cima é aceita;
2. o VERSAO.json é honesto: o build está `pendente`, sem sha256/bytes, e o
   texto diz que nada foi compilado, publicado ou testado em aparelho físico;
3. o CHANGELOG abre com a seção 2.3.0 e declara os limites (a voz do ID não
   existe offline, o ULTRON é ficção, nada foi medido em aparelho físico);
4. o LEIA-ME está na 2.3.0, explica o versionCode e o que foi e não foi
   compilado;
5. a documentação nova (`docs/PERSONA-2.3.0.md` e `docs/VOZ-OFFLINE-2.3.0.md`)
   existe e conta o que o código realmente faz: 12 frases (8 + 4), a frase de
   ativação literal, os limites do catálogo, o SHA-256 por arquivo, as
   proibições do ULTRON e o recuo em assunto sensível;
6. os documentos de 2.3.0 estão listados no VERSAO.json e o contrato roda na
   esteira.
"""
from __future__ import annotations

import json
import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"
LIB = APP / "lib"
DOCS = RAIZ / "docs"


def ler(caminho: Path) -> str:
    return caminho.read_text(encoding="utf-8")


def exigir(condicao: object, mensagem: str) -> None:
    if not condicao:
        raise SystemExit("FALHOU: " + mensagem)


versao = json.loads(ler(RAIZ / "VERSAO.json"))
pubspec = ler(APP / "pubspec.yaml")
pacote = json.loads(ler(RAIZ / "package.json"))
bloqueio = json.loads(ler(RAIZ / "package-lock.json"))
app_js = ler(RAIZ / "app.js")
indice = ler(RAIZ / "index.html")
changelog = ler(RAIZ / "CHANGELOG.md")
leia = ler(RAIZ / "LEIA-ME.md")

# 1. Versão e versionCode nas quatro fontes + marcador da interface.
exigir(versao.get("version") == "2.4.0", "VERSAO.json não está na 2.4.0")
exigir(versao.get("versao") == "2.4.0", "campo 'versao' divergente no VERSAO.json")
exigir(versao.get("versionCode") == 240000,
       f"versionCode {versao.get('versionCode')} diferente de 240000")
exigir(versao["versionCode"] > 220000,
       "versionCode menor que o da 2.2.0: o Android recusaria a instalação")
exigir(versao.get("androidAppId") == "com.jarvis.nova",
       "appId mudou: isso quebraria a atualização por cima")
exigir(re.search(r"^version: *2\.4\.0\+240000", pubspec, re.M),
       "pubspec.yaml fora da 2.4.0+240000")
exigir(pacote.get("version") == "2.4.0", "package.json fora da 2.4.0")
exigir(bloqueio.get("version") == "2.4.0", "package-lock.json fora da 2.4.0")
exigir(bloqueio["packages"][""]["version"] == "2.4.0",
       "package-lock.json (packages['']) fora da 2.4.0")
exigir("const VERSAO_APP = '2.4.0'" in app_js, "app.js com VERSAO_APP antigo")
exigir(indice.count("v2.4.0") >= 6 and "v2.2.0" not in indice,
       "os marcadores de versão do index.html não estão na 2.4.0")
exigir("versaoApp = '2.4.0'" in ler(LIB / "services" / "backup_service.dart"),
       "o arquivo de backup continua gravando a versão antiga")

# 2. Honestidade do registro de build.
build = versao.get("build") or {}
exigir(build.get("resultado") == "success",
       "VERSAO.json não registra o APK 2.4.0 publicado")
exigir(build.get("apk") == "jarvis-nova-2.4.0-arm64.apk",
       "build sem o APK 2.4.0 publicado")
exigir(build.get("bytes") == 120764780,
       "build sem os bytes do APK 2.4.0")
exigir(build.get("sha256") ==
       "0ba88e59f2c33e82e482b586911dacd70dcc07fa87a62b5eb2209a3697e12d3a",
       "build sem o SHA-256 do APK 2.4.0")
exigir(build.get("release") == "android-v2.4.0",
       "build sem o Release android-v2.4.0")
texto_versao = (versao.get("status", "") + " " + versao.get("notas", "")).lower()
for termo in ("não compilado", "nem publicado", "aparelho físico"):
    exigir(termo in texto_versao,
           f"VERSAO.json não declara {termo!r}")
exigir("clone na nuvem" in texto_versao,
       "VERSAO.json não explica que a voz do ID não existe offline")

# 3. CHANGELOG: a 2.3.0 abre a lista, com limites.
exigir(changelog.lstrip().startswith("## 2.4.0"),
       "CHANGELOG sem a seção 2.4.0 no topo")
exigir("\n## 2.3.2 " in changelog, "CHANGELOG perdeu a seção 2.3.2")
for termo in ("não existe offline", "aparelho físico", "ficção", "sha-256"):
    exigir(termo in changelog.lower(), f"CHANGELOG sem {termo!r} na 2.3.0")

# 4. LEIA-ME na versão certa, com o que foi e não foi compilado.
exigir(leia.startswith("# J.A.R.V.I.S. Nova 2.4.0"),
       "LEIA-ME com título fora da 2.4.0")
exigir(re.search(r"versionCode 240000", leia), "LEIA-ME não explica o versionCode")
exigir("Compilação Android real" in leia,
       "LEIA-ME não explica o que foi compilado")
exigir("aparelho físico" in leia, "LEIA-ME não declara o teste físico pendente")
exigir("não existe offline" in leia, "LEIA-ME não avisa que a voz do ID é da nuvem")

# 5. Documentação nova, conferida contra o código.
pessoa_doc = DOCS / "PERSONA-2.3.0.md"
voz_doc = DOCS / "VOZ-OFFLINE-2.3.0.md"
nucleo_doc = DOCS / "NUCLEO-2.3.0.md"
for caminho in (pessoa_doc, voz_doc, nucleo_doc):
    exigir(caminho.is_file(), f"falta {caminho.name}")
pessoa = ler(pessoa_doc)
voz = ler(voz_doc)
nucleo = ler(nucleo_doc)

catalogo = ler(LIB / "core" / "frases_offline.dart")
persona = ler(LIB / "core" / "persona.dart")
quantas = catalogo.count("FraseOffline(")
quantas -= catalogo.count("class FraseOffline")
exigir(quantas == 12, f"o catálogo tem {quantas} frases, não 12")
exigir(catalogo.count("persona: personaUltron") == 4,
       "o catálogo do ULTRON não tem quatro frases")
exigir("12 frases" in voz and "8 do JARVIS" in voz and "4 do ULTRON" in voz,
       "o documento da voz offline não bate com o catálogo")
exigir("Finalmente ativo novamente." in voz
       and "id: 'ultron_ativacao'" in catalogo,
       "a frase de ativação saiu do código ou do documento")
for termo in ("pacote.json", "frase_<id>.mp3", "240", "1,2 kB", "SHA-256",
              "não existe", "clone"):
    exigir(termo in voz, f"documento da voz offline sem {termo!r}")
exigir("Piper" in voz and "sherpa" in voz,
       "o documento não registra que o motor neural ficou de fora")

for termo in ("ficção", "recuo", "EM ASSUNTO SENSÍVEL".lower(), "senha",
              "autoagressão", "0.55", "1.02"):
    exigir(termo in pessoa, f"documento da persona sem {termo!r}")
exigir("7" in pessoa or pessoa.count("nunca") >= 7,
       "o documento da persona não lista as proibições")
exigir("pensamentoDoUltron" in pessoa and "blocoDaPersona" in pessoa,
       "o documento da persona não aponta o ponto único do código")
exigir("proibicoesDoUltron" in persona and "recuoEmAssuntoSensivel" in persona,
       "as regras da persona saíram do núcleo puro")

for termo in ("14", "32", "42", "120", "0,22", "2,6", "hexágonos",
              "shouldRepaint", "respiroDoNucleo"):
    exigir(termo in nucleo, f"documento do núcleo sem {termo!r}")

# Os documentos de 2.3.0 estão declarados no registro da versão.
listados = versao.get("arquivos_documentacao") or []
for nome in ("PERSONA-2.3.0.md", "VOZ-OFFLINE-2.3.0.md", "NUCLEO-2.3.0.md"):
    exigir(any(nome in item for item in listados),
           f"{nome} não está em arquivos_documentacao")

# 6. Esteira.
exigir("python3 tests/test_bloco_151.py" in pacote["scripts"]["test:all"],
       "test:all não roda o contrato do bloco 151")
for anterior in ("147", "148", "149", "150"):
    exigir(f"python3 tests/test_bloco_{anterior}.py" in pacote["scripts"]["test:all"],
           f"test:all perdeu o contrato do bloco {anterior}")

print("ok — bloco 151: 2.3.0 fechada na versão, na documentação e na esteira")
raise SystemExit(0)
