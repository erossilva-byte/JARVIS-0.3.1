#!/usr/bin/env python3
"""Bloco 156 — voz externa primeiro e voz neural offline (3.0.5).

Confere o contrato do pedido:
1. A voz externa nasce ligada e "sempre externa" nasce ligado; a do celular só
   entra quando a externa falha.
2. O FalaJarvis tenta externa > neural > Android, sem pular a neural.
3. O motor neural nativo, o serviço Dart, a tela de download e o segundo plano
   existem e estão ligados na build Android.
4. A versão 3.0.5 registra a mudança com honestidade (build publicado).
"""
from pathlib import Path
import json
import re

RAIZ = Path(__file__).resolve().parent.parent


def ler(caminho):
    return (RAIZ / caminho).read_text(encoding="utf-8")


def exigir(condicao, mensagem):
    if not condicao:
        raise SystemExit("FALHA bloco 156: " + mensagem)


# 1. Versão e registro.
versao = json.loads(ler("VERSAO.json"))
exigir(versao.get("version") == "3.0.5" and versao.get("versionCode") == 300005,
       "VERSAO.json fora da 3.0.5/300005")
exigir("version: 3.0.5+300005" in ler("flutter_app/pubspec.yaml"),
       "pubspec.yaml fora da 3.0.5+300005")
build = versao.get("build") or {}
exigir(build.get("resultado") == "success",
       "build da 3.0.5 deveria estar publicado no Release android-v3.0.5")
exigir(build.get("sha256") == "ce7aa8012fb5926e959b499f335f0376f350297638f3453f264ea79f1ba871f3",
       "sha256 do APK 3.0.5 diferente do arquivo .sha256 publicado")
exigir(build.get("bytes") == 121134634,
       "bytes do APK 3.0.5 diferente do tamanho publicado")
changelog = ler("CHANGELOG.md").lstrip()
exigir(changelog.startswith("## 3.0.5"), "CHANGELOG sem a seção 3.0.5 no topo")
secao = changelog.split("\n## ")[0].lower()
for termo in ("voz externa", "neural", "offline", "cadu", "faber",
              "jarvis", "ultron", "download", "publicado"):
    exigir(termo in secao, f"CHANGELOG da 3.0.5 sem {termo!r}")
exigir((RAIZ / "docs/VOZ-NEURAL-3.0.5.md").exists(),
       "documento da voz neural 3.0.5 ausente")

# 2. Voz externa ligada por padrão; "sempre externa" também.
servico_ext = ler("flutter_app/lib/services/voz_externa_service.dart")
exigir("getBool(chaveVozExternaAtiva) ?? true" in servico_ext,
       "voz externa deveria nascer ligada")
exigir("getBool(chaveVozExternaSempre) ?? true" in servico_ext,
       '"sempre externa" deveria nascer ligado')
exigir(re.search(r"static bool _sempre = true;", servico_ext) is not None,
       "VozExternaConfig._sempre deveria começar verdadeiro")

# 3. Ordem externa > neural > Android no FalaJarvis.
fala = ler("flutter_app/lib/services/fala_jarvis.dart")
for metodo in ("falar(", "falarEmFila("):
    exigir(metodo in fala, f"FalaJarvis sem {metodo}")
pos_neural = fala.find("VozNeuralConfig.disponivel &&\n        await _neural.falar")
pos_local = fala.find("await _local.falar(limpo")
exigir(pos_neural > 0 and pos_local > pos_neural,
       "a neural precisa ser tentada antes da voz do celular")
exigir("await _local.falarEmFila(limpo" in fala and
       fala.find("VozNeuralConfig.disponivel &&\n        await _neural.falar", pos_neural + 1) <
       fala.find("await _local.falarEmFila(limpo"),
       "no fluxo a neural também precisa vir antes da voz do celular")
exigir("VozDaFala.neural" in fala, "FalaJarvis não registra VozDaFala.neural")
exigir("await _neural.parar()" in fala, "parar() não interrompe a neural")
plano = ler("flutter_app/lib/core/plano_fala.dart")
exigir("neural," in plano, "VozDaFala.neural ausente")
diagnostico = ler("flutter_app/lib/core/diagnostico_voz.dart")
exigir("VozDaFala.neural =>" in diagnostico,
       "diagnóstico não mostra a voz neural")
main = ler("flutter_app/lib/main.dart")
exigir(main.count("VozNeuralConfig.carregar()") >= 2,
       "abertura e segundo plano precisam carregar a voz neural")

