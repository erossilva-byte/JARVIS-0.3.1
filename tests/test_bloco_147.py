"""Contrato do bloco 147 — pacote de voz offline (frases do ID + voz do Android).

Sem modelo neural, como o dono decidiu. O que este contrato prende:

1. o catálogo de frases é fechado e mora no núcleo puro, com o conjunto do
   ULTRON separado — a frase de ativação é dele;
2. o serviço grava nome determinístico + SHA-256, confere na leitura e toca pelo
   canal de voz existente;
3. nada baixa sozinho: abrir a tela só lê o que já está no aparelho;
4. a voz pt-BR do Android tem caminho de sistema (conferir e abrir a tela), sem
   o app baixar modelo grande;
5. a tela diz a verdade: só as frases previstas tocam offline e o tamanho
   estimado aparece antes da ação;
6. os testes rodam na esteira.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"


def ler(caminho: Path) -> str:
    return caminho.read_text(encoding="utf-8")


def exigir(condicao: object, mensagem: str) -> None:
    if not condicao:
        raise SystemExit("FALHOU: " + mensagem)


catalogo = ler(APP / "lib" / "core" / "frases_offline.dart")
servico = ler(APP / "lib" / "services" / "frases_offline_service.dart")
pagina = ler(APP / "lib" / "services" / "voz_externa_page.dart")
voz_kt = ler(APP / "android" / "JarvisVoz.kt")
principal = ler(APP / "android" / "MainActivity.kt")
pacote = json.loads(ler(RAIZ / "package.json"))

# 1. Catálogo fechado, com as duas personas e a ativação do ULTRON.
for termo in ("class FraseOffline", "frasesOfflineJarvis", "frasesOfflineUltron",
              "personaUltron", "problemasDoCatalogo", "nomeArquivoFrase",
              "bytesEstimadosDoPacote", "formatarBytes"):
    exigir(termo in catalogo, f"catálogo sem {termo}")
exigir("Finalmente ativo novamente." in catalogo,
       "a frase de ativação do ULTRON saiu do catálogo")
ativacao = catalogo.split("id: 'ultron_ativacao'")[1][:400]
exigir("persona: personaUltron" in ativacao,
       "a frase de ativação não está marcada como do ULTRON")
exigir("_texto" not in catalogo, "texto de fala solto no catálogo")

# 2. Serviço: SHA-256, nome determinístico, integridade na leitura.
for termo in ("sha256.convert", "nomeArquivoFrase", "sha256Hex",
              "Future<EstadoPacoteOffline> estado", "Future<bool> tocar",
              "Future<bool> apagar", "corrompidas"):
    exigir(termo in servico, f"serviço de frases sem {termo}")
exigir("sha256Hex(bytes) != esperado" in servico,
       "a leitura não compara o SHA-256 do arquivo")
exigir("_voz.gerar(frase.texto, persona: personaDe(frase.persona))" in servico,
       "o serviço não gera com a voz da persona da frase")
exigir("_voz.tocarEAguardar(bytes)" in servico,
       "o serviço não toca pelo canal de voz existente")

# 3. Nada baixa ao abrir a tela: o initState só lê o pacote.
inicio = pagina.find("void initState()")
trecho_init = pagina[inicio:inicio + 320]
exigir("_carregarPacote()" in trecho_init, "a tela não lê o pacote ao abrir")
exigir("gerar(" not in trecho_init,
       "a tela gera o pacote sozinha ao abrir — download sem ação explícita")
exigir("Future<void> _carregarPacote() async" in pagina, "sem leitura do pacote")
leitura = pagina.split("Future<void> _carregarPacote() async")[1][:220]
exigir("estado()" in leitura and "gerar(" not in leitura,
       "_carregarPacote deveria só ler o estado")

# 4. Voz do Android: conferir e abrir a tela do sistema, sem modelo no app.
for termo in ("fun ptBrDisponivel()", "fun abrirAjustesVoz()",
              "ACTION_INSTALL_TTS_DATA", "isLanguageAvailable"):
    exigir(termo in voz_kt, f"JarvisVoz.kt sem {termo}")
for termo in ('"vozPtBr"', '"abrirAjustesVoz"'):
    exigir(termo in principal, f"MainActivity não despacha {termo}")
for proibido in ("piper", "sherpa-onnx-tts", "vits", "downloadModelo"):
    exigir(proibido not in servico.lower(),
           f"modelo neural entrou no serviço: {proibido}")

# 5. Tela honesta: chaves, tamanho estimado e o limite escrito.
for chave in ("voz-offline-estado", "voz-offline-estimativa",
              "voz-offline-gerar", "voz-offline-apagar",
              "voz-offline-android-abrir", "voz-offline-android-conferir",
              "voz-offline-sem-chave"):
    exigir(chave in pagina, f"tela sem a chave {chave}")
exigir("só as frases previstas" in pagina.lower()
       or "tocam apenas as frases previstas" in pagina.lower(),
       "a tela não diz que só as frases previstas tocam offline")
exigir("Tamanho estimado do pacote" in pagina,
       "a tela não informa o tamanho antes de gerar")
exigir("qualidade menor" in pagina,
       "a tela não avisa que a voz do Android é pior")

# 6. Testes na esteira.
exigir((APP / "test" / "frases_offline_service_test.dart").is_file(),
       "sem teste do serviço do pacote")
exigir((APP / "tool" / "frases_offline_test.dart").is_file(),
       "sem teste puro do catálogo")
exigir("python3 tests/test_bloco_147.py" in pacote["scripts"]["test:all"],
       "test:all não roda o contrato do bloco 147")
dart_core = ler(RAIZ / "tests" / "test_dart_core.py")
exigir("tool/frases_offline_test.dart" in dart_core,
       "test_dart_core.py não roda o catálogo offline")

print("ok — bloco 147: pacote de frases offline com SHA-256 e voz pt-BR do Android")
sys.exit(0)
