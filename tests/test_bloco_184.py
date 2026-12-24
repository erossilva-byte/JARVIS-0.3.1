#!/usr/bin/env python3
"""Contrato do Bloco 184 — o ULTRON evita o motor do Google no aparelho.

Fase 3 + Fase 5 do roteiro: a persona em vigor vale também na hora de escolher
o motor de síntese. No ULTRON, o Google é trocado por outro motor instalado; ao
voltar ao JARVIS, o motor preferido volta. Se a troca de persona acontece no
app ou pela pílula, o Android reavalia o motor na hora.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]
APP = RAIZ / "flutter_app"
LIB = APP / "lib"
ANDROID = APP / "android"

falhas: list[str] = []
verificacoes = 0


def exigir(condicao: bool, motivo: str) -> None:
    global verificacoes
    verificacoes += 1
    if not condicao:
        falhas.append(motivo)


def ler(caminho: Path) -> str:
    if not caminho.is_file():
        falhas.append(f"arquivo ausente: {caminho.relative_to(RAIZ)}")
        return ""
    return caminho.read_text(encoding="utf-8")


def contrato_do_nucleo() -> None:
    nucleo = ler(LIB / "core" / "motor_de_voz.dart")
    if nucleo:
        exigir(
            "if (escolha.google && (ultron || !escolha.doPreferido)) {"
            in nucleo,
            "core/motor_de_voz.dart não avisa o Google preferido no ULTRON",
        )
        for marca in ('if (escolha.google && !escolha.doPreferido) {',):
            exigir(marca not in nucleo,
                   "o aviso do Google ainda ignora o modo ULTRON")


def contrato_do_android() -> None:
    motor = ler(ANDROID / "JarvisMotorDeVoz.kt")
    if motor:
        for marca in (
            'PREFS_FLUTTER = "FlutterSharedPreferences"',
            'CHAVE_PERSONA = "flutter.jarvis.persona.modo"',
            "fun persona(context: Context): String",
            "fun ehUltron(context: Context): Boolean",
            "Settings.Secure.TTS_DEFAULT_SYNTH",
            "fun escolher(context: Context): String",
            "fun padraoDoSistema(context: Context): String",
            "if (ehUltron(context) && ehGoogle(escolhido)) {",
            "pacotes.firstOrNull { !ehGoogle(it) }",
        ):
            exigir(marca in motor, f"JarvisMotorDeVoz.kt sem «{marca}»")

    voz = ler(ANDROID / "JarvisVoz.kt")
    if voz:
        for marca in (
            'private var motorEscolhido = ""',
            "motorEscolhido = JarvisMotorDeVoz.escolher(appContext)",
            "reabrirMotor(JarvisMotorDeVoz.escolher(appContext))",
            "fun aplicarPersona(): Boolean",
            "if (pedido == motorEscolhido) return false",
            "private fun reabrirMotor(pacote: String)",
            '"O motor escolhido não iniciou; usei o padrão do aparelho."',
            '"motorEscolhido" to motorEscolhido,',
            '"modoUltron" to JarvisMotorDeVoz.ehUltron(appContext),',
        ):
            exigir(marca in voz, f"JarvisVoz.kt sem «{marca}»")

        # O status antigo continua intacto.
        for marca in ('"available" to (tts != null),', '"ready" to pronto,',
                      '"engine" to motorEmUso,', '"timbre" to JarvisTimbre.id(appContext),',
                      '"motorPreferido" to motorPreferido,',
                      '"motorEmUso" to motorEmUso,'):
            exigir(marca in voz, f"JarvisVoz.status perdeu «{marca}»")

        # Reabrir o motor não pode usar o pacote antigo por engano.
        exigir("TextToSpeech(appContext, this, pacote.ifBlank { null })" in voz,
               "reabrirMotor não passa o pacote escolhido ao TextToSpeech")

    atividade = ler(ANDROID / "MainActivity.kt")
    if atividade:
        for marca in (
            '"aplicarPersona" -> result.success(voz?.aplicarPersona() == true)',
        ):
            exigir(marca in atividade, f"MainActivity.kt sem «{marca}»")

    preparador = ler(APP / "tool" / "prepare_android_sistema.py")
    if preparador:
        faltando = [a.name for a in sorted(ANDROID.glob("*.kt"))
                    if f'ANDROID / "{a.name}"' not in preparador]
        exigir(not faltando,
               "prepare_android_sistema.py não copia: " + ", ".join(faltando))


def contrato_do_flutter() -> None:
    ponte = ler(LIB / "services" / "voz_jarvis.dart")
    if ponte:
        for marca in (
            "Future<bool> aplicarPersona() async {",
            "channel.invokeMethod<bool>('aplicarPersona')",
        ):
            exigir(marca in ponte, f"voz_jarvis.dart sem «{marca}»")

    persona = ler(LIB / "services" / "persona_service.dart")
    if persona:
        for marca in (
            "await const VozJarvis().aplicarPersona();",
            "await prefs.setString(chavePersonaAtiva, persona.name);",
        ):
            exigir(marca in persona, f"persona_service.dart sem «{marca}»")
        exigir(
            persona.find("await prefs.setString(chavePersonaAtiva, persona.name);")
            < persona.find("await const VozJarvis().aplicarPersona();"),
            "persona_service.dart reavalia o motor antes de gravar a persona",
        )

    pilula = ler(LIB / "services" / "pilula_service.dart")
    if pilula:
        for marca in (
            "import 'voz_jarvis.dart';",
            "await const VozJarvis().aplicarPersona();",
            "PersonaAtiva.definir(escolhida);",
        ):
            exigir(marca in pilula, f"pilula_service.dart sem «{marca}»")
        exigir(
            pilula.find("PersonaAtiva.definir(escolhida);")
            < pilula.find("await const VozJarvis().aplicarPersona();"),
            "pilula_service.dart reavalia o motor antes de aplicar a persona",
        )

    tela = ler(LIB / "services" / "timbre_page.dart")
    if tela:
        for marca in (
            "import '../core/persona.dart';",
            "bool get _ultron => PersonaAtiva.atual == Persona.ultron;",
            "evitarGoogle: _ultron,",
            "avisoDoMotor(_escolhaDoMotor, ultron: _ultron),",
            "ValueKey('motor-ultron')",
            "'Modo ULTRON em vigor: o motor do Google é evitado '",
        ):
            exigir(marca in tela, f"timbre_page.dart sem «{marca}»")


def contrato_dos_testes() -> None:
    puro = ler(APP / "tool" / "motor_de_voz_test.dart")
    if puro:
        for termo in (
            "no ULTRON, Google preferido que sobrou ainda gera aviso",
            "fora do ULTRON, Google escolhido de propósito continua sem aviso",
            "no ULTRON, o Google preferido é trocado pelo outro instalado",
            "no ULTRON sem preferido, evita o Google e pega o primeiro não-Google",
            "a troca no ULTRON marca evitouGoogle",
        ):
            exigir(termo in puro, f"motor_de_voz_test.dart sem «{termo}»")

    widget = ler(APP / "test" / "timbre_page_test.dart")
    if widget:
        for termo in (
            "ULTRON evita o Google e mostra o aviso do modo",
            "PersonaAtiva.definir(Persona.ultron)",
            "motor-ultron",
            "Modo ULTRON em vigor",
        ):
            exigir(termo in widget, f"timbre_page_test.dart sem «{termo}»")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_184.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 184", "escolher(context", "aplicarPersona", "modoUltron"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = ler(RAIZ / "docs" / "relatorios" /
                    "2026-12-15_184-ultron-evita-motor-google.md")
    if relatorio:
        for termo in ("Fase 3", "Fase 5", "Google", "ULTRON", "Limites",
                      "TTS_DEFAULT_SYNTH"):
            exigir(termo in relatorio, f"relatório 184 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.13.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_do_android()
    contrato_do_flutter()
    contrato_dos_testes()
    contrato_da_documentacao()
    if falhas:
        for falha in falhas:
            print(f"FALHA: {falha}")
        print(f"\nBloco 184: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 184 — o ULTRON evita o motor do Google, a troca de persona "
          "reavalia o motor e o aviso não some no modo ULTRON.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
