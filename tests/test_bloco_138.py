"""Bloco 138 — M2: fala sempre com economia e calibração da ativação.

Confere, no texto dos arquivos:

1. o plano de fala existe e decide voz, limite e silêncio explicado;
2. economia automática: rede móvel, bateria baixa ou modo essencial tiram a voz
   externa (que custa cota) e encurtam a fala;
3. anti-eco: microfone aberto segura a fala;
4. a fala usa o plano e nunca devolve falso sem motivo (`ultimoErro`);
5. cache local do MP3 por frase e voz, com contador de chamadas de rede;
6. a calibração falada existe (três tentativas), sugere valor e só grava com
   confirmação;
7. a palavra de ativação entende frase acentuada (“Olá Jarvis”, “Alô”);
8. o diagnóstico do motor de síntese aparece na tela, com o que fazer se faltar;
9. CHANGELOG e LEIA-ME registram o M2.

Não executa Android, Flutter nem rede: é contrato de código.
"""
from __future__ import annotations

from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
FLUTTER = RAIZ / "flutter_app"
LIB = FLUTTER / "lib"
CORE = LIB / "core"
SERVICOS = LIB / "services"


def ler(caminho: Path) -> str:
    return caminho.read_text(encoding="utf-8")


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        raise SystemExit(f"FALHOU: {mensagem}")


# 1. Plano de fala.
plano = ler(CORE / "plano_fala.dart")
for termo in ("enum VozDaFala", "class EstadoDaVoz", "class PlanoDeFala",
              "PlanoDeFala planejarFala", "RecorteDeFala recortarParaFala",
              "String chaveCacheFala"):
    exigir(termo in plano, f"plano_fala.dart sem {termo!r}")
exigir("nunca engolir a resposta em silêncio" in plano,
       "o plano não registra a regra de nunca ficar mudo")
exigir("VozDaFala.nenhuma" in plano and "aviso" in plano,
       "sem caminho de silêncio explicado")

# 2. Economia.
for termo in ("limiteFalaNormal", "limiteFalaEconomico", "limiteFalaEssencial",
              "redeMovel", "bateriaBaixa", "modoEssencial"):
    exigir(termo in plano, f"economia sem {termo!r}")
exigir("estado.externaPronta && (estado.forcarExterna || !estado.economico)" in plano,
       "a voz externa não é desligada na economia")

estado = ler(CORE / "estado_voz.dart")
for termo in ("static EstadoDaVoz atual", "microfoneAberto", "ehRedeMovel",
              "static Future<void> atualizar"):
    exigir(termo in estado, f"estado_voz.dart sem {termo!r}")
exigir("wifi" in estado and "4g" in estado, "rede móvel não reconhece Wi-Fi/4G")

# 3. Anti-eco e 4. uso do plano na fala.
fala = ler(SERVICOS / "fala_jarvis.dart")
for termo in ("planejarFala(", "recortarParaFala(", "microfoneAberto",
              "VozDaFala.aparelho", "ultimaVoz", "EstadoVoz.atual"):
    exigir(termo in fala, f"fala_jarvis.dart sem {termo!r}")
exigir(fala.count("planejarFala(") >= 2,
       "falar e falarEmFluxo não passam os dois pelo plano")
exigir("A voz do aparelho não iniciou" in fala,
       "falha da voz do aparelho não é explicada")
exigir("ultimoErro = plano.aviso" in fala,
       "quando nada fala, o motivo não é guardado")

# 5. Cache da voz externa.
externa = ler(SERVICOS / "voz_externa_service.dart")
for termo in ("chamadasRede", "acertosCache", "_lerCache", "_gravarCache",
              "maximoCache", "validadeCache", "chaveCacheFala("):
    exigir(termo in externa, f"voz_externa_service.dart sem {termo!r}")
exigir("acertosCache++" in externa and "chamadasRede++" in externa,
       "contadores do cache não são incrementados")
exigir("await _gravarCache(chaveCache, resposta.bodyBytes)" in externa,
       "áudio gerado não entra no cache")

# 6. Calibração falada.
calibracao = ler(CORE / "calibracao_ativacao.dart")
for termo in ("class CalibracaoAtivacao", "registrar(", "sugerida",
              "tentativasPadrao = 3", "mudaAlgo"):
    exigir(termo in calibracao, f"calibracao_ativacao.dart sem {termo!r}")
exigir("microfone" in calibracao,
       "calibração sem o caso em que não é limiar (microfone)")

kws = ler(SERVICOS / "kws_settings_page.dart")
for termo in ("CalibracaoAtivacao(", "calibracao-iniciar", "calibracao-etapa",
              "calibracao-resultado", "calibracao-aplicar", "_escutarTentativa",
              "commandBus.listen", "definirSensibilidade(valor)",
              "diagnostico-voz", "_lerVoz"):
    exigir(termo in kws, f"kws_settings_page.dart sem {termo!r}")
exigir("evento.type == 'wake'" in kws,
       "a calibração não escuta a ativação de verdade")
exigir("_registrarTentativa(false)" in kws,
       "tentativa sem ativação não é contada como falha")

# 7. Palavra de ativação e acento.
hotword = ler(CORE / "hotword_portugues.dart")
exigir("static String semAcento" in hotword, "hotword sem normalização de acento")
exigir("semAcento(bruto)" in hotword,
       "nomeAmigavel não usa a normalização de acento")

# 8. Diagnóstico de voz na tela.
exigir("Voz do aparelho pronta" in kws and "Voz do aparelho indisponível" in kws,
       "tela sem o estado do motor de síntese")
exigir("Google TTS" in kws, "sem instrução de como resolver a voz ausente")

# 9. Economia ligada na conversa e testes.
conversa = ler(SERVICOS / "voice_conversation_page.dart")
exigir("EstadoVoz.atualizar" in conversa,
       "a conversa não atualiza bateria/rede para a economia")
exigir("_lerEstadoDoAparelho" in conversa, "sem leitura do estado do aparelho")
teste = ler(FLUTTER / "test" / "plano_fala_test.dart")
for termo in ("planejarFala", "recortarParaFala", "CalibracaoAtivacao",
              "semAcento", "ehRedeMovel"):
    exigir(termo in teste, f"teste puro da voz sem {termo!r}")

historico = ler(RAIZ / "CHANGELOG.md")
exigir("economia" in historico.split("## 1.111.0")[0],
       "CHANGELOG da 2.0.0 sem a economia da voz")
leia = ler(RAIZ / "LEIA-ME.md")
exigir("calibra" in leia.split("## 1.111.0")[0].lower(),
       "LEIA-ME sem a calibração da ativação")

print("ok — bloco 138: fala sempre com economia, cache de voz e calibração "
      "da ativação")
