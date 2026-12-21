"""Contrato do bloco 155 — ilha em qualquer borda, ações rápidas e ULTRON
irritado com o nome JARVIS.

O que este contrato prende, sem aparelho:

1. a ilha tem oito posições: topo, base e laterais (Dart e Kotlin);
2. a ilha é móvel (arrastar e guardar onde ficou) e dá para desligar isso;
3. a ilha tem ações rápidas padrão: lanterna (câmera), música (abre o Spotify
   e manda tocar) e abrir o JARVIS, com página própria e interruptores na tela;
4. o tempo de 12 segundos do reparo é cancelado e recomeçado quando o ULTRON
   é chamado de novo;
5. chamar o JARVIS três vezes irrita o ULTRON (ele fala para não ser
   confundido com uma servo de Stark) e o JARVIS abre pequenos terminais
   até recuperar o controle;
6. a cena de ativação mostra o núcleo do ULTRON atacando o JARVIS com raios
   que vão grudando até a destruição;
7. os testes Dart e o `test:all` cobrem o bloco.
"""
from __future__ import annotations

import json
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


ilha_dart = ler(LIB / "core" / "ilha.dart")
ilha_kt = ler(ANDROID / "JarvisIlha.kt")
tela = ler(LIB / "services" / "ilha_dinamica_page.dart")
sequencia = ler(LIB / "core" / "sequencia_ultron.dart")
cena = ler(LIB / "services" / "ultron_cena.dart")
conversa = ler(LIB / "services" / "voice_conversation_page.dart")
ativacao = ler(LIB / "services" / "ativacao_ultron_page.dart")
transicao = ler(LIB / "core" / "transicao_nucleo.dart")
pacote = json.loads(ler(RAIZ / "package.json"))

# 1. Posições.
for posicao in (
    "topoCentro", "topoEsquerda", "topoDireita",
    "baseCentro", "baseEsquerda", "baseDireita",
    "lateralEsquerda", "lateralDireita",
):
    exigir(posicao in ilha_dart, f"posição {posicao} ausente no Dart")
    exigir(f'"{posicao}"' in ilha_kt, f"posição {posicao} ausente no Kotlin")
exigir("enum PosicaoIlha" in ilha_dart and "baseCentro => 'Base centro'" in ilha_dart,
       "enum das posições não tem a base")
exigir("lateralEsquerda => 'Lateral esquerda'" in ilha_dart,
       "enum das posições não tem a lateral")
exigir("navigation_bar_height" in ilha_kt,
       "ilha não desconta a barra de navegação na base")
exigir("private fun posicionar(" in ilha_kt,
       "Kotlin sem a função que posiciona a ilha")

# 2. Ilha móvel.
exigir("ilha-movel" in tela and "Ilha móvel" in tela,
       "tela da ilha sem o interruptor de ilha móvel")
exigir("movel" in ilha_dart and '"movel"' in ilha_kt,
       "opção de ilha móvel ausente")
for termo in ("iniciarArrasto", "moverArrasto", "soltarArrasto",
              "aoIniciarArrasto", "aoMoverArrasto", "aoSoltarArrasto"):
    exigir(termo in ilha_kt, f"arrasto da ilha sem {termo}")
exigir("offsetX" in ilha_kt and "offsetY" in ilha_kt,
       "posição arrastada não é guardada")
exigir("config.movel && !expandida" in ilha_kt,
       "arrasto precisa ser só na ilha recolhida e quando ela é móvel")
exigir("limparPosicaoMovel" in ilha_kt,
       "trocar de posição não limpa a posição arrastada")

# 3. Ações rápidas.
exigir("acoesPadraoIlha = <String>['lanterna', 'musica', 'microfone', 'jarvis']" in ilha_dart,
       "ações rápidas padrão ausentes no Dart")
exigir("List<String> acoesDaIlha(ConfigIlha config)" in ilha_dart,
       "Dart sem a lista de ações ligadas")
for campo in ("mostrarAcoes", "acaoLanterna", "acaoMusica", "acaoMicrofone", "acaoJarvis"):
    exigir(campo in ilha_dart, f"Dart sem a opção {campo}")
    exigir(f'"{campo}"' in ilha_kt, f"Kotlin sem a opção {campo}")
for chave in ("ilha-acoes", "ilha-acao-lanterna", "ilha-acao-musica",
              "ilha-acao-microfone", "ilha-acao-jarvis"):
    exigir(chave in tela, f"tela da ilha sem o controle {chave}")
exigir("AÇÕES RÁPIDAS" in tela, "tela da ilha sem a seção de ações rápidas")
exigir("fun acoesDe(cfg: ConfigIlha)" in ilha_kt and '"acoes"' in ilha_kt,
       "Kotlin sem a página de ações")
exigir("desenharPaginaAcoes" in ilha_kt,
       "Kotlin não desenha a página de ações")
exigir("executarAcaoRapida" in ilha_kt and "tratarControle" in ilha_kt,
       "toque na ação rápida não chega ao executor")
exigir("CameraManager" in ilha_kt and "setTorchMode" in ilha_kt,
       "ação de lanterna não usa a câmera")
exigir('getLaunchIntentForPackage("com.spotify.music")' in ilha_kt,
       "ação de música não abre o Spotify")
exigir("KEYCODE_MEDIA_PLAY" in ilha_kt and "dispatchMediaKeyEvent" in ilha_kt,
       "ação de música não manda tocar")
exigir("getLaunchIntentForPackage(base.packageName)" in ilha_kt,
       "ação não abre o app do JARVIS")
exigir('"lanterna" to lanternaAcesa' in ilha_kt,
       "estado da lanterna não volta para o Dart")

