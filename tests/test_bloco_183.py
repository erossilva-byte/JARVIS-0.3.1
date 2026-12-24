#!/usr/bin/env python3
"""Contrato do bloco 183 — motor de voz preferido e aviso honesto do motor.

O roteiro (Fase 3) pede: “Troca de motor no aparelho: escolher explicitamente a
voz pt-BR e nunca cair no motor do Google sem avisar (o ULTRON proíbe Google
por padrão; o JARVIS pode oferecer ‘motor preferido’ nas Ajustes).”

O contrato prende:

1. o núcleo puro reconhece o motor do Google, lê a lista do Android, escolhe o
   motor (preferido → em uso → não-Google → primeiro) e evita o Google no
   ULTRON quando há outro instalado;
2. o núcleo avisa quando o motor é do Google sem escolha do usuário, quando o
   preferido não está instalado e quando o motor em uso não tem pt-BR;
3. a ponte Dart expõe o motor de voz e a troca de motor;
4. o Android guarda a preferência, lista os motores instalados, troca o
   `TextToSpeech` e volta ao padrão com aviso quando o preferido não inicia;
5. a tela de timbre mostra o motor, o aviso e as opções;
6. o preparador do APK copia todos os `.kt` de `flutter_app/android` (os blocos
   166, 180, 181 e este ficaram sem cópia antes);
7. testes, contrato, relatório, inventário e registros existem.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"
LIB = APP / "lib"
ANDROID = APP / "android"

falhas: list[str] = []


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        falhas.append(mensagem)


def ler(caminho: Path) -> str:
    if not caminho.is_file():
        falhas.append(f"{caminho.relative_to(RAIZ)} não encontrado")
        return ""
    return caminho.read_text(encoding="utf-8")


def contrato_do_nucleo() -> None:
    nucleo = ler(LIB / "core" / "motor_de_voz.dart")
    if not nucleo:
        return
    for marca in (
        "const motorDoGoogle = 'com.google.android.tts';",
        "bool motorEhGoogle(String pacote, String rotulo)",
        "class MotorDeVoz",
        "static MotorDeVoz? deMapa(Object? bruto)",
        "static List<MotorDeVoz> listaDeMapas(Object? bruto)",
        "class EscolhaDeMotor",
        "EscolhaDeMotor escolherMotor({",
        "bool evitarGoogle = false,",
        "String avisoDoMotor(EscolhaDeMotor escolha, {bool ultron = false})",
        "String resumoDoMotor(EscolhaDeMotor escolha)",
        "O JARVIS está falando pelo motor do Google; escolha outro motor ",
        "o ULTRON vai falar pelo ",
        "não está instalado neste aparelho; ",
        "não tem voz em português do Brasil; ",
        "evitouGoogle: evitou,",
        "doPreferido: pedido != null && escolhido.pacote == pedido.pacote,",
    ):
        exigir(marca in nucleo, f"core/motor_de_voz.dart sem «{marca}»")

    for proibido in ("MethodChannel", "package:flutter/", "http"):
        exigir(proibido not in nucleo,
               f"o núcleo do motor não pode usar «{proibido}»")


def contrato_do_servico_e_da_tela() -> None:
    ponte = ler(LIB / "services" / "voz_jarvis.dart")
    if ponte:
        for marca in (
            "import '../core/motor_de_voz.dart';",
            "class MotorIndisponivel implements Exception",
            "Future<String> definirMotor(String pacote)",
            "'definirMotor', {'pacote': pacote.trim()}",
            "MotorDeVoz.listaDeMapas(dados['motores'])",
            "(dados['motorPreferido'] ?? '').toString()",
            "(dados['motorEmUso'] ?? dados['engine'] ?? '').toString()",
            "(dados['avisoMotor'] ?? '').toString()",
        ):
            exigir(marca in ponte, f"voz_jarvis.dart sem «{marca}»")

    tela = ler(LIB / "services" / "timbre_page.dart")
    if tela:
        for marca in (
            "import '../core/motor_de_voz.dart';",
            "final motor = await voz.motorDeVoz();",
            "escolherMotor(",
            "avisoDoMotor(_escolhaDoMotor, ultron: _ultron)",
            "await voz.definirMotor(pacote);",
            "on MotorIndisponivel catch (falha)",
            "titulo: 'MOTOR DE VOZ',",
            "ValueKey('motor-resumo')",
            "ValueKey('motor-aviso')",
            "ValueKey('motor-opcao-padrao')",
            "ValueKey('motor-opcao-${motor.pacote}')",
        ):
            exigir(marca in tela, f"timbre_page.dart sem «{marca}»")


def contrato_do_android() -> None:
    motor = ler(ANDROID / "JarvisMotorDeVoz.kt")
    if motor:
        for marca in (
            "object JarvisMotorDeVoz",
            'const val PREFS = "jarvis_voz"',
            'private const val CHAVE = "motor"',
            'const val GOOGLE = "com.google.android.tts"',
            "fun preferido(context: Context): String",
            "fun definir(context: Context, pacote: String?): String",
            "fun ehGoogle(pacote: String): Boolean",
            "INTENT_ACTION_TTS_SERVICE",
            "queryIntentServices(intent, 0)",
            "fun instalados(",
            'item["portugues"] = portuguesEmUso',
        ):
            exigir(marca in motor, f"JarvisMotorDeVoz.kt sem «{marca}»")

    voz = ler(ANDROID / "JarvisVoz.kt")
    if voz:
        for marca in (
            "motorPreferido = JarvisMotorDeVoz.preferido(appContext)",
            "motorEscolhido = JarvisMotorDeVoz.escolher(appContext)",
            "TextToSpeech(appContext, this, motorEscolhido.ifBlank { null })",
            "if (motorEscolhido.isNotBlank() && !tentandoPadrao) {",
            "avisoMotor = if (motorPreferido.isNotBlank()) {",
            "\"O motor preferido não iniciou; usei o padrão do aparelho.\"",
            "motorEmUso = motorEscolhido.ifBlank {",
            "temPortugues = disponivel >= TextToSpeech.LANG_AVAILABLE",
            "fun definirMotor(pacote: String): Boolean",
            "JarvisMotorDeVoz.definir(appContext, pacote)",
            "TextToSpeech(appContext, this, pacote.ifBlank { null })",
            '"motorPreferido" to motorPreferido,',
            '"motorEmUso" to motorEmUso,',
            '"motorGoogle" to JarvisMotorDeVoz.ehGoogle(motorEmUso),',
            '"temPortugues" to temPortugues,',
            '"avisoMotor" to avisoMotor,',
            '"motores" to JarvisMotorDeVoz.instalados(appContext, motorEmUso, temPortugues),',
        ):
            exigir(marca in voz, f"JarvisVoz.kt sem «{marca}»")

        # O aviso volta ao padrão antes de dar erro: não fica mudo sem motivo.
        fallback = voz.find("\"O motor preferido não iniciou; usei o padrão do aparelho.\"")
        erro = voz.find("erro = \"A síntese de voz do Android não iniciou.\"")
        exigir(0 <= fallback < erro,
               "o fallback do motor preferido precisa vir antes do erro de síntese")

        # O status continua com as chaves antigas.
        for marca in ('"available" to (tts != null),', '"ready" to pronto,',
                      '"engine" to motorEmUso,', '"timbre" to JarvisTimbre.id(appContext),',
                      '"foco" to JarvisFocoAudio.estado(),'):
            exigir(marca in voz, f"JarvisVoz.status perdeu «{marca}»")

    atividade = ler(ANDROID / "MainActivity.kt")
    if atividade:
        for marca in (
            '"definirMotor" -> {',
            'call.argument<String>("pacote")',
            "voz?.definirMotor(pacote)",
            'result.success(mapOf("pacote" to pacote))',
        ):
            exigir(marca in atividade, f"MainActivity.kt sem «{marca}»")


def contrato_do_preparador() -> None:
    preparador = ler(APP / "tool" / "prepare_android_sistema.py")
    if not preparador:
        return
    faltando = []
    for arquivo in sorted(ANDROID.glob("*.kt")):
        if f'ANDROID / "{arquivo.name}"' not in preparador:
            faltando.append(arquivo.name)
    exigir(not faltando,
           "prepare_android_sistema.py não copia: " + ", ".join(faltando))

    # A cópia antiga continua explícita para não quebrar contratos anteriores.
    exigir(preparador.count("JarvisFocoAudio.kt") >= 2,
           "prepare_android_sistema.py perdeu a cópia de JarvisFocoAudio.kt")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "motor_de_voz_test.dart"
    exigir(puro.is_file(), "tool/motor_de_voz_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("motorEhGoogle", "escolherMotor", "avisoDoMotor",
                      "resumoDoMotor", "evitarGoogle", "evitouGoogle",
                      "preferidoAusente", "Speech Services by Google",
                      "português do Brasil", "evita por padrão"):
            exigir(termo in texto, f"motor_de_voz_test.dart sem «{termo}»")

    widget = ler(APP / "test" / "timbre_page_test.dart")
    if widget:
        for termo in ("motor do Google avisa e lista os motores instalados",
                      "escolher um motor grava a preferência e recarrega",
                      "motor-opcao-com.svox.pico", "motor-aviso",
                      "'definirMotor'"):
            exigir(termo in widget,
                   f"timbre_page_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/motor_de_voz_test.dart" in nucleo,
           "o teste do motor não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_183.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 183", "motor_de_voz", "Fase 3"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-15_183-motor-de-voz-preferido.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("Fase 3", "Google", "ULTRON", "Limites",
                      "prepare_android_sistema"):
            exigir(termo in texto, f"relatório 183 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.15.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_do_servico_e_da_tela()
    contrato_do_android()
    contrato_do_preparador()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 183: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 183 — o motor de voz preferido é escolhido, o Google é "
          "evitado no ULTRON e todo motor em uso tem aviso honesto.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
