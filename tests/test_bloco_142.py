"""Bloco 142 — M6: o lançamento da 2.0.0 numa esteira só.

Confere, no texto dos arquivos:

1. as três esteiras da era Capacitor saíram do repositório — elas publicavam
   um APK de um app que não existe mais nesta árvore;
2. a esteira do Flutter é a única que publica o APK que se instala, e continua
   exigindo a chave de release (nunca a de debug);
3. a tag `v*` aciona essa esteira, e a tag é conferida contra `pubspec.yaml` e
   `VERSAO.json` antes de qualquer compilação;
4. `flutter analyze` e `flutter test` rodam antes de compilar: o que sai num
   Release não é "só mais um build";
5. as notas do Release vêm do `VERSAO.json`, a mesma fonte que o app mostra em
   Atualizações — sem texto de outra versão colado por engano;
6. versão e versionCode dizem a mesma coisa no `pubspec.yaml`, no `VERSAO.json`
   e no `package.json`, e a documentação registra o M6.

Não executa Flutter, Android nem aparelho: é contrato de código.
"""

from __future__ import annotations

import json
import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
FLUXOS = RAIZ / ".github" / "workflows"


def ler(caminho: Path) -> str:
    if not caminho.is_file():
        raise SystemExit(f"FALHOU: {caminho.relative_to(RAIZ)} não encontrado")
    return caminho.read_text(encoding="utf-8")


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        raise SystemExit(f"FALHOU: {mensagem}")


# 1. As esteiras da era Capacitor saíram do repositório.
for morta in ("build-apk.yml", "release-apk.yml", "ci-android-auditoria.yml"):
    exigir(not (FLUXOS / morta).exists(), f"{morta} continua no repositório")

fluxos = sorted(FLUXOS.glob("*.yml"))
exigir(fluxos, "nenhuma esteira no repositório")

# 2 e 3. Uma só esteira publica o APK que se instala, e a tag a aciona.
oficial_nome = "flutter-release-apk.yml"
oficial = ler(FLUXOS / oficial_nome)

publicadores = [f.name for f in fluxos if "gh release create" in ler(f)]
exigir(oficial_nome in publicadores,
       "a esteira do Flutter não publica o APK num Release")
for nome in publicadores:
    if nome != oficial_nome:
        texto = ler(FLUXOS / nome)
        exigir("-teste" in texto,
               f"{nome} publica um Release sem ser a esteira oficial e sem "
               "marcar o artefato como de teste")

exigir(re.search(r"^on:\n(?:.*\n)*?  push:\n    tags: \['android-v\*'\]", oficial, re.M),
       "a tag android-v* não aciona a esteira do APK de release")
exigir("      tags: ['v*']" not in oficial,
       "a esteira do APK ainda dispara com tag v* (convenção do PC), que não é a tag Android")
exigir("workflow_dispatch" in oficial,
       "a esteira do APK de release perdeu o disparo manual")
exigir("GITHUB_REF_TYPE" in oficial
       and 'android-v*) TAG="${GITHUB_REF_NAME#android-v}"' in oficial
       and 'v*) TAG="${GITHUB_REF_NAME#v}"' in oficial,
       "a esteira não confere a tag (com prefixo android-v ou v) contra a versão publicada")
exigir("ci/conferir_versao.py" in oficial and '--tag "${GITHUB_REF_NAME:-}"' in oficial,
       "a esteira não usa o portão único de versão (ci/conferir_versao.py) com a tag")
exigir("VERSAO.json" in oficial and "versionCode" in oficial,
       "a esteira não confere o versionCode do VERSAO.json")

# 4. Testar e analisar antes de compilar; chave de release exigida.
for trecho, motivo in [
    ("flutter analyze", "a esteira do release não analisa o código"),
    ("flutter test", "a esteira do release não roda os testes"),
    ("--exigir-release", "a esteira do release não confere a assinatura"),
    ("JARVIS_KEYSTORE_B64", "a esteira do release não exige a chave do projeto"),
    ("sha256sum", "o APK do release sai sem SHA-256"),
    ("--target-platform android-arm64", "o APK distribuído precisa ser arm64"),
]:
    exigir(trecho in oficial, f"esteira do release sem {trecho!r} ({motivo})")
exigir(oficial.index("flutter analyze") < oficial.index("flutter build apk"),
       "a esteira compila antes de analisar")
exigir(oficial.index("flutter test") < oficial.index("flutter build apk"),
       "a esteira compila antes de testar")

# 5. Notas do Release a partir do VERSAO.json, nunca de um relatório antigo.
exigir("NOTAS_RELEASE" in oficial and "['notas']" in oficial,
       "as notas do Release não vêm do VERSAO.json")
exigir("2026-11-21_092-atualizacao-ota.md" not in oficial,
       "as notas do Release ainda são as da 1.111.0")

# 6. Versão e versionCode iguais em três lugares.
pubspec = ler(RAIZ / "flutter_app" / "pubspec.yaml")
achado = re.search(r"^version: *([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)", pubspec, re.M)
exigir(achado is not None, "pubspec.yaml sem version: X.Y.Z+versionCode")
versao_pubspec, codigo_pubspec = achado.groups()

versao = json.loads(ler(RAIZ / "VERSAO.json"))
pacote = json.loads(ler(RAIZ / "package.json"))
exigir(versao["version"] == versao_pubspec,
       f"VERSAO.json ({versao['version']}) e pubspec ({versao_pubspec}) divergem")
exigir(str(versao["versionCode"]) == codigo_pubspec,
       f"versionCode divergente: VERSAO.json ({versao['versionCode']}) e "
       f"pubspec ({codigo_pubspec})")
exigir(pacote["version"] == versao_pubspec,
       f"package.json ({pacote['version']}) e pubspec ({versao_pubspec}) divergem")

# 7. A suíte e a documentação registram o bloco.
suite = pacote["scripts"]["test:all"]
exigir("tests/test_bloco_142.py" in suite,
       "package.json não roda tests/test_bloco_142.py no test:all")

historico = ler(RAIZ / "CHANGELOG.md").split("## 1.111.0")[0].lower()
for termo in ("lançamento", "tag", "esteira"):
    exigir(termo in historico, f"CHANGELOG sem {termo!r} na 2.0.0")
leia = ler(RAIZ / "LEIA-ME.md").split("## 1.111.0")[0].lower()
exigir("tag" in leia and "apk" in leia,
       "LEIA-ME sem o caminho de lançamento (tag → APK)")
exigir("M6" in ler(RAIZ / "CHANGELOG.md") or "M6" in ler(RAIZ / "LEIA-ME.md"),
       "documentação não registra o M6")

print("ok — bloco 142: uma esteira só, tag conferida e Release publicado")