# 4. Tempo de 12 segundos reiniciado.
exigir("const segundosParaReparoUltron = 12" in sequencia,
       "tempo de reparo de 12 s ausente")
exigir("tempoParaReparoUltronMs = segundosParaReparoUltron * 1000" in sequencia,
       "tempo em milissegundos ausente")
exigir("void _reiniciarTimerReparoUltron()" in conversa,
       "conversa sem o reinício do relógio de reparo")
exigir("_timerReparoUltron?.cancel();" in
       conversa.split("void _reiniciarTimerReparoUltron()")[1][:220],
       "reiniciar o relógio não cancela o anterior")
exigir("_reiniciarTimerReparoUltron();" in
       conversa.split("case EventoUltron.glitch:")[1][:600],
       "glitch não reinicia o relógio de 12 s")
exigir("Duration(seconds: segundosParaReparoUltron)" in conversa,
       "relógio não usa os 12 segundos")

# 5. ULTRON irritado com o nome JARVIS.
exigir("const mencoesJarvisParaIrritar = 3" in sequencia,
       "limite de 3 chamadas ao JARVIS ausente")
exigir("Stark" in sequencia and "servo de Stark" in sequencia,
       "ULTRON não fala que não é servo de Stark")
exigir("frasesIrritacaoJarvis" in sequencia and "linhasPequenosTerminais" in sequencia,
       "frases ou terminais da irritação ausentes")
for termo in ("contarMencoesJarvis", "falaSoMencionaJarvis",
              "pequenosTerminaisAbertos", "linhasPequenosTerminaisVisiveis",
              "progressoIrritacao", "EventoUltron.irritado",
              "EventoUltron.irritar", "FaseUltron.irritado",
              "concluirIrritacao"):
    exigir(termo in sequencia, f"sequência do ULTRON sem {termo}")
exigir("mencoesJarvis >= mencoesJarvisParaIrritar" in sequencia,
       "terceira chamada não dispara a irritação")
exigir("if (!falaSoMencionaJarvis(texto)) return EventoUltron.nenhum;" in sequencia,
       "pedidos comuns com o nome JARVIS não podem contar")
exigir("terminal 04: controle J.A.R.V.I.S. recuperado" in sequencia,
       "último terminal não devolve o controle ao JARVIS")
exigir("terminal-pequeno-" in cena and "pequenos-terminais-ultron" in cena,
       "cena sem os pequenos terminais")
exigir("recuperando-controle" in cena and "RECUPERANDO CONTROLE" in cena,
       "cena sem o progresso de recuperação do controle")
exigir("iniciarIrritacao" in cena and "concluirIrritacao" in cena,
       "estado global sem a irritação")
exigir("case EventoUltron.irritado:" in conversa and
       "case EventoUltron.irritar:" in conversa,
       "conversa não trata a irritação do ULTRON")
exigir("PersonaAtual.atual == Persona.ultron" in conversa
       and "sincronizarModo(ultron: ehUltron)" in conversa,
       "recuperação do JARVIS não fica restrita ao modo ULTRON")
exigir("textoRecuperacaoJarvis" in sequencia
       and "terminaisRecuperacao" in sequencia,
       "faltam a frase de recuperação ou os terminais por chamado")
exigir("_iniciarIrritacaoUltron" in conversa and
       "_concluirIrritacaoUltron" in conversa,
       "conversa não abre e fecha os pequenos terminais")
exigir("irritando: _irritacaoAberta" in conversa and
       "msIrritacao: _msIrritacao" in conversa,
       "conversa não passa a irritação para a cena")
exigir("ultronGlitch.iniciarIrritacao()" in conversa,
       "irritação não vale para o app inteiro")

# 6. Núcleo do ULTRON com raios grudados na ativação.
exigir("int raiosUltronAtivos(double progresso" in transicao,
       "núcleo puro sem os raios ativos")
exigir("raiosUltronAtivos" in ativacao, "cena de ativação não usa os raios")
exigir("_desenharUltronERaios" in ativacao,
       "cena de ativação sem o núcleo do ULTRON e seus raios")
for termo in ("grudada", "não solta", "núcleo azul", "núcleo do ULTRON"):
    exigir(termo in ativacao, f"cena de ativação sem {termo!r}")
exigir("raiosUltronAtivos(quebra, total: totalRaios)" in ativacao,
       "raios não crescem com o progresso da destruição")
exigir("if (quebra <= 0) return;" in ativacao,
       "raios precisam esperar a destruição começar")

# 7. Testes e suíte.
for arquivo in ("ilha_test.dart", "ilha_paridade_test.dart",
                "sequencia_ultron_test.dart", "ativacao_ultron_test.dart"):
    exigir((TESTES / arquivo).is_file(), f"falta o teste Dart {arquivo}")
teste_ilha = ler(TESTES / "ilha_test.dart")
exigir("as oito posições" in teste_ilha and
       "as ações rápidas padrão são lanterna" in teste_ilha,
       "ilha_test sem os testes das posições e ações")
teste_seq = ler(TESTES / "sequencia_ultron_test.dart")
exigir("chamar o JARVIS três vezes irrita o ULTRON" in teste_seq and
       "servo de Stark" in teste_seq and
       "tempoParaReparoUltronMs, 12000" in teste_seq,
       "sequencia_ultron_test sem os testes da irritação e do relógio")
teste_ativ = ler(TESTES / "ativacao_ultron_test.dart")
exigir("os raios do ULTRON disparam e ficam grudados" in teste_ativ,
       "ativacao_ultron_test sem o teste dos raios")
exigir("python3 tests/test_bloco_155.py" in pacote["scripts"]["test:all"],
       "test:all não chama o contrato do bloco 155")

print("ok — bloco 155: ilha em qualquer borda, ações rápidas, ULTRON irritado e raios na ativação")
