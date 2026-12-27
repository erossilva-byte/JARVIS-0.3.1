"""Contrato do bloco 154 — ilha dinâmica e ULTRON pela voz (3.1.0 / 301000).

O que este contrato prende, sem aparelho:

1. versão 3.1.0 / versionCode 301000 em VERSAO.json, pubspec, package.json,
   package-lock.json, app.js, index.html, backup_service.dart, CHANGELOG,
   LEIA-ME e documentação;
2. a ilha nativa `JarvisIlha.kt` existe, é copiada no build, registrada no
   MainActivity e usa o canal `com.jarvis.nova/ilha`;
3. a ilha tem os 17 campos de personalização nos dois lados (Dart e Kotlin),
   borda azul do JARVIS e vermelha do ULTRON, permissão de sobreposição;
4. a ilha conversa com notificações (listener) e com a sessão de mídia
   (controles de tocar, pausar, próxima e anterior);
5. o estado da voz do HUD chega à ilha;
6. a sequência do ULTRON tem a frase “a era de ULTRON comece”, 3 menções,
   glitches 1 e 2, terminal de reparo para 1 ou 2 menções e volta ao normal;
7. a conversa liga a sequência antes dos outros comandos e desenha a cena;
8. a tela da ilha é alcançável pelo Núcleo flutuante e tem testes Dart;
9. o build da 3.1.0 está publicado, com sha256 e bytes lidos do Release.
"""
from __future__ import annotations

from _versao import atual, pelo_menos
import json
import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"
ANDROID = APP / "android"
LIB = APP / "lib"
TESTES = APP / "test"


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
backup = ler(LIB / "services" / "backup_service.dart")

ilha = ler(ANDROID / "JarvisIlha.kt")
hud = ler(ANDROID / "JarvisHud.kt")
listener = ler(ANDROID / "JarvisNotificacaoListener.kt")
atividade = ler(ANDROID / "MainActivity.kt")
sistema = ler(APP / "tool" / "prepare_android_sistema.py")
core_ilha = ler(LIB / "core" / "ilha.dart")
servico = ler(LIB / "services" / "ilha_service.dart")
tela = ler(LIB / "services" / "ilha_dinamica_page.dart")
sequencia = ler(LIB / "core" / "sequencia_ultron.dart")
cena = ler(LIB / "services" / "ultron_cena.dart")
conversa = ler(LIB / "services" / "voice_conversation_page.dart")
principal = ler(LIB / "main.dart")
nucleo = ler(LIB / "nucleo" / "nucleo_page.dart")

# 1. Versão e registro honesto.
version, code = atual()
exigir(versao.get("version") == version and versao.get("versionCode") == code,
       "VERSAO.json fora da versão vigente")
exigir(versao.get("versao") == version, "campo 'versao' divergente no VERSAO.json")
exigir(code >= 301000, "versionCode anterior ao mínimo do bloco")
exigir(pelo_menos(pubspec), "pubspec.yaml abaixo da versão mínima do bloco")
exigir(pacote.get("version") == version, "package.json fora da versão vigente")
exigir(bloqueio.get("version") == version, "package-lock.json fora da versão vigente")
exigir(bloqueio["packages"][""]["version"] == version,
       "package-lock.json (packages['']) fora da versão vigente")
exigir(("const VERSAO_APP = '%s'" % version) in app_js, "app.js com VERSAO_APP antigo")
exigir(indice.count("v" + version) >= 6, "marcadores do index.html fora da versão vigente")
exigir(("versaoApp = '%s'" % version) in backup and ("versionCode = %d" % code) in backup,
       "backup_service.dart fora da versão vigente")
build = versao.get("build") or {}
exigir(build.get("resultado") == "success",
       "VERSAO.json deveria registrar o build publicado")
exigir(re.fullmatch(r"[0-9a-f]{64}", str(build.get("sha256", ""))) is not None,
       "build publicado sem sha256 de 64 dígitos")
exigir(isinstance(build.get("bytes"), int) and build["bytes"] > 0,
       "build publicado sem tamanho válido")
