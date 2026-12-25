#!/usr/bin/env python3
"""Contrato do bloco 179 — retry no envio assistido e relato do porquê.

O roteiro (Fase 1, item 4.3) pede, para o envio assistido de mensagem:
retry com 2 tentativas e relato do porquê falhou.

O contrato prende:

1. o núcleo puro lê `enviado`, `motivo` e `tentativas` da resposta do Android
   e transforma cada motivo numa frase honesta, com o total de tentativas;
2. o máximo é 2 tentativas e o número informado não passa disso;
3. a conversa usa o relato do núcleo, falha quando o envio não foi confirmado
   e não chama o Android de novo por conta própria;
4. o Android tenta até 2 vezes na mesma conversa, só repete motivo que pode
   mudar e devolve `motivo` e `tentativas` nos dois caminhos (tela aberta e
   segundo plano);
5. testes e registros existem.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"
LIB = APP / "lib"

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
    nucleo = ler(LIB / "core" / "retentativa_de_envio.dart")
    if not nucleo:
        return
    for marca in (
        "enum MotivoDaFalhaNoEnvio",
        "const int maximoDeTentativasDeEnvio = 2;",
        "MotivoDaFalhaNoEnvio motivoDoEnvio(ResultadoAparelho resultado)",
        "int tentativasDoEnvio(ResultadoAparelho resultado)",
        "String explicacaoDaFalhaNoEnvio(MotivoDaFalhaNoEnvio motivo)",
        "String dicaParaResolverOEnvio(MotivoDaFalhaNoEnvio motivo)",
        "String relatarFalhaNoEnvio({",
        "'desligado' => MotivoDaFalhaNoEnvio.envioDesligado,",
        "'sem_servico' => MotivoDaFalhaNoEnvio.semServico,",
        "'sem_texto' => MotivoDaFalhaNoEnvio.semTexto,",
        "'sem_texto_na_tela' => MotivoDaFalhaNoEnvio.textoNaoNaTela,",
        "'sem_botao' => MotivoDaFalhaNoEnvio.semBotao,",
        "'recusado' => MotivoDaFalhaNoEnvio.toqueRecusado,",
        "'interrompido' => MotivoDaFalhaNoEnvio.interrompido,",
        "_ => MotivoDaFalhaNoEnvio.desconhecido,",
        "resultado.detalhes['enviado'] == true",
        "if (!resultado.ok) return MotivoDaFalhaNoEnvio.androidRecusou;",
        "if (numero > maximoDeTentativasDeEnvio) return maximoDeTentativasDeEnvio;",
        "'Tentei $tentativas vezes e não enviei'",
        "'Não enviei'",
        "return dita.isEmpty",
    ):
        exigir(marca in nucleo, f"core/retentativa_de_envio.dart sem «{marca}»")

    for proibido in ("MethodChannel", "package:flutter/", "http"):
        exigir(proibido not in nucleo,
               f"o núcleo da retentativa não pode usar «{proibido}»")

    # O máximo é 2; o número que vem do Android é limitado a ele.
    teto = nucleo.find("numero > maximoDeTentativasDeEnvio")
    exigir(teto >= 0, "tentativasDoEnvio não limita o número ao máximo")


def contrato_do_servico() -> None:
    tarefas = ler(LIB / "services" / "tarefas_da_voz.dart")
    if not tarefas:
        return
    for marca in (
        "import '../core/retentativa_de_envio.dart';",
        "final motivo = motivoDoEnvio(resultado);",
        "final enviou = motivo == MotivoDaFalhaNoEnvio.nenhum;",
        "relatarFalhaNoEnvio(",
        "ok: resultado.ok && enviou,",
    ):
        exigir(marca in tarefas, f"tarefas_da_voz.dart sem «{marca}»")

    # O envio não confirmado é falha: o ok não pode sair só do Android.
    exigir("ok: resultado.ok && enviou," in tarefas,
           "mensagem sem confirmação de envio não pode devolver ok")

    # O relato vem depois de registrar o efeito no plano.
    efeito = tarefas.find("_registrarEfeito(execucao, resultado);\n      final motivo = motivoDoEnvio(resultado);")
    exigir(efeito >= 0,
           "o motivo do envio precisa vir depois do efeito registrado")

    # O Android é chamado uma vez; as 2 tentativas acontecem dentro dele.
    bloco = tarefas[tarefas.find("Future<ResultadoTarefa> _mensagem("):]
    bloco = bloco[:bloco.find("/// Plano da mensagem")]
    exigir(bloco.count("_aparelho.enviarMensagem(") == 1,
           "a conversa não deve repetir a chamada ao Android por conta própria")


def contrato_do_android() -> None:
    envio = ler(APP / "android" / "JarvisEnvioSemToque.kt")
    if not envio:
        return
    for marca in (
        "const val MAX_TENTATIVAS = 2",
        "val tentativas: Int = 1,",
        "fun tentarComRetentativa(",
        "fun repetivel(motivo: String): Boolean",
        "tentativa < MAX_TENTATIVAS",
        ".copy(tentativas = tentativa)",
        'motivo == "sem_botao" || motivo == "sem_texto_na_tela" ||',
        'motivo == "recusado"',
    ):
        exigir(marca in envio, f"JarvisEnvioSemToque.kt sem «{marca}»")

    # Só repete quando tentou e não enviou.
    laco = envio.find("while (tentativa < MAX_TENTATIVAS")
    condicao = envio.find("!ultimo.enviado && ultimo.tentou", laco)
    exigir(0 <= laco < condicao,
           "o retry precisa exigir que a tentativa anterior não enviou")
    exigir(condicao < envio.find("repetivel(ultimo.motivo)"),
           "o motivo repetível é conferido junto da condição")

    # Envio desligado, sem serviço, sem texto e interrompido não são repetidos.
    repetivel = envio[envio.find("fun repetivel("):]
    repetivel = repetivel[:repetivel.find("\n    }")] if "\n    }" in repetivel else repetivel
    for nao_repetivel in ('"desligado"', '"sem_servico"', '"sem_texto"',
                          '"interrompido"'):
        exigir(nao_repetivel not in repetivel,
               f"«{nao_repetivel}» não pode ser motivo repetível")

    aparelho = ler(APP / "android" / "JarvisAparelho.kt")
    if aparelho:
        for marca in (
            "JarvisEnvioSemToque.tentarComRetentativa(activity, pacote, texto)",
            '"motivo" to envio.motivo,',
            '"tentativas" to envio.tentativas,',
            "Tentei ${envio.tentativas} vezes.",
        ):
            exigir(marca in aparelho, f"JarvisAparelho.kt sem «{marca}»")

    mensagens = ler(APP / "android" / "JarvisMensagens.kt")
    if mensagens:
        for marca in (
            "JarvisEnvioSemToque.tentarComRetentativa(contexto, pacote, texto, 5000L)",
            "Tentei ${envio.tentativas} vezes.",
        ):
            exigir(marca in mensagens, f"JarvisMensagens.kt sem «{marca}»")

    # Nenhum outro chamador antigo pode ficar no envio sem retry.
    for nome in ("JarvisAparelho.kt", "JarvisMensagens.kt"):
        texto = ler(APP / "android" / nome)
        if texto:
            exigir("JarvisEnvioSemToque.tentar(" not in texto,
                   f"{nome} ainda chama o envio sem as 2 tentativas")


def contrato_dos_testes() -> None:
    puro = APP / "tool" / "retentativa_de_envio_test.dart"
    exigir(puro.is_file(), "tool/retentativa_de_envio_test.dart não existe")
    if puro.is_file():
        texto = puro.read_text(encoding="utf-8")
        for termo in ("desligado", "sem_botao", "recusado",
                      "Tentei 2 vezes", "maximoDeTentativasDeEnvio",
                      "relatarFalhaNoEnvio", "não confirmou o envio"):
            exigir(termo in texto,
                   f"retentativa_de_envio_test.dart sem «{termo}»")

    tarefas = ler(APP / "test" / "tarefas_execucao_test.dart")
    if tarefas:
        for termo in ("retentativa do envio (bloco 179)",
                      "duas tentativas sem botão dizem o porquê",
                      "envio desligado relata o motivo",
                      "toque recusado em duas tentativas",
                      "motivoDoEnvio", "tentativasDoEnvio"):
            exigir(termo in tarefas,
                   f"tarefas_execucao_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/retentativa_de_envio_test.dart" in nucleo,
           "o teste da retentativa não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_179.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 179", "relatarFalhaNoEnvio", "4.3"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = (RAIZ / "docs" / "relatorios" /
                 "2026-12-15_179-retentativa-do-envio.md")
    texto = ler(relatorio)
    if texto:
        for termo in ("4.3", "2 tentativas", "motivo", "Limites"):
            exigir(termo in texto, f"relatório 179 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.16.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_do_servico()
    contrato_do_android()
    contrato_dos_testes()
    contrato_da_documentacao()

    if falhas:
        for f in falhas:
            print(f"FALHA: {f}")
        print(f"\nBloco 179: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 179 — o envio assistido tenta até 2 vezes e diz por que "
          "não enviou, sem afirmar o que o Android não confirmou.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
