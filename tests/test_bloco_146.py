#!/usr/bin/env python3
"""Contrato do bloco 146 — léxico único de intenções e canal de fala com foco.

O que este contrato prende, sem aparelho:

1. existe um dicionário único de intenções (`core/lexico.dart`) com as 19
   intenções, ordem de prioridade explícita e tabela de verbos com as formas
   que a fala devolve de verdade;
2. os interpretadores que decidiam com a própria lista de verbos passaram a
   usar a normalização do léxico — não há cópia da tabela de acentos sobrando;
3. existe a regra do canal único de fala (`core/canal_fala.dart`) e o
   `FalaJarvis` não guarda mais o estado de desistência por conta própria;
4. o foco de áudio é pedido e solto na camada nativa (`JarvisFocoAudio.kt`),
   a voz local é calada antes do MP3 da voz externa e o foco é abandonado no
   gesto de parar;
5. o arquivo nativo novo é copiado e conferido pelo preparador do Android;
6. os dois testes Dart puros estão registrados em `tests/test_dart_core.py`, e
   este contrato roda em `npm run test:all`.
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


INTENCOES = [
    "ligar",
    "encerrarLigacao",
    "mensagem",
    "responderNotificacao",
    "musicaTocar",
    "musicaPausar",
    "musicaContinuar",
    "musicaProxima",
    "musicaAnterior",
    "rota",
    "abrirApp",
    "lanterna",
    "volume",
    "alarme",
    "tocarElemento",
    "digitar",
    "rolarTela",
    "lerTela",
    "parar",
]


def contrato_do_lexico() -> None:
    lexico = ler(CORE / "lexico.dart")
    if not lexico:
        return

    exigir("enum Intencao" in lexico, "lexico.dart sem o enum Intencao")
    for nome in INTENCOES:
        exigir(f"  {nome}," in lexico, f"intenção {nome} ausente do enum")
        exigir(f"Intencao.{nome}: [" in lexico,
               f"intenção {nome} sem tabela de verbos")

    exigir("static const List<Intencao> ordemDePrioridade" in lexico,
           "falta a ordem de prioridade entre intenções")
    exigir("static int get totalDeFormas" in lexico,
           "falta a contagem de formas do dicionário")

    # Cada forma é uma linha de string dentro da tabela de verbos.
    formas = re.findall(r"(?m)^\s+'([a-z0-9][a-z0-9 ]*)',$", lexico)
    exigir(len(formas) >= 180,
           f"o dicionário tem só {len(formas)} formas; o pedido exige oito por "
           "intenção e pelo menos 180 no total")

    # Contrações e erros do reconhecedor precisam de tratamento explícito.
    for marca in ("pra", "pro", "diska", "disk"):
        exigir(marca in lexico,
               f"normalização de fala sem tratamento para «{marca}»")

    # Conversa não pode virar comando; "como chego" é rota, não pergunta.
    exigir("_comoChego" in lexico,
           "falta a exceção de «como chego» para o pedido de rota")


def contrato_dos_interpretadores() -> None:
    arquivos = ("comandos_android.dart", "acessibilidade.dart",
                "aparelho.dart", "pedido_abrir.dart")
    for nome in arquivos:
        texto = ler(CORE / nome)
        if not texto:
            continue
        exigir("import 'lexico.dart';" in texto,
               f"{nome} não usa o dicionário único (import ausente)")
        exigir("Lexico." in texto,
               f"{nome} não chama a normalização do léxico")
        exigir("const de = 'áàâãäéèêëíìîïóòôõöúùûüç'" not in texto,
               f"{nome} ainda guarda a própria tabela de acentos")


def contrato_do_canal() -> None:
    canal = ler(CORE / "canal_fala.dart")
    if canal:
        exigir("enum DonoDaVoz" in canal, "canal_fala.dart sem DonoDaVoz")
        for dono in ("externa", "aparelho", "silencio"):
            exigir(f"  {dono}," in canal, f"DonoDaVoz sem «{dono}»")
        for marca in ("class CanalDeFala", "escolher(", "externaFalhou",
                      "reiniciar", "prazoExterna", "podeSilenciarLocal"):
            exigir(marca in canal, f"canal_fala.dart sem «{marca}»")

    fala = ler(LIB / "services" / "fala_jarvis.dart")
    if fala:
        exigir("import '../core/canal_fala.dart';" in fala,
               "FalaJarvis não usa o canal de fala")
        exigir("canal.externaFalhou()" in fala,
               "FalaJarvis não registra a falha da voz externa no canal")
        exigir("canal.reiniciar()" in fala,
               "parar não devolve a vez à voz externa")
        exigir("bool _externaDesistiu = false;" not in fala,
               "FalaJarvis ainda guarda a desistência por conta própria")


def contrato_do_foco() -> None:
    foco = ler(ANDROID / "JarvisFocoAudio.kt")
    if foco:
        for marca in ("object JarvisFocoAudio",
                      "AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK",
                      "requestAudioFocus",
                      "abandonAudioFocusRequest",
                      "fun pedir", "fun soltar", "fun soltarTudo"):
            exigir(marca in foco, f"JarvisFocoAudio.kt sem «{marca}»")

    voz = ler(ANDROID / "JarvisVoz.kt")
    if voz:
        for marca in ("JarvisFocoAudio.pedir(appContext, TAG_FALA)",
                      "JarvisFocoAudio.pedir(appContext, TAG_AUDIO)",
                      "JarvisFocoAudio.soltar(appContext, TAG_AUDIO)",
                      "JarvisFocoAudio.soltarTudo(appContext)",
                      '"foco" to JarvisFocoAudio.estado()'):
            exigir(marca in voz, f"JarvisVoz.kt sem «{marca}»")
        # A voz local precisa ser calada antes do MP3 da voz externa.
        inicio = voz.find("fun falarAudio(")
        fim = voz.find("private fun encerrarAudio(")
        trecho = voz[inicio:fim] if inicio >= 0 and fim > inicio else ""
        exigir("tts?.stop()" in trecho,
               "falarAudio não cala a síntese do aparelho antes do MP3 externo")

    preparador = ler(APP / "tool" / "prepare_android_sistema.py")
    if preparador:
        exigir(preparador.count("JarvisFocoAudio.kt") >= 2,
               "o preparador do Android não copia e confere JarvisFocoAudio.kt")


def contrato_dos_testes() -> None:
    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    for caminho in ("tool/lexico_test.dart", "tool/canal_fala_test.dart"):
        exigir((APP / caminho).is_file(), f"{caminho} não existe")
        exigir(caminho in nucleo,
               f"{caminho} não está registrado em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    suite = pacote["scripts"]["test:all"]
    exigir("tests/test_bloco_146.py" in suite,
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        exigir("lexico.dart" in inventario,
               "o inventário de funções não registra o léxico único")
        exigir("foco de áudio" in inventario,
               "o inventário de funções não registra o foco de áudio")

    # Bloco sem bump de versão: o registro vai no relatório do bloco, como o
    # contrato 144 exige (o CHANGELOG só ganha seção na publicação).
    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-08_146-lexico-unico-e-foco-de-audio.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("léxico único", "foco de áudio", "canal_fala.dart"):
            exigir(termo in texto, f"relatória 146 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.16.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_lexico()
    contrato_dos_interpretadores()
    contrato_do_canal()
    contrato_do_foco()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 146: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 146 — léxico único de intenções e canal de fala com foco "
          "de áudio.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
