"""Contrato do bloco 152 — MODO ULTRON no menu do núcleo flutuante.

O que este contrato prende, sem aparelho:

1. o menu do núcleo (Kotlin) tem as duas entradas, e cada uma mostra o que o
   toque faz: "MODO ULTRON" no JARVIS, "VOLTAR AO JARVIS" no ULTRON;
2. a troca grava a MESMA preferência que a gaveta do app (`jarvis.persona.ativa`
   em `FlutterSharedPreferences`, chave `flutter.jarvis.persona.ativa`), sem
   criar chave nova, preferência nova ou duplicar segredo;
3. a gravação é síncrona (`commit()`), porque o app pode reabrir na sequência,
   e o retorno é conferido — gravação recusada não é anunciada como sucesso;
4. o desenho relê a persona na hora (`recarregarTema()`), sem esperar o ciclo de
   1 s nem reiniciar o núcleo;
5. o lado Flutter relê a preferência quando o app volta ao primeiro plano
   (`PersonaAtual.recarregar()` + `didChangeAppLifecycleState`), porque quem
   trocou foi o menu do núcleo, por fora do Flutter;
6. documentação e esteira: o documento da persona e o CHANGELOG falam do menu,
   e o contrato roda no `test:all`.
"""
from __future__ import annotations

import json
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"
ANDROID = APP / "android"
LIB = APP / "lib"


def ler(caminho: Path) -> str:
    return caminho.read_text(encoding="utf-8")


def exigir(condicao: object, mensagem: str) -> None:
    if not condicao:
        raise SystemExit("FALHOU: " + mensagem)


kt_nucleo = ler(ANDROID / "JarvisNucleo.kt")
kt_tema = ler(ANDROID / "JarvisTema.kt")
gaveta = ler(LIB / "drawer.dart")
loja = ler(LIB / "services" / "persona_store.dart")
casa = ler(LIB / "home_screen.dart")
pacote = json.loads(ler(RAIZ / "package.json"))

# 1. As duas entradas, com o rótulo certo para cada persona.
for rotulo in ('"MODO ULTRON"', '"VOLTAR AO JARVIS"'):
    exigir(rotulo in kt_nucleo, f"o menu do núcleo não tem {rotulo}")
exigir('if (JarvisTema.ehUltron(base)) "VOLTAR AO JARVIS" else "MODO ULTRON"'
       in kt_nucleo,
       "o rótulo do menu não segue a persona ativa")
exigir("alternarPersona()" in kt_nucleo, "o item do menu não chama a troca")
# A entrada tem que estar no menu do núcleo, não só existir no arquivo.
inicio = kt_nucleo.index("private fun abrirMenu()")
fim = kt_nucleo.index("private fun aplicarPosicaoMenu()")
menu = kt_nucleo[inicio:fim]
exigir("MODO ULTRON" in menu and "alternarPersona()" in menu,
       "a troca de persona saiu do menu do núcleo")

# 2. Mesma preferência da gaveta: uma chave, uma preferência, nenhuma cópia.
exigir('PREFS_FLUTTER = "FlutterSharedPreferences"' in kt_tema
       and 'CHAVE_PERSONA = "flutter.jarvis.persona.ativa"' in kt_tema,
       "o Kotlin deixou de ler a preferência do Flutter")
exigir('static const chave = \'jarvis.persona.ativa\'' in loja,
       "a chave da persona no Dart mudou sem o Kotlin acompanhar")
exigir(kt_nucleo.count("persona.ativa") == 0,
       "o núcleo inventou uma segunda chave de persona")
exigir("getSharedPreferences" not in kt_nucleo,
       "o núcleo abriu preferências por conta própria em vez de JarvisTema")
exigir('fun definirPersona(contexto: Context, persona: String): Boolean'
       in kt_tema,
       "falta o ponto único que grava a persona no lado Android")
exigir("definirPersona(base, nova)" in kt_nucleo,
       "o menu do núcleo não usa o ponto único de gravação")
exigir("commit()" in kt_tema, "a gravação não é síncrona (apply pode atrasar)")
exigir("JarvisTema.ULTRON" in kt_nucleo and "JarvisTema.JARVIS" in kt_nucleo,
       "o menu não usa os nomes de persona do tema")

# 3. Gravação recusada não é anunciada como sucesso.
exigir("val gravou = JarvisTema.definirPersona(base, nova)" in kt_nucleo,
       "o menu não confere se a escolha foi gravada")
exigir("!gravou ->" in kt_nucleo,
       "o menu anuncia a troca mesmo quando o aparelho não grava")
exigir("Toast" in kt_nucleo and "import android.widget.Toast" in kt_nucleo,
       "a troca não avisa nada na tela")

# 4. O desenho relê a persona na hora, sem reiniciar o núcleo.
exigir("vista?.recarregarTema()" in kt_nucleo,
       "o núcleo não relê a persona depois da troca")
exigir("fun recarregarTema()" in kt_nucleo
       and "ultimoTemaMs = 0L" in kt_nucleo,
       "a releitura imediata do tema sumiu")
exigir("JarvisTema.ehUltron(context)" in kt_nucleo,
       "o desenho deixou de ler a persona do tema")

# 5. O app relê ao voltar ao primeiro plano (quem trocou foi o núcleo).
exigir("static Future<void> recarregar()" in loja,
       "PersonaAtual não relê a preferência")
exigir("_prefs.reload()" in loja,
       "a releitura não descarta o cache do plugin")
exigir("WidgetsBindingObserver" in casa
       and "didChangeAppLifecycleState(AppLifecycleState estado)" in casa,
       "o app não observa o retorno ao primeiro plano")
exigir("PersonaAtual.recarregar()" in casa,
       "o app não relê a persona ao voltar do segundo plano")
exigir("WidgetsBinding.instance.addObserver(this)" in casa
       and "WidgetsBinding.instance.removeObserver(this)" in casa,
       "o observador de ciclo de vida não é registrado/removido")

# O teste Flutter cobre a releitura, e a gaveta continua sendo o outro caminho.
teste = ler(APP / "test" / "persona_test.dart")
exigir("PersonaAtual.recarregar()" in teste and "ultron" in teste,
       "o teste não cobre a persona gravada por fora do Flutter")
exigir("gaveta-ultron" in gaveta and "onUltron" in gaveta,
       "a gaveta do app perdeu a entrada do ULTRON")

# 6. Documentação e esteira.
persona_doc = (RAIZ / "docs" / "PERSONA-2.3.0.md").read_text(encoding="utf-8")
exigir("núcleo flutuante" in persona_doc.lower(),
       "o documento da persona não fala do menu do núcleo")
for rotulo in ("MODO ULTRON", "VOLTAR AO JARVIS"):
    exigir(rotulo in persona_doc, f"o documento não cita {rotulo}")
changelog = ler(RAIZ / "CHANGELOG.md")
exigir("núcleo flutuante" in changelog.lower(),
       "o CHANGELOG não registra a troca pelo núcleo flutuante")
exigir("python3 tests/test_bloco_152.py" in pacote["scripts"]["test:all"],
       "test:all não roda o contrato do bloco 152")

print("ok — bloco 152: MODO ULTRON no menu do núcleo, na mesma preferência")
raise SystemExit(0)