# 4. Motor nativo Java: catálogo, HTTPS, extração segura, síntese e áudio.
java = ler("JarvisVozNeural.java")
for termo in (
    "vits-piper-pt_BR-cadu-medium.tar.bz2",
    "vits-piper-pt_BR-faber-medium.tar.bz2",
    "67207562L",
    "67183065L",
    "https://github.com/k2-fsa/sherpa-onnx/releases/download",
    "OfflineTts",
    "OfflineTtsVitsModelConfig",
    "BZip2CompressorInputStream",
    "TarArchiveInputStream",
    "getCanonicalPath",
    "AudioTrack",
    "m.generate(limpo, falante, velocidade)",
    "mudarTom(", 
    "cfg.setMaxNumSentences(4)",
    "PREFIXO_MODELO",
    ".pronto",
    "SharedPreferences",
    "JarvisTimbre.INSTANCE.personaAtiva",
    "JarvisSensores.INSTANCE.modoNoturno",
    "HttpURLConnection",
):
    exigir(termo in java, f"JarvisVozNeural.java sem {termo!r}")
exigir("openConnection" in java and "https" in java,
       "download neural precisa usar HTTPS")
exigir(re.search(r"catch\s*\(\s*_?\w*\s*\)", java) is None,
       "todo catch do Java precisa de tipo e nome, como catch (Exception ignorada)")

# 5. Canal nativo, preparação da build e segundo plano.
main_kt = ler("flutter_app/android/MainActivity.kt")
for termo in ("vozNeuralStatus", "vozNeuralBaixar", "vozNeuralCancelar",
              "vozNeuralRemover", "vozNeuralAquecer", "vozNeuralFalar",
              "vozNeuralParar", "vozNeuralWorker"):
    exigir(termo in main_kt, f"MainActivity.kt sem o método {termo}")
exigir(main_kt.count("override fun onDestroy()") == 1,
       "MainActivity.kt com onDestroy duplicado ou ausente")
kws = ler("flutter_app/android/KwsForegroundService.kt")
exigir("JarvisVozNeural" in kws and "neural.falar(" in kws and
       "vozNeural?.parar()" in kws and "vozNeural?.shutdown()" in kws,
       "segundo plano não tenta/para a voz neural")
prep = ler("flutter_app/tool/prepare_android_kws.py")
exigir("JarvisVozNeural.java" in prep, "prepare_android_kws não copia o Java neural")
exigir("commons-compress" in prep, "build Android sem commons-compress")

# 6. Serviço Dart e tela de download.
dart = ler("flutter_app/lib/services/voz_neural_service.dart")
for termo in ("class VozNeural", "class VozNeuralModelo",
              "class VozNeuralStatus", "class VozNeuralConfig",
              "Future<VozNeuralStatus> status", "baixar(String id)",
              "Future<bool> cancelar", "Future<bool> remover",
              "Future<bool> aquecer", "Future<bool> falar",
              "com.jarvis.nova/voz", "tomUltron = 0.78",
              "velocidadeUltron = 0.92"):
    exigir(termo in dart, f"voz_neural_service.dart sem {termo!r}")
pagina = ler("flutter_app/lib/services/voz_externa_page.dart")
for termo in ("import 'persona_store.dart';", "VOZ NEURAL OFFLINE (DOWNLOAD)", "voz-neural-baixar-",
              "voz-neural-cancelar-", "voz-neural-testar", "_neuralTimer?.cancel()",
              "_carregarNeural()", "Usar no JARVIS", "Usar no ULTRON"):
    exigir(termo in pagina, f"tela de voz sem {termo!r}")
exigir("_baixarNeural" in pagina and "initState" in pagina,
       "tela neural incompleta")
trecho_init = pagina[pagina.find("void initState()"):pagina.find("void dispose()")]
exigir("_baixarNeural" not in trecho_init and "baixar(" not in trecho_init,
       "a tela não pode baixar voz sozinha ao abrir")
exigir("if (item is Map)" in dart or "item is Map" in dart,
       "parser do status neural frágil")

# 7. Testes Dart novos.
teste = ler("flutter_app/test/voz_neural_test.dart")
for termo in ("voz externa e \"sempre externa\" ficam ligadas por padrão",
              "falha da externa cai na neural antes da voz do celular",
              "sem neural instalada, a voz do celular é o último recurso"):
    exigir(termo in teste, f"teste Dart sem {termo!r}")

# 8. A esteira precisa rodar este contrato.
pkg = json.loads(ler("package.json"))
exigir("tests/test_bloco_156.py" in pkg["scripts"]["test:all"],
       "test:all não roda o contrato 156")

print("ok — bloco 156: voz externa primeiro e voz neural offline para JARVIS e ULTRON (3.0.5)")