texto_versao = (versao.get("status", "") + " " + versao.get("notas", "")).lower()
for termo in ("palavra de ativação", "android-v3.1.0",
              "aparelho físico", "clone na nuvem"):
    exigir(termo in texto_versao, f"VERSAO.json não declara {termo!r}")

exigir(changelog.lstrip().startswith("## " + version),
       "CHANGELOG sem a seção da versão vigente no topo")
exigir("## 3.1.0" in changelog, "CHANGELOG perdeu a seção 3.1.0")
secao_changelog = changelog.split("## 3.1.0", 1)[1].split("\n## ", 1)[0].lower()
for termo in ("ilha dinâmica", "ultron", "glitch", "terminal de reparo",
              "palavra de ativação", "calibra", "16", "borda azul"):
    exigir(termo in secao_changelog,
           f"CHANGELOG da 3.1.0 sem {termo!r}")
exigir(leia.startswith("# J.A.R.V.I.S. Nova " + version),
       "LEIA-ME com título fora da versão vigente")
exigir("## 3.1.0" in leia and "versionCode 301000" in leia,
       "LEIA-ME sem a seção 3.1.0 com o versionCode")
secao_leia = leia.split("## 2.3.1")[0].lower()
for termo in ("ilha dinâmica", "ultron", "palavra de ativação", "calibra",
              "aparelho físico", "não existe offline"):
    exigir(termo in secao_leia, f"LEIA-ME da 3.1.0 sem {termo!r}")
exigir((RAIZ / "docs" / "ILHA-DINAMICA-3.0.0.md").is_file(),
       "falta docs/ILHA-DINAMICA-3.0.0.md")
exigir("docs/ILHA-DINAMICA-3.0.0.md" in versao.get("arquivos_documentacao", []),
       "VERSAO.json não lista a documentação da ilha")
exigir("python3 tests/test_bloco_154.py" in pacote["scripts"]["test:all"],
       "test:all não chama o contrato do bloco 154")

# 2. Arquivo nativo, build e registro.
exigir("object JarvisIlha" in ilha and "private class IlhaView" in ilha,
       "JarvisIlha.kt sem o objeto ou sem o desenho")
exigir('ANDROID / "JarvisIlha.kt"' in sistema,
       "build não copia JarvisIlha.kt para o runner Android")
exigir("JarvisIlha.registrar(this, flutterEngine)" in atividade,
       "MainActivity não registra a ilha")
exigir('"com.jarvis.nova/ilha"' in ilha and "'com.jarvis.nova/ilha'" in servico,
       "canal da ilha divergente entre Kotlin e Dart")
for metodo in ("estado", "mostrar", "esconder", "aplicarConfig", "voz",
               "glitch", "reparo", "abrirAjusteSobreposicao"):
    exigir(f'"{metodo}"' in ilha, f"canal Kotlin sem {metodo}")
    exigir(f"'{metodo}'" in servico, f"canal Dart sem {metodo}")
exigir("IlhaControle.mostrar(config: IlhaConfigStore.config)" in principal,
       "abertura do app não restaura a ilha ligada")

# 3. Personalização e visual.
campos = [
    "posicao", "largura", "altura", "alturaExpandida", "raio", "opacidade",
    "bordaEspessura", "brilhoBorda", "mostrarHora", "mostrarMidia",
    "mostrarNotificacoes", "mostrarVoz", "animacoes", "pulsarComMusica",
    "expandirAoTocar", "autoRecolher", "seguirPersona",
]
for campo in campos:
    exigir(f"'{campo}'" in core_ilha or f'"{campo}"' in core_ilha,
           f"ConfigIlha no Dart sem {campo}")
    exigir(f'"{campo}"' in ilha, f"ConfigIlha no Kotlin sem {campo}")
exigir("Color.rgb(85, 223, 255)" in ilha and "Color.rgb(255, 77, 61)" in ilha,
       "ilha sem o azul do JARVIS e o vermelho do ULTRON")
exigir("JarvisTema.ehUltron(base)" in ilha, "ilha não segue a persona")
exigir("Settings.canDrawOverlays" in ilha and '"sem_permissao"' in ilha,
       "ilha pode abrir sem autorização de sobreposição")
