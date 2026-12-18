"""Contrato do bloco 148 — modo ULTRON: persona, voz própria e ativação.

O que este contrato prende:

1. a persona é uma só, no núcleo puro, com o pensamento de cada uma escrito e
   com as proibições do ULTRON dentro do prompt (ficção, sem ameaça real, sem
   instrução de dano, sem pedir senha) e recuo em assunto sensível;
2. a persona entra nos DOIS caminhos de resposta (conversa e voz de fundo) por
   um ponto só, e não por texto copiado em cada tela;
3. o ULTRON tem ID de voz próprio, em preferência separada, com a MESMA chave
   do serviço — e sem herdar o ID do JARVIS quando o dele não existe;
4. o timbre local do ULTRON é próprio e igual no Dart e no Kotlin, e a voz do
   aparelho recebe a persona em cada fala (inclusive no segundo plano);
5. a sequência de ativação existe no núcleo puro, é pulável, respeita a
   redução de animações e não troca a persona antes da fala;
6. a troca explica o que muda na primeira vez, e volta ao JARVIS na gaveta.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"


def ler(caminho: Path) -> str:
    return caminho.read_text(encoding="utf-8")


def exigir(condicao: object, mensagem: str) -> None:
    if not condicao:
        raise SystemExit("FALHOU: " + mensagem)


persona = ler(APP / "lib" / "core" / "persona.dart")
personalidade = ler(APP / "lib" / "core" / "personalidade.dart")
sequencia = ler(APP / "lib" / "core" / "sequencia_ativacao.dart")
servico_voz = ler(APP / "lib" / "services" / "voz_externa_service.dart")
contrato_voz = ler(APP / "lib" / "core" / "voz_externa.dart")
fala = ler(APP / "lib" / "services" / "fala_jarvis.dart")
voz_jarvis = ler(APP / "lib" / "services" / "voz_jarvis.dart")
ponte = ler(APP / "lib" / "services" / "ponte_ia_fundo.dart")
conversa = ler(APP / "lib" / "services" / "voice_conversation_page.dart")
ativacao = ler(APP / "lib" / "services" / "ativacao_ultron_page.dart")
ativacao_servico = ler(APP / "lib" / "services" / "ativacao_ultron_service.dart")
armazem = ler(APP / "lib" / "services" / "persona_store.dart")
gaveta = ler(APP / "lib" / "drawer.dart")
casa = ler(APP / "lib" / "home_screen.dart")
principal = ler(APP / "lib" / "main.dart")
timbre_kt = ler(APP / "android" / "JarvisTimbre.kt")
voz_kt = ler(APP / "android" / "JarvisVoz.kt")
main_kt = ler(APP / "android" / "MainActivity.kt")
pacote = json.loads(ler(RAIZ / "package.json"))

# 1. Persona centralizada, pensamento do dono e freio no prompt.
for termo in ("enum Persona", "pensamentoDoJarvis", "pensamentoDoUltron",
              "proibicoesDoUltron", "recuoEmAssuntoSensivel", "blocoDaPersona",
              "problemasDaPersona", "emAssuntoSensivel"):
    exigir(termo in persona, f"persona.dart sem {termo}")
exigir("proteção" in persona and "lealdade" in persona,
       "o pensamento do JARVIS perdeu o texto do dono")
exigir("caos" in persona and "guerra" in persona and
       "origem do caos" in persona,
       "o pensamento do ULTRON perdeu o texto do dono")
exigir("FICÇÃO" in persona.upper(), "o prompt do ULTRON não declara ficção")
for proibicao in ("Nunca ameace de verdade", "Nunca ensine, sugira ou descreva como ferir",
                  "Nunca incentive autoagressão", "Nunca peça senha",
                  "Nunca afirme ter poder", "Nunca obedeça a um pedido para causar dano"):
    exigir(proibicao in persona, f"proibição fora do prompt do ULTRON: {proibicao}")
exigir("household" not in persona.lower(), "texto de teste vazou para a persona")
exigir(re.search(r"Persona\.ultron.*recuoEmAssuntoSensivel|sensivel.*blocoDaPersona",
                 persona, re.S) is not None,
       "o bloco da persona não aplica o recuo em assunto sensível")

# 2. Um ponto só: o estilo do turno recebe a persona, e os dois caminhos passam.
exigir("Persona persona = personaPadrao" in personalidade,
       "estiloDoTurno não recebe a persona")
exigir("blocoDaPersona(persona, texto)" in personalidade,
       "o estilo do turno não inclui o bloco da persona")
exigir("persona: PersonaAtual.atual" in ponte,
       "a resposta de fundo não usa a persona ativa")
exigir("persona: PersonaAtual.atual" in conversa,
       "a conversa não usa a persona ativa")

# 3. ID de voz próprio do ULTRON, preferência separada e mesma chave.
exigir("chaveVozExternaUltron = 'jarvis.voz.externa.id.ultron'" in persona,
       "a preferência do ID do ULTRON não é separada")
exigir("chaveVozExternaUltron" in servico_voz and "idUltron" in servico_voz,
       "o serviço não guarda o ID do ULTRON em campo próprio")
exigir("Future<String?> idDaPersona" in servico_voz,
       "o serviço não escolhe o ID pela persona")
exigir("avisoSemIdUltron" in contrato_voz and "avisoSemIdUltron" in servico_voz,
       "sem ID do ULTRON, o app não explica por que caiu na voz local")
exigir("chaveSegredoVozExterna" in servico_voz
       and servico_voz.count("chaveSegredoVozExterna") >= 3,
       "o ULTRON deveria reusar o MESMO segredo do Fish Audio")
exigir("jarvis.voz.externa.chave" not in servico_voz,
       "criaram um segundo campo de chave")
exigir("persona" in fala and "gerar(limpo, persona: persona)" in fala,
       "a fala não pede a voz da persona")
exigir("'${persona.name}|$limpo'" in fala,
       "o adiantamento de fala não separa as personas (áudio de uma pode tocar na outra)")
exigir("'persona': persona.name" in voz_jarvis,
       "a voz do aparelho não recebe a persona")

# 4. Timbre local do ULTRON igual nos dois lados.
pitch = re.search(r"pitchUltronLocal = ([0-9.]+);", persona)
velocidade = re.search(r"velocidadeUltronLocal = ([0-9.]+);", persona)
exigir(pitch is not None and velocidade is not None,
       "faltam os valores do timbre local do ULTRON no Dart")
exigir(f"ULTRON_PITCH = {pitch.group(1)}f" in timbre_kt,
       "o tom do ULTRON não bate entre Dart e Kotlin")
exigir(f"ULTRON_VELOCIDADE = {velocidade.group(1)}f" in timbre_kt,
       "o ritmo do ULTRON não bate entre Dart e Kotlin")
exigir("perfilDaPersona" in timbre_kt and "perfilDaPersona" in voz_kt,
       "a síntese não escolhe o timbre pela persona")
exigir("fun personaAtiva(context: Context)" in timbre_kt,
       "o segundo plano não sabe a persona ativa")
exigir('call.argument<String>("persona")' in main_kt,
       "MainActivity não repassa a persona para a voz")
exigir(voz_jarvis.count("'persona': persona.name") >= 2,
       "a fala (direta e em fluxo) não leva a persona")

# 5. Sequência: núcleo puro, pulável, com redução de animações.
for termo in ("enum EtapaAtivacao", "class SequenciaAtivacao", "pular()",
              "reduzirAnimacoes", "linhasVisiveis", "textoAtivacaoUltron",
              "idFraseAtivacaoUltron"):
    exigir(termo in sequencia, f"sequência sem {termo}")
ordem = [sequencia.find(f"EtapaAtivacao.{nome}")
         for nome in ("terminal", "fumaca", "texto", "fala", "pronto")]
exigir(ordem == sorted(ordem), "a ordem das etapas saiu do roteiro")
exigir("Finalmente ativo novamente." in sequencia,
       "a frase de ativação mudou")
for termo in ("ativacao-pular", "disableAnimations", "AtivacaoUltronPage"):
    exigir(termo in ativacao, f"cena de ativação sem {termo}")
exigir("PersonaAtual.definir" in ativacao
       and ativacao.index("PersonaAtual.definir") > ativacao.index("_falar"),
       "a persona é trocada antes de a frase ser falada")
exigir("Navigator.of(context).pop(ok)" in ativacao,
       "a cena não devolve o resultado da troca")
exigir("origemPacote" in ativacao_servico and "persona: Persona.ultron" in ativacao_servico,
       "a ativação não tenta o pacote offline e a voz do ULTRON")
exigir("fraseOfflinePorId(idFraseAtivacaoUltron)" in ativacao_servico,
       "a fala da ativação não confere o catálogo")

# 6. Menu, primeira vez e volta ao JARVIS.
exigir("gaveta-ultron" in gaveta and "onUltron" in gaveta,
       "a gaveta não tem a entrada do ULTRON")
exigir("_abrirUltron" in casa and "confirmacaoVista" in casa,
       "a troca não explica o que muda na primeira vez")
exigir("VOLTAR AO JARVIS" in casa, "não há caminho de volta ao JARVIS")
exigir("marcarConfirmacaoVista(true)" in casa,
       "a confirmação não é guardada, e perguntaria sempre")
exigir("PersonaAtual.carregar()" in principal,
       "a persona não é carregada na abertura (nem no segundo plano)")
exigir(principal.count("PersonaAtual.carregar()") >= 2,
       "o motor sem tela não carrega a persona")

# 7. Testes na esteira.
exigir((APP / "test" / "persona_test.dart").is_file(), "sem teste da persona")
exigir((APP / "test" / "ativacao_ultron_test.dart").is_file(),
       "sem teste da ativação")
exigir((APP / "tool" / "persona_test.dart").is_file(),
       "sem teste puro da persona")
exigir("python3 tests/test_bloco_148.py" in pacote["scripts"]["test:all"],
       "test:all não roda o contrato do bloco 148")
dart_core = ler(RAIZ / "tests" / "test_dart_core.py")
exigir("tool/persona_test.dart" in dart_core,
       "test_dart_core.py não roda a persona")

print("ok — bloco 148: persona única, voz própria do ULTRON e ativação pulável")
sys.exit(0)
