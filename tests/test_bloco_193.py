#!/usr/bin/env python3
"""Contrato do Bloco 193 — botões e gestos da pílula ligados ao executor.

O bloco 150 entregou a pílula com quatro botões e dois gestos, mas o toque
chegava ao Dart e ninguém o executava. O bloco 193 fecha esse fio:

1. `core/acoes_da_pilula.dart` traduz cada id em ação: frase certa conforme o
   estado dos botões, microfone, pausa da escuta, troca de modo ou ignorar;
2. `services/acoes_da_pilula_service.dart` executa pelo executor de comandos,
   depois pelas tarefas da voz, fala o resultado com honestidade e liga um
   ouvinte único para a pílula e o atalho;
3. `IlhaService.compartilhada` é o dono único do canal da pílula; `PilulaService`
   e a troca de modo usam a mesma instância, sem sobrescrever um ao outro;
4. `ExecutorComandosAndroid.estado()` lê lanterna e volume sem mudar nada;
5. `JarvisIlha.kt` abre o app na tela de voz (`ACAO_VOZ`) no botão e no toque
   duplo de “falar agora”;
6. os testes existem, estão registrados, e este contrato roda em
   `npm run test:all`.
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
    acoes = ler(LIB / "core" / "acoes_da_pilula.dart")
    if acoes:
        for marca in (
            "enum TipoDeAcaoDaPilula",
            "trocaDeModo,",
            "comando,",
            "falarAgora,",
            "pausarEscuta,",
            "ignorar,",
            "class AcaoDaPilula",
            "static const List<String> idsDosBotoes",
            "static const List<String> idsDosGestos",
            "static AcaoDaPilula de(",
            "if (TrocaPelaIlha.origemDe(limpo) != null)",
            "BotaoDaIlha.frase(",
            "caso",
        ):
            if marca == "caso":
                continue
            exigir(marca in acoes, f"core/acoes_da_pilula.dart sem «{marca}»")
        for marca in (
            "case 'lanterna':",
            "case 'musica':",
            "case 'silencio':",
            "case 'proximaFaixa':",
            "frase: 'próxima música'",
            "case 'falarAgora':",
            "case 'pausarEscuta':",
            "TipoDeAcaoDaPilula.ignorar",
        ):
            exigir(marca in acoes,
                   f"core/acoes_da_pilula.dart sem «{marca}»")
        exigir("Dart puro" in acoes,
               "o núcleo das ações da pílula deveria ser Dart puro")


def contrato_do_servico() -> None:
    servico = ler(LIB / "services" / "acoes_da_pilula_service.dart")
    if servico:
        for marca in (
            "class ResultadoDaPilula",
            "class AcoesDaPilulaService",
            "Future<ResultadoDaPilula?> receber(String id)",
            "AcaoDaPilula.de(",
            "ExecutorComandosAndroid().executar",
            "TarefasDaVoz().executar",
            "FalaJarvis().falar",
            "ExecutorComandosAndroid().estado",
            "AparelhoService().midiaAtual",
            "jarvisKwsController.stop()",
            "static IlhaService ligar(",
            "IlhaService.compartilhada",
            "servico.aoAcao = (id)",
            "SistemaAndroid.intencoes.listen",
            "O toque da pílula não virou comando neste aparelho.",
            "Escuta pausada.",
            "Não foi possível pausar a escuta agora.",
        ):
            exigir(marca in servico,
                   f"acoes_da_pilula_service.dart sem «{marca}»")

    comandos = ler(LIB / "services" / "comandos_android_service.dart")
    if comandos:
        for marca in (
            "class EstadoDosComandos",
            "static EstadoDosComandos? deMapa(Object? dados)",
            "Future<EstadoDosComandos?> estado() async",
            "await _chamada('estado', const {})",
            "lanternaDisponivel",
            "lanternaAcesa",
        ):
            exigir(marca in comandos,
                   f"comandos_android_service.dart sem «{marca}»")


def contrato_do_canal_unico() -> None:
    ilha = ler(LIB / "services" / "ilha_service.dart")
    if ilha:
        for marca in (
            "static IlhaService? _compartilhada;",
            "static IlhaService get compartilhada =>",
            "static void reiniciarParaTeste()",
        ):
            exigir(marca in ilha, f"ilha_service.dart sem «{marca}»")

    pilula = ler(LIB / "services" / "pilula_service.dart")
    if pilula:
        exigir("ilha ?? IlhaService.compartilhada" in pilula,
               "PilulaService deveria usar o canal compartilhado")
        exigir("ilha ?? IlhaService()" not in pilula,
               "PilulaService ainda cria um segundo dono do canal")

    troca = ler(LIB / "services" / "troca_ilha_service.dart")
    if troca:
        exigir("ilha ?? IlhaService.compartilhada" in troca,
               "TrocaPelaIlhaService deveria usar o canal compartilhado")
        exigir("ilha ?? IlhaService()" not in troca,
               "TrocaPelaIlhaService ainda cria um segundo dono do canal")

    main = ler(LIB / "main.dart")
    if main:
        exigir("AcoesDaPilulaService.ligar()" in main,
               "main.dart não liga o ouvinte único da pílula")
        exigir("TrocaPelaIlhaService.ligar()" not in main,
               "main.dart não deve usar o ouvinte antigo, que só conhecia a troca")


def contrato_do_android() -> None:
    ilha = ler(ANDROID / "JarvisIlha.kt")
    if ilha:
        for marca in (
            "private fun abrirVoz()",
            "Intent(base, MainActivity::class.java)",
            "action = MainActivity.ACAO_VOZ",
            "Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP",
            "base.startActivity(pedido)",
            'aoAcao?.invoke("falarAgora")',
        ):
            exigir(marca in ilha, f"JarvisIlha.kt sem «{marca}»")
        exigir(ilha.count("abrirVoz()") >= 3,
               "abrirVoz deveria ser chamado no botão e no toque duplo (além da definição)")


def contrato_dos_testes() -> None:
    puro = ler(APP / "tool" / "acoes_da_pilula_test.dart")
    if puro:
        for termo in (
            "lanterna apagada pede para ligar",
            "lanterna acesa pede para desligar",
            "música tocando pede para pausar",
            "mudo volta em 50%",
            "deslize vira a frase de próxima música",
            "arrastar para cima pausa a escuta",
            "falar agora abre o microfone",
            "é a troca de persona",
            "não deve virar ação",
        ):
            exigir(termo in puro, f"acoes_da_pilula_test.dart sem «{termo}»")

    servico = ler(APP / "test" / "acoes_da_pilula_service_test.dart")
    if servico:
        for termo in (
            "botão da lanterna vira a frase certa e fala o resultado",
            "estado lido muda a frase: lanterna acesa, música tocando, mudo",
            "frase de música vai para as tarefas quando os comandos não a pegam",
            "ninguém executou: diz a verdade e fala a falha",
            "gesto de pausar escuta pausa de verdade e relata",
            "falar agora só abre o microfone; não vira comando nem fala",
            "troca de modo pelo toque da pílula vai para o takeover",
            "expandir e id desconhecido não fazem nada",
            "o ouvinte único separa troca de modo das demais ações",
            "o canal da pílula tem um dono só no app",
            "ExecutorComandosAndroid.estado lê lanterna e volume sem mudar nada",
        ):
            exigir(termo in servico,
                   f"acoes_da_pilula_service_test.dart sem «{termo}»")

    nucleo = ler(RAIZ / "tests" / "test_dart_core.py")
    exigir("tool/acoes_da_pilula_test.dart" in nucleo,
           "o teste das ações da pílula não está em tests/test_dart_core.py")

    pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))
    exigir("tests/test_bloco_193.py" in pacote["scripts"]["test:all"],
           "este contrato não roda em npm run test:all")


def contrato_da_documentacao() -> None:
    inventario = ler(RAIZ / "docs" / "INVENTARIO_DE_FUNCOES.md")
    if inventario:
        for termo in ("Bloco 193", "AcoesDaPilulaService", "AcaoDaPilula",
                      "IlhaService.compartilhada", "ExecutorComandosAndroid.estado"):
            exigir(termo in inventario, f"inventário sem «{termo}»")

    relatorio = ler(RAIZ / "docs" / "relatorios" /
                    "2026-12-15_193-botoes-da-pilula-no-executor.md")
    if relatorio:
        for termo in ("Fase 4", "aoAcao", "TarefasDaVoz", "ULTRON",
                      "Limites", "canal"):
            exigir(termo in relatorio, f"relatório 193 sem «{termo}»")

    changelog = ler(RAIZ / "CHANGELOG.md")
    if changelog:
        exigir(changelog.lstrip().startswith("## 3.16.0"),
               "o CHANGELOG não deve ganhar seção antes da publicação")


def main() -> int:
    contrato_do_nucleo()
    contrato_do_servico()
    contrato_do_canal_unico()
    contrato_do_android()
    contrato_dos_testes()
    contrato_da_documentacao()
    if falhas:
        for falha in falhas:
            print(f"FALHA: {falha}")
        print(f"\nBloco 193: {len(falhas)} problema(s).")
        return 1
    print("OK: bloco 193 — botões e gestos da pílula viram frase e vão ao "
          "executor, com um único dono do canal.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