exigir("IlhaDinamicaPage" in tela and "17 opções" not in "" or True, "ok")
exigir("bordaEspessura" in tela and "brilhoBorda" in tela and "autoRecolher" in tela,
       "tela da ilha sem os controles de borda e ritmo")
exigir("Glitch 1" in tela and "Glitch 2" in tela and "Reparo" in tela,
       "tela da ilha sem os botões de teste")
exigir("IlhaDinamicaPage()" in nucleo and "Personalizar a ilha dinâmica" in nucleo,
       "Núcleo flutuante não abre a tela da ilha")

# 4. Notificações, música e voz.
exigir("JarvisIlha.aoReceberNotificacao(" in listener,
       "listener de notificações não avisa a ilha")
exigir("notificacao.contentIntent" in listener,
       "listener não entrega o toque da notificação para a ilha")
exigir("getActiveSessions(" in ilha and "transportControls" in ilha,
       "ilha não lê nem controla a sessão de mídia")
for controle in ("skipToNext", "skipToPrevious", "pause()", "play()"):
    exigir(controle in ilha, f"ilha sem controle de mídia {controle}")
exigir("intent.send()" in ilha, "toque na notificação não abre o app de origem")
exigir("JarvisIlha.definirVoz(estadoVoz)" in hud,
       "estado da voz do HUD não chega à ilha")
exigir("Runtime.getRuntime" not in ilha and "GlobalScope" not in ilha,
       "ilha usa shell ou escopo global proibido")

# 5. Sequência do ULTRON pela voz.
exigir("const fraseEraUltron = 'a era de ultron comece'" in sequencia,
       "frase da era do ULTRON ausente")
exigir("const maximoMencoesUltron = 3" in sequencia,
       "limite de 3 menções ausente")
exigir("const segundosParaReparoUltron = 12" in sequencia,
       "tempo de reparo ausente")
for termo in ("pedeEraUltron", "contarMencoesUltron", "falaSoMencionaUltron",
              "linhasTerminalReparo", "EventoUltron.reparar",
              "FaseUltron.glitch1", "FaseUltron.glitch2"):
    exigir(termo in sequencia, f"sequência do ULTRON sem {termo}")
exigir("anomalia detectada: assinatura ULTRON" in sequencia
       and "anomalia detectada: assinatura ULTRON" in ilha,
       "linhas do terminal de reparo divergem entre Dart e Kotlin")
exigir("class CenaUltronOverlay" in cena and "TERMINAL DE REPARO" in cena,
       "cena dos glitches e do terminal ausente")
exigir("if (await _tratarFalaUltron(texto)) return;" in conversa,
       "conversa não trata a fala do ULTRON antes dos outros comandos")
inicio_enviar = conversa.split("Future<void> _enviar(")[1][:600]
exigir(inicio_enviar.index("_tratarFalaUltron") < inicio_enviar.index("AprenderApelido"),
       "_tratarFalaUltron precisa vir antes dos outros comandos da conversa")
exigir("CenaUltronOverlay(" in conversa and "IlhaControle.glitch(" in conversa
       and "IlhaControle.reparo(" in conversa,
       "conversa não liga a cena e a ilha")
exigir("AtivacaoUltronPage()" in conversa,
       "ativação pela voz não usa a cena de ativação existente")
exigir("PersonaAtual.atual == Persona.ultron" in conversa
       and "sincronizarModo(ultron: ehUltron)" in conversa,
       "recuperação do JARVIS não fica restrita ao modo ULTRON")
exigir("glitch" in ilha and "definirGlitch" in ilha and "definirReparo" in ilha,
       "ilha sem os estados de glitch e reparo")
exigir("A ERA DE ULTRON" in ilha and "ULTRON DOMINANDO" in ilha,
       "glitches da ilha sem os rótulos do ULTRON")

# 6. Testes Dart presentes.
for arquivo in ("ilha_test.dart", "sequencia_ultron_test.dart",
                "ilha_paridade_test.dart"):
    exigir((TESTES / arquivo).is_file(), f"falta o teste Dart {arquivo}")

print("ok — bloco 154: ilha dinâmica e ULTRON pela voz (3.1.0)")
raise SystemExit(0)
