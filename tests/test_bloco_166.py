#!/usr/bin/env python3
"""Contrato do bloco 166 — Fase 7: roteador de entrada de áudio.

O que este contrato prende:

1. a escolha do microfone é regra de núcleo: automático (acessório antes do
   aparelho), escolha explícita que só vale se a entrada existe, leitura sem
   repetição e resumo (`core/entrada_audio.dart`);
2. o Android lê as entradas de captura e grava a escolha nas preferências do
   Flutter (`android/JarvisEntradaAudio.kt`);
3. o detector aplica a escolha com `setPreferredDevice` e, sem o dispositivo,
   continua no microfone padrão (`JarvisKwsEngine.java`,
   `KwsForegroundService.kt`);
4. a tela de ativação mostra o cartão com automático e as entradas presentes
   (`services/entrada_audio_card.dart`, `kws_settings_page.dart`);
5. os testes existem, estão registrados, e este contrato roda em
   `npm run test:all`.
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
    nucleo = ler(LIB / "core" / "entrada_audio.dart")
    if not nucleo:
        return

    for marca in (
        "enum EntradaDeAudio",
        "aparelho,",
        "fone,",
        "bluetooth,",
        "class EntradaDisponivel",
        "static EntradaDisponivel? deMapa(",
        "class RoteadorDeEntrada",
        "static const String automatico = 'auto'",
        "static const List<EntradaDeAudio> ordemAutomatica",
        "EntradaDeAudio.bluetooth,",
        "EntradaDeAudio.fone,",
        "EntradaDeAudio.aparelho,",
        "static String rotulo(EntradaDeAudio entrada)",
        "static EntradaDeAudio? porNome(",
        "static bool ehAutomatica(",
        "static List<EntradaDisponivel> lerDispositivos(",
        "static EntradaDeAudio? resolver({",
        "static bool escolhaDisponivel({",
        "static String resumo({",
        "static List<EntradaDeAudio> opcoes(",
    ):
        exigir(marca in nucleo, f"core/entrada_audio.dart sem «{marca}»")

    # A escolha explícita só vale com a entrada presente.
    exigir("if (escolhida != null && tipos.contains(escolhida)) return escolhida;"
           in nucleo,
           "o núcleo precisa exigir a entrada presente para a escolha valer")
    exigir("if (disponiveis.isEmpty) return null;" in nucleo,
           "sem entrada na lista, o núcleo devolve nulo")


def contrato_do_android() -> None:
    nativo = ler(ANDROID / "JarvisEntradaAudio.kt")
    if nativo:
        for marca in (
            "object JarvisEntradaAudio",
            'private const val PREFS = "FlutterSharedPreferences"',
            'flutter.jarvis.entrada.audio',
            "fun preferencia(contexto: Context): String",
            "fun definirPreferencia(contexto: Context, valor: String): String",
            "AudioManager.GET_DEVICES_INPUTS",
            "AudioDeviceInfo.TYPE_BUILTIN_MIC",
            "AudioDeviceInfo.TYPE_WIRED_HEADSET",
            "AudioDeviceInfo.TYPE_BLUETOOTH_SCO",
            "fun disponiveis(contexto: Context)",
            "fun estado(contexto: Context)",
        ):
            exigir(marca in nativo,
                   f"JarvisEntradaAudio.kt sem «{marca}»")

    motor = ler(RAIZ / "JarvisKwsEngine.java")
    if motor:
        for marca in (
            "private static volatile String entradaPreferida",
            "static void preferirEntrada(String valor)",
            "private void aplicarEntradaPreferida(AudioRecord audio)",
            "audio.setPreferredDevice(info)",
            "aplicarEntradaPreferida(audio);",
        ):
            exigir(marca in motor, f"JarvisKwsEngine.java sem «{marca}»")

    servico = ler(ANDROID / "KwsForegroundService.kt")
    if servico:
        exigir(
            "JarvisKwsEngine.preferirEntrada(JarvisEntradaAudio.preferencia(applicationContext))"
            in servico,
            "o serviço não passa a escolha para o detector")

    atividade = ler(ANDROID / "MainActivity.kt")
    if atividade:
        for marca in (
            '"entradaAudio" -> result.success(JarvisEntradaAudio.estado(this))',
            '"escolherEntrada" -> {',
            "JarvisEntradaAudio.definirPreferencia(this, tipo)",
        ):
            exigir(marca in atividade, f"MainActivity.kt sem «{marca}»")


def contrato_da_ponte() -> None:
    ponte = ler(LIB / "services" / "entrada_audio_service.dart")
    if ponte:
        for marca in (
            "class MapaEntradaAudio",
            "EntradaDeAudio? get emUso",
            "abstract interface class EntradaAudioGateway",
            "class EntradaAudioService implements EntradaAudioGateway",
            "MethodChannel('com.jarvis.nova/kws')",
            "'entradaAudio'",
            "'escolherEntrada'",
            "on MissingPluginException",
        ):
            exigir(marca in ponte,
                   f"entrada_audio_service.dart sem «{marca}»")


def contrato_da_tela() -> None:
    cartao = ler(LIB / "services" / "entrada_audio_card.dart")
    if cartao:
        for marca in (
            "class EntradaAudioCard",
            "ValueKey('entrada-audio-card')",
            "ValueKey('entrada-audio-auto')",
            "ValueKey('entrada-audio-${entrada.name}')",
            "ValueKey('entrada-audio-resumo')",
            "ValueKey('entrada-audio-vazio')",
            "ValueKey('entrada-audio-aviso')",
            "RoteadorDeEntrada.resumo(",
            "RoteadorDeEntrada.opcoes(",
        ):
            exigir(marca in cartao,
                   f"entrada_audio_card.dart sem «{marca}»")

    pagina = ler(LIB / "services" / "kws_settings_page.dart")
    if pagina:
        for marca in (
            "import 'entrada_audio_card.dart';",
            "const EntradaAudioCard(),",
        ):
            exigir(marca in pagina, f"kws_settings_page.dart sem «{marca}»")

    testes = APP / "test" / "entrada_audio_card_test.dart"
    if testes.is_file():
        texto = testes.read_text(encoding="utf-8")
        for termo in ("entrada-audio-auto", "entrada-audio-fone",
                      "entrada-audio-aparelho", "entrada-audio-vazio",
                      "entrada-audio-aviso"):
            exigir(termo in texto,
                   f"entrada_audio_card_test.dart sem «{termo}»")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "entrada_audio_test.dart"
    exigir(puro.is_file(), "tool/entrada_audio_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("resolver", "ordemAutomatica", "lerDispositivos",
                      "escolhaDisponivel", "opcoes", "ehAutomatica", "deMapa"):
            exigir(termo in texto,
                   f"entrada_audio_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/entrada_audio_test.dart" in nucleo,
           "o teste da entrada de áudio não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_166.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 166", "Roteador de entrada de áudio",
                      "EntradaDisponivel", "EntradaAudioCard",
                      "jarvis.entrada.audio"):
            exigir(termo in inventario,
                   f"o inventário de funções não registra «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-10_166-entrada-de-audio.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("automático", "Bluetooth", "setPreferredDevice",
                      "Limites"):
            exigir(termo in texto, f"relatório 166 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.13.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_do_android()
    contrato_da_ponte()
    contrato_da_tela()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 166: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 166 — a entrada de áudio é escolhida na tela, aplicada no "
          "detector e, sem o acessório, volta ao microfone padrão.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
