#!/usr/bin/env python3
"""Contrato do bloco 150 — Fase 4: a ilha do topo (a pílula do print).

O que este contrato prende, sem aparelho:

1. existe um modelo Dart puro da pílula (`core/ilha.dart`) com hora e data,
   estado de áudio, estado do JARVIS, modo/cor, bateria honesta e progresso da
   música;
2. os quatro botões do pedido existem, na ordem do desenho, com rótulo que diz
   o que o toque faz, e cada um vira a frase que o executor já entende;
3. os gestos do pedido estão decididos em números (toque expande, duplo fala,
   arrasto lateral move, arrasto para cima pausa, deslize pula faixa);
4. a convivência é regra, não improviso: some na tela de bloqueio, some em
   vídeo/jogo da lista, aparece em cinza no modo discrição;
5. existe **um único caminho de desligar** (`parar`), usado pela pílula, pelo
   app e pelo núcleo;
6. a sobreposição Android (`JarvisIlha.kt`) usa `TYPE_APPLICATION_OVERLAY`,
   confere `SYSTEM_ALERT_WINDOW`, não é modal, fica na área segura do recorte e
   só remove a janela em `parar`;
7. há ponte Flutter (`IlhaService`) e o canal registrado no `MainActivity`;
8. os testes existem, estão registrados, e este contrato roda em
   `npm run test:all`.
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"
LIB = APP / "lib"
CORE = LIB / "core"
SERVICOS = LIB / "services"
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


def contrato_do_modelo() -> None:
    ilha = ler(CORE / "ilha.dart")
    if not ilha:
        return

    for marca in (
        "enum ModoDaIlha",
        "enum EstadoDoJarvis",
        "enum EstadoDeAudio",
        "class FaixaNaIlha",
        "class RetratoDaIlha",
        "enum AcaoDaIlha",
        "class BotaoDaIlha",
        "enum GestoDaIlha",
        "class GestosDaIlha",
        "class VisibilidadeDaIlha",
        "class RegrasDaIlha",
        "class DesligamentoDaIlha",
        "class EstadoDaIlhaNoAparelho",
    ):
        exigir(marca in ilha, f"core/ilha.dart sem «{marca}»")

    # Cores do roteiro: azul do JARVIS e vermelho do ULTRON.
    exigir("0xFF3E8FBF" in ilha, "falta o azul do JARVIS (#3E8FBF)")
    exigir("0xFFD92332" in ilha, "falta o vermelho do ULTRON (#D92332)")

    # Conteúdo pedido: hora + data curta, áudio, estado, bateria e carregando.
    for termo in ("String get hora", "String get dataCurta", "audioTexto",
                  "bateriaTexto", "carregando", "fracao"):
        exigir(termo in ilha, f"o retrato da pílula não tem «{termo}»")

    # Bateria desconhecida nunca vira 0%.
    exigir("if (valor == null) return '?';" in ilha,
           "bateria desconhecida deveria aparecer como «?»")

    # Os quatro botões, na ordem do roteiro.
    for acao in ("lanterna", "musica", "silencio", "falarAgora"):
        exigir(f"AcaoDaIlha.{acao}," in ilha or f"  {acao}," in ilha,
               f"falta a ação «{acao}» na pílula")

    # Frases que o executor já entende (léxico e comandos Android).
    for frase in ("'liga a lanterna'", "'desliga a lanterna'",
                  "'pausa a música'", "'continua o som'", "'silencia'",
                  "'volume em 50'"):
        exigir(frase in ilha, f"a tradução do botão não usa «{frase}»")

    # Gestos com limiares explícitos.
    for termo in ("limiarDoToque", "limiarLateral", "limiarVertical",
                  "limiarDoDeslize", "prazoDoDeslizeMs", "prazoDoToqueDuplo"):
        exigir(termo in ilha, f"gestos sem «{termo}»")
    for gesto in ("expandir", "falarAgora", "mover", "pausarEscuta",
                  "proximaFaixa"):
        exigir(gesto in ilha, f"falta o gesto «{gesto}»")

    # Convivência.
    exigir("motivoTelaBloqueada" in ilha, "falta o motivo da tela bloqueada")
    exigir("motivoVideoOuJogo" in ilha, "falta o motivo de vídeo/jogo")
    exigir("appsQueEscondem" in ilha, "falta a lista de apps que escondem")
    exigir("discreta" in ilha, "falta o modo discrição em cinza")
    exigir("package:flutter" not in ilha and "MethodChannel" not in ilha,
           "o modelo da pílula deveria ser Dart puro, sem Flutter nem canal")

    # Serialização para o nativo: as chaves que o Kotlin lê.
    for chave in ("'modo'", "'corModo'", "'estadoTexto'", "'audioTexto'",
                  "'hora'", "'data'", "'bateria'", "'bateriaTexto'",
                  "'tituloFaixa'", "'tempoDaFaixa'", "'fracaoFaixa'",
                  "'visivel'", "'discreto'", "'telaBloqueada'", "'botoes'"):
        exigir(chave in ilha, f"o retrato não manda «{chave}» ao Android")


def contrato_do_desligamento() -> None:
    ilha = ler(CORE / "ilha.dart")
    if ilha:
        exigir("static const String metodo = 'parar';" in ilha,
               "o desligamento deveria se chamar «parar»")
        exigir("'pílula', 'app', 'núcleo'" in ilha,
               "o desligamento não lista as três origens")

    kotlin = ler(ANDROID / "JarvisIlha.kt")
    if kotlin:
        exigir("fun parar()" in kotlin, "JarvisIlha.kt sem parar()")
        exigir(kotlin.count("removeView(") == 1,
               "JarvisIlha.kt tem mais de um removeView: o desligar deveria ser único")
        exigir("fun parar()" in kotlin and "removeView(" in kotlin,
               "parar() não remove a janela")


def contrato_da_sobreposicao() -> None:
    kotlin = ler(ANDROID / "JarvisIlha.kt")
    if not kotlin:
        return

    for marca in (
        "TYPE_APPLICATION_OVERLAY",
        "FLAG_NOT_TOUCH_MODAL",
        "Settings.canDrawOverlays",
        "LAYOUT_IN_DISPLAY_CUTOUT_MODE_NEVER",
        "isKeyguardLocked",
        "status_bar_height",
        "const val CANAL = \"com.jarvis.nova/ilha\"",
        "var aoAcao",
        "Gravity.TOP",
    ):
        exigir(marca in kotlin, f"JarvisIlha.kt sem «{marca}»")

    # Não é serviço de primeiro plano: nada de startForeground esquecido.
    exigir("startForeground(" not in kotlin,
           "a pílula não deveria chamar startForeground")
    # A janela não pode ser modal: o app de baixo continua recebendo toques.
    exigir("FLAG_NOT_FOCUSABLE" in kotlin,
           "a pílula precisa de FLAG_NOT_FOCUSABLE para não roubar o foco")

    # O conteúdo vem do Dart: nenhum texto de estado escrito à mão no Kotlin.
    for texto_proibido in ("ouvindo a palavra de ativação", "tela de senha; "):
        exigir(texto_proibido not in kotlin,
               f"JarvisIlha.kt escreve texto de estado à mão: «{texto_proibido}»")

    # O canal precisa estar registrado na atividade e o arquivo copiado no build.
    atividade = ler(ANDROID / "MainActivity.kt")
    if atividade:
        for marca in ("JarvisIlha.CANAL", "JarvisIlha.iniciar(", "JarvisIlha.atualizar(",
                      "JarvisIlha.parar()", "JarvisIlha.aoAcao"):
            exigir(marca in atividade, f"MainActivity.kt sem «{marca}»")

    preparo = ler(APP / "tool" / "prepare_android_sistema.py")
    if preparo:
        exigir('"JarvisIlha.kt"' in preparo,
               "prepare_android_sistema.py não copia JarvisIlha.kt")
        exigir(preparo.count("JarvisIlha.kt") >= 2,
               "prepare_android_sistema.py não confere o arquivo copiado")


def contrato_da_ponte() -> None:
    servico = ler(SERVICOS / "ilha_service.dart")
    if not servico:
        return

    for marca in (
        "class IlhaService",
        "class IlhaIndisponivel",
        "'com.jarvis.nova/ilha'",
        "Future<EstadoDaIlhaNoAparelho> ligar(",
        "Future<bool> atualizar(",
        "Future<EstadoDaIlhaNoAparelho> desligar(",
        "Future<EstadoDaIlhaNoAparelho> definirVisivel(",
        "abrirAjusteSobreposicao",
        "MissingPluginException",
        "setMethodCallHandler",
        "fraseDoBotao",
    ):
        exigir(marca in servico, f"ilha_service.dart sem «{marca}»")

    exigir("retrato.paraMapa()" in servico,
           "a ponte deveria mandar o retrato pelo mapa do core")
    exigir("aoAcao?.call(id)" in servico,
           "a ponte não entrega o toque da pílula para quem escuta")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "ilha_test.dart"
    exigir(puro.is_file(), "tool/ilha_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("BotaoDaIlha.lista", "GestosDaIlha.deArrasto",
                      "RegrasDaIlha.avaliar", "DesligamentoDaIlha.metodo",
                      "bateria desconhecida", "tela de bloqueio",
                      "proximaFaixa"):
            exigir(termo in texto, f"ilha_test.dart sem «{termo}»")

    widget = APP / "test" / "ilha_service_test.dart"
    exigir(widget.is_file(), "test/ilha_service_test.dart não existe")
    if widget.is_file():
        texto = widget.read_text(encoding="utf-8")
        for termo in ("IlhaService", "IlhaIndisponivel", "sem_permissao",
                      "handlePlatformMessage", "DesligamentoDaIlha.metodo"):
            exigir(termo in texto, f"ilha_service_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/ilha_test.dart" in nucleo,
           "o teste da pílula não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    suite = pacote["scripts"]["test:all"]
    exigir("tests/test_bloco_150.py" in suite,
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 150", "Ilha do topo", "Gestos da pílula",
                      "Tela de bloqueio e vídeo", "Um só desligar"):
            exigir(termo in inventario,
                   f"o inventário de funções não registra «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-08_150-ilha-do-topo.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("Fase 4", "pílula", "quatro botões", "gestos",
                      "tela de bloqueio", "um único caminho"):
            exigir(termo in texto, f"relatório 150 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.14.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_modelo()
    contrato_do_desligamento()
    contrato_da_sobreposicao()
    contrato_da_ponte()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 150: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 150 — Fase 4: a pílula do topo com estados, quatro botões, "
          "gestos, regras de convivência e um único desligar.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
