#!/usr/bin/env python3
"""Contrato da Fase 2 — blocos 2A (KWS mais forte), 2B (locutor) e 2F (métricas).

2A — KWS mais forte:
1. `JarvisKwsEngine` tem pré-roll de 400 ms (4 blocos), vida máxima de 10 min
   e teto de falhas seguidas (5) que pedem reciclagem limpa (`onRecycle`);
2. o boosting do ULTRON soma 0,4 à pontuação das palavras (teto 2,5) sem
   tocar em `limiarPara`/`pontuacaoPalavra` (contrato da Fase 1 preservado);
3. `KwsForegroundService` usa `BOOSTING_EXTRA_ULTRON = 0.4f`, `pontuacaoDoModo`,
   agenda a reciclagem a cada 10 min, conta `reciclagens`/`ultimaReciclagem` e
   NUNCA recicla com comando ativo ou em andamento;
4. `MainActivity.statusMap()` expõe `pontuacao`, `reciclagens`,
   `ultimaReciclagem` e `vidaDoMotorMs`; `KwsStatus` lê os campos com padrões
   seguros para mapas antigos; a tela mostra a pontuação e a reciclagem;
5. o Dart espelha o Kotlin: `boostingExtraUltron = 0.4`, teto 2,5 e
   `AtivacaoSensibilidade.pontuacaoDoModo`.

2F — Métricas e diagnóstico de escuta:
6. `core/medicao_escuta.dart` é puro e guarda só números/horários (sem texto de
   fala), com p50/p95, janela de 7 dias, teto de 500 amostras, recusa do
   locutor e engano marcável;
7. `medicao_escuta_store.dart` usa a chave `jarvis.escuta.medicao`;
8. `KwsController` cronometra wake → transcrição e grava a amostra, inclusive
   em erro, sem gravar o texto falado;
9. o cartão `DiagnosticoEscutaCard` aparece na tela de ativação com marcação de
   engano e limpeza;
10. os testes Dart puros novos entram em `tests/test_dart_core.py` e este
    contrato roda no `test:all`.

2B — Reconhecimento de locutor:
11. a sonda do AAR 1.13.8 confirmou `SpeakerEmbeddingExtractor`; o modelo
    `3dspeaker_speech_campplus_sv_zh_en_16k-common_advanced.onnx` (Apache-2.0)
    tem nome e SHA-256 iguais em Kotlin, Dart e no script de download;
12. `JarvisLocutor` calcula o vetor no aparelho, cifra com Android Keystore
    (AES-256-GCM), expõe `cadastrar`, `esquecer`, `verificar`, `comparar` e
    não guarda vetor em backup/exportação;
13. o serviço só verifica o locutor quando está ligado e há perfil, antes do
    tom e do acordar; diferente/inconclusivo descarta sem tocar tom e registra
    `locutor_rejeitado`; ação de risco recusa quando a voz não foi reconhecida;
14. "Minha voz" (Dart) tem consentimento, 3 frases, teste, limiar seguro,
    "esquecer" e aviso de que não é autenticação; o canal é
    `com.jarvis.nova/locutor`.

2C — Identificação entre pessoas:
15. `Pessoa.vetorDeVoz` é só referência local e NÃO entra no JSON exportado
    (`paraJson`) nem no backup; o vínculo local fica em chave à parte;
16. `identificarEntrePessoas` é puro e devolve desconhecida em empate, margem
    curta, limiar não atingido ou perfil ausente;
17. `JarvisLocutor` compara com perfis por pessoa (`compararComPerfis`,
    "nao_informado" sem perfil) e o serviço guarda quem falou no disparo;
18. o registro de disparos ganha `locutor`/`margem` com migração tolerante e o
    cartão mostra "quem falou" e alterna "identificar pessoas"; desligado,
    nenhum nome aparece;
19. Pessoas tem botão opcional "Cadastrar voz desta pessoa" (3 frases) e
    "Remover voz"; privacidade das fichas continua verde.

2D — Detector híbrido do ULTRON:
20. `PortaoDeEnergia` é puro (RMS adaptativo, `abriu`, `fechou`, `temFala`,
    `silencioMs`) e `JarvisDetectorHibrido` orquestra anel de pré-roll 2 s,
    captura até 1,2 s de silêncio, ASR local, `GrafiasUltron.aceita` e locutor
    antes de `onCandidato(texto, grafia)`;
21. `grafias_ultron.dart` espelha as grafias do Kotlin, aceita por distância de
    edição ≤ 1 em alvo ≥ 5 letras e rejeita Jarvis, ultravioleta, elétrico e
    elétron;
22. a chave `jarvis.escuta.hibrida` tem padrão `desligado`, só o modo escolhido
    usa o híbrido, nada sai do aparelho e falha/ausência do modelo cai para o
    KWS com aviso (nunca fica surdo);
23. `EscutaHibridaService` e o cartão da tela de ativação ligam/desligam,
    explicam o custo de bateria e mostram último candidato e tempo de decisão;
    o teste de 20 s usa o caminho escolhido.
"""

from __future__ import annotations

import json
import re
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"
LIB = APP / "lib"
TESTES = RAIZ / "tests"

falhas: list[str] = []


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        falhas.append(mensagem)


def ler(caminho: Path) -> str:
    if not caminho.is_file():
        falhas.append(f"{caminho.relative_to(RAIZ)} não encontrado")
        return ""
    return caminho.read_text(encoding="utf-8")


# ---------------------------------------------------------------- 2A
java = ler(RAIZ / "JarvisKwsEngine.java")
for termo, desc in (
    ("static final int PREROLL_MS = 400;", "PREROLL_MS = 400"),
    ("static final int PREROLL_BLOCOS = 4;", "PREROLL_BLOCOS = 4"),
    ("static final long VIDA_MAX_MS = 10 * 60_000L;", "VIDA_MAX_MS = 10 min"),
    ("static final int MAX_FALHAS_RECICLAGEM = 5;", "MAX_FALHAS_RECICLAGEM = 5"),
    ("static final float PONTUACAO_MAXIMA = 2.5f;", "teto 2,5 da pontuação"),
    ("static float pontuacaoComExtra(int sensibilidade, float extra)",
     "pontuacaoComExtra no motor"),
    ("enviarPreRoll(kws, kwsStream)", "pré-roll reenviado ao stream novo"),
    ("guardarNoPreRoll(frame)", "bloco guardado no anel de pré-roll"),
    ("default void onRecycle(String motivo)", "callback de reciclagem limpa"),
    ("listener.onRecycle(motivo)", "laço avisa a reciclagem"),
    ('reciclar("tempo")', "reciclagem por vida máxima"),
    ("falhasSeguidas >= MAX_FALHAS_RECICLAGEM",
     "falhas seguidas pedem reciclagem"),
):
    exigir(termo in java, f"JarvisKwsEngine.java sem {desc}")

# Fase 1 preservada: limiar e pontuação base não mudaram de faixa.
for termo in ("if (s >= 85) return 0.20f;", "if (s >= 70) return 0.25f;",
              "if (s >= 45) return 0.33f;", "if (s >= 20) return 0.42f;",
              "return 0.50f;"):
    exigir(termo in java, f"limiarPara mudou: falta {termo!r}")
for termo in ("if (s >= 85) return 2.0f;", "if (s >= 70) return 1.8f;",
              "return 1.5f;"):
    exigir(termo in java, f"pontuacaoPalavra mudou: falta {termo!r}")
exigir("config.setKeywordsThreshold(keywordThreshold)" in java,
       "limiar não é mais aplicado ao KWS")
exigir("setKeywordsScore(pontuacaoPalavra(sensibilidade))" in java,
       "caminho sem boosting perdeu a pontuação base da Fase 1")
exigir("setKeywordsScore(pontuacaoComExtra(sensibilidade, extraPontuacao))" in java,
       "motor não aplica o boosting do modo")

kotlin = ler(APP / "android" / "KwsForegroundService.kt")
principal = ler(APP / "android" / "MainActivity.kt")
for termo, desc in (
    ("const val BOOSTING_EXTRA_ULTRON = 0.4f", "BOOSTING_EXTRA_ULTRON = 0.4f"),
    ("fun pontuacaoDoModo(context: Context): Float", "pontuacaoDoModo no serviço"),
    ("fun reciclagens() = reciclagens", "contador de reciclagens exposto"),
    ("fun ultimaReciclagem() = ultimaReciclagem",
     "última reciclagem exposta"),
    ("fun vidaDoMotorMs(): Long", "vida do motor exposta"),
    ("fun agendarReciclagem(", "reciclagem agendada"),
    ("handler.postDelayed(tarefa, atrasoMs)", "reciclagem via postDelayed"),
    ("fun reciclarMotor(motivo: String)", "reciclagem do motor"),
    ("JarvisKwsEngine.VIDA_MAX_MS", "usa a vida máxima do motor"),
    ("override fun onRecycle(motivo: String)", "serviço recebe onRecycle"),
    ("pontuacaoDoModo(applicationContext)", "serviço passa a pontuação ao motor"),
):
    exigir(termo in kotlin, f"KwsForegroundService.kt sem {desc}")

# Reciclagem nunca rouba o microfone de um comando em andamento.
trecho_recicla = kotlin.split("private fun reciclarMotor(motivo: String)")[1][:700]
exigir("if (comandoAtivo || comandoEmAndamento)" in trecho_recicla,
       "reciclarMotor pode reciclar durante um comando")
exigir("agendarReciclagem(2_000L)" in trecho_recicla,
       "reciclagem durante comando não é reagendada")
exigir("falhasMotor" not in trecho_recicla,
       "reciclagem limpa não pode contar como falha do motor")
# Disparo aceito zera a contagem de falhas.
detect = kotlin.split("if (!aceitaNoModo(applicationContext, keyword)) return")[1].split("override fun onError")[0]
exigir("falhasMotor = 0" in detect,
       "disparo aceito não zera falhasMotor")

for termo in ('"pontuacao" to KwsForegroundService.pontuacaoDoModo(this).toDouble()',
              '"reciclagens" to KwsForegroundService.reciclagens()',
              '"ultimaReciclagem" to KwsForegroundService.ultimaReciclagem()',
              '"vidaDoMotorMs" to KwsForegroundService.vidaDoMotorMs()'):
    exigir(termo in principal, f"statusMap() sem {termo!r}")

sens = ler(LIB / "core" / "ativacao_sensibilidade.dart")
for termo in ("static const double boostingExtraUltron = 0.4;",
              "static const double pontuacaoMaxima = 2.5;",
              "static double pontuacaoDoModo(Persona persona, int valor)"):
    exigir(termo in sens, f"ativacao_sensibilidade.dart sem {termo!r}")
exigir("import 'persona.dart';" in sens,
       "ativacao_sensibilidade.dart não importa persona.dart")
exigir(re.search(r"static double pontuacaoDoModo\(Persona persona, int valor\)",
                 sens) is not None, "pontuacaoDoModo ausente")

ponte = ler(LIB / "services" / "kws_bridge.dart")
for termo in ("final double pontuacao;", "final int reciclagens;",
              "final int ultimaReciclagem;", "final int vidaDoMotorMs;"):
    exigir(termo in ponte, f"KwsStatus sem o campo {termo!r}")
exigir("this.pontuacao = 1.8," in ponte, "padrão seguro de pontuação ausente")
exigir("map['reciclagens'] is num" in ponte, "KwsStatus não lê reciclagens")
tela = ler(LIB / "services" / "kws_settings_page.dart")
exigir("Pontuação das palavras:" in tela,
       "diagnóstico da tela não mostra a pontuação")
exigir("reciclagens do detector:" in tela,
       "diagnóstico da tela não mostra as reciclagens")
exigir("ValueKey('diagnostico-escuta-kws')" in tela,
       "diagnóstico KWS sem chave estável")

# ---------------------------------------------------------------- 2F
medicao = ler(LIB / "core" / "medicao_escuta.dart")
for termo, desc in (
    ("class AmostraDaEscuta", "AmostraDaEscuta"),
    ("class ResumoDaEscuta", "ResumoDaEscuta"),
    ("class MedicaoDaEscuta", "MedicaoDaEscuta"),
    ("static const int limite = 500;", "teto de 500 amostras"),
    ("static const Duration janela = Duration(days: 7);", "janela de 7 dias"),
    ("final int? p50Ms;", "p50 (em ResumoDaEscuta)"),
    ("_percentil(duracoes, 50)", "p50 calculado"),
    ("_percentil(duracoes, 95)", "p95 calculado"),
    ("double? get taxaDeRecusa", "taxa de recusa do locutor"),
    ("static MedicaoDaEscuta sanear(", "saneamento de JSON"),
):
    exigir(termo in medicao, f"medicao_escuta.dart sem {desc}")

# Só números e horários: nenhum campo de texto falado no mapa gravado.
mapa_campos = re.findall(r"'([a-zA-Z]+)':", medicao.split("Map<String, Object?> paraJson()")[1].split("};")[0])
for proibido in ("texto", "fala", "transcricao", "textoFalado"):
    exigir(proibido not in mapa_campos,
           f"métrica paraJson não pode guardar {proibido!r}: {mapa_campos}")
for esperado in ("momento", "persona", "motor", "duracaoMs", "resultado",
                 "sensibilidade", "limiar", "pontuacao", "reciclagens",
                 "locutor", "engano"):
    exigir(esperado in mapa_campos,
           f"métrica paraJson sem o campo {esperado!r}")

store = ler(LIB / "services" / "medicao_escuta_store.dart")
exigir("static const String chave = 'jarvis.escuta.medicao';" in store,
       "chave de armazenamento da medição da escuta fora do contrato")
exigir("Future<MedicaoDaEscuta> registrar(AmostraDaEscuta amostra)" in store,
       "store sem registrar amostra")
exigir("marcarUltimoComoEngano" in store, "store sem marcar engano")
exigir("Future<void> limpar()" in store, "store sem limpar")

controlador = ler(LIB / "services" / "kws_controller.dart")
exigir("_medicao.registrar(AmostraDaEscuta(" in controlador,
       "controlador não grava amostra de escuta")
exigir("_inicioEscuta = DateTime.now();" in controlador,
       "controlador não cronometra o wake")
exigir("unawaited(_registrarEscuta(resultado: 'ok'))" in controlador,
       "transcrição concluída não gera amostra ok")
exigir("unawaited(_registrarEscuta(resultado: 'erro'))" in controlador,
       "erro de transcrição não gera amostra de erro")
trecho_registro = controlador.split("Future<void> _registrarEscuta(")[1][:1400]
exigir("event.text" not in trecho_registro and "event.message" not in trecho_registro,
       "métrica da escuta não pode gravar texto falado ou mensagem")
exigir("_status.pontuacao" in trecho_registro and "_status.reciclagens" in trecho_registro,
       "amostra não guarda pontuação/reciclagens vigentes")

cartao = ler(LIB / "services" / "diagnostico_escuta_card.dart")
for termo in ("ValueKey('diagnostico-escuta-card')",
              "ValueKey('diagnostico-escuta-engano')",
              "ValueKey('diagnostico-escuta-limpar')",
              "ValueKey('diagnostico-escuta-resumo')"):
    exigir(termo in cartao, f"DiagnosticoEscutaCard sem {termo!r}")
exigir("Nenhum áudio ou texto" in cartao,
       "cartão não avisa que não guarda áudio/texto falado")
exigir("import 'diagnostico_escuta_card.dart';" in tela and
       "const DiagnosticoEscutaCard()" in tela,
       "tela de ativação não inclui o cartão de métricas da escuta")

# ---------------------------------------------------------------- Testes e esteira
pacote = json.loads(ler(RAIZ / "package.json"))
test_all = pacote.get("scripts", {}).get("test:all", "")
exigir("tests/test_fase_2.py" in test_all,
       "tests/test_fase_2.py precisa rodar em npm run test:all")

dart_core = ler(TESTES / "test_dart_core.py")
exigir("tool/medicao_escuta_test.dart" in dart_core,
       "teste puro medicao_escuta_test.dart fora de tests/test_dart_core.py")

for caminho in (
    APP / "tool" / "ativacao_sensibilidade_test.dart",
    APP / "tool" / "medicao_escuta_test.dart",
    APP / "test" / "diagnostico_escuta_card_test.dart",
    APP / "test" / "kws_bridge_test.dart",
):
    exigir(caminho.is_file(), f"{caminho.relative_to(RAIZ)} ausente")

dart_sens = ler(APP / "tool" / "ativacao_sensibilidade_test.dart")
exigir("pontuacaoDoModo(Persona.ultron, 75)" in dart_sens,
       "teste Dart sem o boosting do ULTRON")
dart_med = ler(APP / "tool" / "medicao_escuta_test.dart")
exigir("resumo.p50Ms == 300" in dart_med and "resumo.p95Ms == 500" in dart_med,
       "teste Dart de p50/p95 ausente")


# ---------------------------------------------------------------- 2B
locutor_kt = ler(APP / "android" / "JarvisLocutor.kt")
for termo, desc in (
    ("class JarvisLocutor", "JarvisLocutor"),
    ("SpeakerEmbeddingExtractor", "SpeakerEmbeddingExtractor do AAR"),
    ("SpeakerEmbeddingExtractorConfig", "config do extrator"),
    ("3dspeaker_speech_campplus_sv_zh_en_16k-common_advanced.onnx",
     "nome do modelo de locutor"),
    ("53cab20ba8f2eb2f6e2d89ecc18e88ef3222169b61b4419cbc13666744a4574b",
     "SHA-256 do modelo de locutor"),
    ("Apache-2.0", "licença registrada"),
    ("AndroidKeyStore", "chave no Android Keystore"),
    ("AES/GCM/NoPadding", "cifra do vetor"),
    ("fun cadastrar(amostras: List<FloatArray>): Boolean", "cadastro de amostras"),
    ("fun esquecer()", "esquecer o vetor"),
    ("fun verificar(pcm: ShortArray, taxa: Int): ResultadoLocutor",
     "verificação por PCM"),
    ("fun disponivel(): Boolean", "disponível"),
    ("fun temPerfil(): Boolean", "tem perfil"),
    ("fun estado(): LocutorEstado", "estado"),
    ("fun definirLimiar(valor: Float): Float", "limiar"),
    ("fun comparar(vetorA: FloatArray?, vetorB: FloatArray?): Float",
     "comparação cosseno"),
    ("fun capturarFraseMapa()", "captura de frase para cadastro"),
    ("textoConsentimento", "texto de consentimento"),
    ("textoEsquecer", "texto de esquecer"),
    ("enum class ResultadoLocutor { COMPATIVEL, DIFERENTE, INCONCLUSIVO, DESLIGADO }",
     "três estados + desligado"),
):
    exigir(termo in locutor_kt, f"JarvisLocutor.kt sem {desc}")

exigir("static short[] trechoParaLocutor()" in java,
       "motor KWS sem o trecho de pré-roll para o locutor")

# Serviço: verifica somente com locutor ligado e perfil, antes do tom.
bloco_detect = kotlin.split("override fun onDetected(keyword: String)")[1].split("override fun onError")[0]
exigir("JarvisLocutor.ligadoDe(applicationContext)" in bloco_detect and
       "temPerfil()" in bloco_detect, "serviço não condiciona a verificação ao locutor ligado/perfil")
exigir("trechoParaLocutor()" in bloco_detect, "serviço não pega o trecho do pré-roll")
exigir(".verificar(trechoLocutor, JarvisKwsEngine.SAMPLE_RATE)" in bloco_detect,
       "serviço não verifica o trecho")
idx_verify = bloco_detect.find(".verificar(trechoLocutor")
idx_reject = bloco_detect.find("Disparo rejeitado pelo locutor")
idx_tone = bloco_detect.find("tocarConfirmacao()")
exigir(0 <= idx_verify < idx_reject < idx_tone,
       "verificação do locutor precisa vir antes do tom e do descarte sem acordar")
exigir("return@post" in bloco_detect[idx_reject:idx_tone],
       "descarte do locutor não interrompe o disparo antes do tom")
exigir("MainActivity.emitWake" not in bloco_detect[:idx_tone],
       "disparo rejeitado pelo locutor ainda acorda o app")
exigir('"locutor_rejeitado"' in bloco_detect,
       "serviço não registra o disparo rejeitado pelo locutor")
exigir("scheduleRearme(400L)" in bloco_detect,
       "serviço não volta a ouvir depois do descarte")
exigir("ultimoResultadoLocutor" in kotlin and "recusasLocutor" in kotlin,
       "serviço não expõe resultado/recusas do locutor")
exigir("JarvisLocutor(applicationContext).permiteAcaoDeRisco()" in kotlin,
       "serviço não protege ação de risco com o locutor")
exigir("Não reconheci sua voz para essa ação." in kotlin,
       "serviço sem resposta de recusa do locutor na ação de risco")
for termo in ("\"com.jarvis.nova/locutor\"", "\"capturar\"", "\"cadastrar\"",
              "\"esquecer\"", "\"definirLimiar\"", "\"testar\"",
              "\"locutor\" to KwsForegroundService.ultimoResultadoLocutor()"):
    exigir(termo in principal, f"MainActivity.kt sem {termo!r}")

# Dart puro do locutor e serviço.
dart_loc = ler(LIB / "core" / "locutor.dart")
for termo, desc in (
    ("enum ResultadoLocutor { compativel, diferente, inconclusivo, desligado }",
     "enum ResultadoLocutor"),
    ("class RegraLocutor", "RegraLocutor"),
    ("static const double limiarPadrao = 0.62;", "limiar padrão 0,62"),
    ("static const double limiarMinimo = 0.35;", "limiar mínimo"),
    ("static const double limiarMaximo = 0.90;", "limiar máximo"),
    ("static const double margemMinima = 0.08;", "margem mínima 0,08"),
    ("static const int frasesCadastro = 3;", "3 frases de cadastro"),
    ("static double? cosseno(List<double> a, List<double> b)", "cosseno"),
    ("static ResultadoLocutor decidir(", "decisão pela margem"),
    ("static const String consentimento", "consentimento"),
    ("static const String textoEsquecer", "texto de esquecer"),
    ("não é autenticação", "aviso de não autenticação"),
    ("3dspeaker_speech_campplus_sv_zh_en_16k-common_advanced.onnx", "modelo"),
    ("53cab20ba8f2eb2f6e2d89ecc18e88ef3222169b61b4419cbc13666744a4574b",
     "SHA-256 do modelo"),
):
    exigir(termo in dart_loc, f"locutor.dart sem {desc}")
exigir("3dspeaker_speech_campplus_sv_zh_en_16k-common_advanced.onnx" in locutor_kt, "nome do modelo diverge entre Dart e Kotlin")
exigir("53cab20ba8f2eb2f6e2d89ecc18e88ef3222169b61b4419cbc13666744a4574b" in locutor_kt,
       "SHA do modelo diverge entre Dart e Kotlin")

loc_serv = ler(LIB / "services" / "locutor_service.dart")
for termo, desc in (
    ("class LocutorService implements LocutorGateway", "LocutorService"),
    ("com.jarvis.nova/locutor", "canal do locutor"),
    ("static const String chaveLigado = 'jarvis.locutor.ligado';", "pref ligado"),
    ("static const String chaveLimiar = 'jarvis.locutor.limiar';", "pref limiar"),
    ("Future<LocutorEstado> ler()", "ler estado"),
    ("Future<CapturaDeFrase> capturarFrase()", "capturar frase"),
    ("Future<LocutorEstado> cadastrar()", "cadastrar"),
    ("Future<LocutorEstado> esquecer()", "esquecer"),
    ("Future<TesteDeLocutor> testar()", "testar"),
    ("MissingPluginException", "canal ausente honesto"),
    ("disponivel: false", "não finge disponível sem canal"),
    ("temPerfil: false", "não finge perfil sem canal"),
):
    exigir(termo in loc_serv, f"locutor_service.dart sem {desc}")

minha_voz = ler(LIB / "services" / "minha_voz_page.dart")
for termo, desc in (
    ("ValueKey('minha-voz-aviso')", "aviso visível"),
    ("ValueKey('minha-voz-consentimento')", "consentimento"),
    ("ValueKey('minha-voz-cadastrar')", "cadastro em frases"),
    ("ValueKey('minha-voz-testar')", "teste falado"),
    ("ValueKey('minha-voz-resultado')", "resultado com margem"),
    ("ValueKey('minha-voz-limiar')", "limiar"),
    ("ValueKey('minha-voz-esquecer')", "esquecer"),
    ("RegraLocutor.avisoNaoAutenticacao", "texto de não autenticação"),
    ("RegraLocutor.textoEsquecer", "texto de esquecer"),
    ("_consentiu && disponivel", "cadastro bloqueado sem consentimento"),
    ("gateway.cadastrar()", "chama o canal ao concluir as 3 frases"),
    ("gateway.esquecer()", "chama o canal ao esquecer"),
):
    exigir(termo in minha_voz, f"minha_voz_page.dart sem {desc}")
exigir("MinhaVozPage" in tela and "ValueKey('abrir-minha-voz')" in tela,
       "KwsSettingsPage sem acesso a Minha voz")

# Privacidade: vetor fora de backup/exportação e sem rede.
backup_core = ler(LIB / "core" / "backup.dart")
exigir("locutor" not in backup_core.split("prefixosDePreferencia")[1].split("];")[0],
       "preferência de locutor não pode entrar nos prefixos de backup")
exigir("jarvis_locutor" not in ler(LIB / "services" / "backup_service.dart"),
       "backup do Flutter não deve tocar no arquivo nativo do locutor")
for proibido in ("package:http", "package:dio", "http://", "https://"):
    exigir(proibido not in locutor_kt and proibido not in loc_serv,
           f"locutor não pode usar rede ({proibido})")

# Sonda, script, licença e esteira.
script_loc = ler(RAIZ / "tools" / "baixar_modelo_locutor.py")
for termo, desc in (
    ("3dspeaker_speech_campplus_sv_zh_en_16k-common_advanced.onnx", "URL do modelo"),
    ("53cab20ba8f2eb2f6e2d89ecc18e88ef3222169b61b4419cbc13666744a4574b", "SHA-256"),
    ("Apache-2.0", "licença"),
    ("locutor.onnx", "arquivo destino"),
    ("src\" / \"main\" / \"assets\" / \"locutor\"", "pasta de assets"),
):
    exigir(termo in script_loc, f"tools/baixar_modelo_locutor.py sem {desc}")
licencas = ler(RAIZ / "docs" / "LICENCAS-DOS-MODELOS.md")
exigir("Apache-2.0" in licencas and "3dspeaker_speech_campplus_sv_zh_en_16k-common_advanced.onnx" in licencas,
       "licença do modelo de locutor não registrada em docs/")
prep = ler(APP / "tool" / "prepare_android_kws.py")
exigir('"JarvisLocutor.kt"' in prep, "prepare_android_kws.py não copia JarvisLocutor.kt")
exigir("src/main/assets/locutor/locutor.onnx" in prep,
       "prepare_android_kws.py não exige o modelo de locutor")
for wf in (".github/workflows/ci.yml", ".github/workflows/flutter-release-apk.yml",
           ".github/workflows/flutter-native.yml", ".github/workflows/flutter-apk-teste.yml",
           ".github/workflows/flutter-ci.yml"):
    exigir("baixar_modelo_locutor.py" in ler(RAIZ / wf),
           f"{wf} não baixa o modelo de locutor")

for caminho in (
    APP / "tool" / "locutor_test.dart",
    APP / "test" / "minha_voz_page_test.dart",
    APP / "test" / "locutor_service_test.dart",
):
    exigir(caminho.is_file(), f"{caminho.relative_to(RAIZ)} ausente")
exigir("tool/locutor_test.dart" in dart_core,
       "teste puro locutor_test.dart fora de tests/test_dart_core.py")
exigir((RAIZ / "docs" / "relatorios" / "2026-12-23_fase-2-escuta-2b-locutor.md").is_file(),
       "relatório desta entrega de 2B ausente")

exigir((RAIZ / "docs" / "relatorios" / "2026-12-23_fase-2-escuta-2a-e-2f.md").is_file(),
       "relatório desta entrega ausente")


# ---------------------------------------------------------------- 2C
pessoas_core = ler(LIB / "core" / "pessoas.dart")
for termo, desc in (
    ("final String? vetorDeVoz;", "campo vetorDeVoz na Pessoa"),
    ("IdentificacaoEntrePessoas identificarEntrePessoas(", "identificarEntrePessoas"),
    ("class IdentificacaoEntrePessoas", "resultado da identificação"),
    ("'desconhecida'", "resposta explícita desconhecida"),
):
    exigir(termo in pessoas_core, f"pessoas.dart sem {desc}")
trecho_json = pessoas_core.split("Map<String, Object?> paraJson()")[1].split("static Pessoa? deJson")[0]
exigir("vetorDeVoz" not in trecho_json,
       "vetorDeVoz não pode entrar no JSON exportado da ficha")
exigir("vec" not in trecho_json and "'id': id," in trecho_json,
       "paraJson perdeu campos básicos")
exigir("vetorDeVoz: null" in pessoas_core,
       "deJson deve ignorar vetorDeVoz (voz não vem de backup)")
exigir("regra pura" in pessoas_core.lower() or "Regra pura" in pessoas_core,
       "identificarEntrePessoas sem comentário de regra")

pessoas_store = ler(LIB / "services" / "pessoas_store.dart")
exigir("static const chaveVoz = 'jarvis.pessoas.voz.v1';" in pessoas_store,
       "vínculo de voz sem chave local à parte")
exigir("vincularVoz" in pessoas_store and "desvincularVoz" in pessoas_store,
       "store sem vínculo/remoção local de voz")
exigir("lerVozes" in pessoas_store, "store sem leitura do mapa de vozes")
exigir("shared_preferences" not in pessoas_store and "shared_preferences" not in pessoas_core,
       "fichas/voz não podem usar shared_preferences (privacidade das fichas)")

backup_prefixos = backup_core.split("prefixosDePreferencia")[1].split("];")[0]
exigir("pessoas" not in backup_prefixos and "pessoas.voz" not in backup_prefixos,
       "vínculo de voz não pode entrar nos prefixos de backup")
exigir("chaveVoz" not in ler(LIB / "services" / "backup_service.dart") and
       "pessoas.voz" not in ler(LIB / "services" / "backup_service.dart"),
       "backup do Flutter não deve tocar no vínculo de voz das pessoas")

ident_store = ler(LIB / "services" / "identificar_pessoas_store.dart")
for termo, desc in (
    ("static const String chave = 'jarvis.pessoas.identificarVoz';", "chave do interruptor"),
    ("static const String chaveNativa = 'flutter.jarvis.pessoas.identificarVoz';",
     "chave nativa do interruptor"),
    ("static bool ativoAgora = true;", "padrão ligado em memória"),
    ("Future<bool> carregar()", "leitura do interruptor"),
    ("Future<bool> definir(bool ligado)", "gravação do interruptor"),
):
    exigir(termo in ident_store, f"identificar_pessoas_store.dart sem {desc}")

for termo, desc in (
    ("fun compararComPerfis(", "compararComPerfis no Kotlin"),
    ('"nao_informado"', "resposta 'não informado' sem perfil"),
    ("fun identificarPessoa(", "decisão da pessoa no Kotlin"),
    ("fun identificarPessoaNoDisparo(", "identificação no disparo"),
    ("fun perfisDeVoz()", "perfis de voz por pessoa"),
    ("fun cadastrarPerfilPessoa(", "cadastro de voz da pessoa"),
    ("fun removerPerfilPessoa(", "remoção de voz da pessoa"),
    ("fun pessoasComVoz()", "lista de pessoas com voz"),
    ("CHAVE_IDENTIFICAR_PESSOAS", "preferência nativa do interruptor"),
    ("identificarPessoasLigado(context)", "descrição honesta com o interruptor"),
):
    exigir(termo in locutor_kt, f"JarvisLocutor.kt sem {desc}")
exigir("implementarPessoas" not in locutor_kt, "placeholder inesperado no locutor")
exigir("perfil_" in locutor_kt and "removePrefix(PREFIXO_PERFIL)" in locutor_kt,
       "perfis de pessoas não usam chave própria prefixada")

exigir("identificarPessoaNoDisparo(" in kotlin,
       "serviço não identifica quem falou no disparo")
exigir("ResultadoLocutor.COMPATIVEL" in kotlin and
       "identificacaoPessoa[\"informado\"] == true" in kotlin,
       "identificação entre pessoas deve depender do disparo compatível/informado")
exigir("ultimoLocutorPessoa" in kotlin and "ultimoLocutorMargem" in kotlin,
       "serviço não expõe quem falou/margem")
exigir("identificarPessoasLigado(context)" in locutor_kt,
       "regra do interruptor ausente")

for termo in ('"locutorPessoa" to KwsForegroundService.ultimoLocutorPessoa()',
              '"locutorMargem" to KwsForegroundService.ultimoLocutorMargem()',
              '"cadastrarPessoa"', '"removerVozPessoa"'):
    exigir(termo in principal, f"MainActivity.kt sem {termo!r}")

reg_core = ler(LIB / "core" / "registro_ativacao.dart")
for termo, desc in (
    ("this.locutor = ''", "campo locutor no disparo"),
    ("this.margem,", "campo margem no disparo"),
    ("quemFalouTexto", "texto de quem falou"),
    ("'locutor': locutor,", "locutor no mapa gravado"),
    ("'margem': margem,", "margem no mapa gravado"),
):
    exigir(termo in reg_core, f"registro_ativacao.dart sem {desc}")

bridge = ler(LIB / "services" / "kws_bridge.dart")
exigir("locutorPessoa" in bridge and "locutorMargem" in bridge,
       "KwsStatus sem locutorPessoa/locutorMargem")

controlador = ler(LIB / "services" / "kws_controller.dart")
exigir("IdentificarPessoasStore.ativoAgora" in controlador and
       "locutor: locutor" in controlador and "margem: margem" in controlador,
       "KwsController não registra quem falou/margem respeitando o interruptor")
exigir("if (IdentificarPessoasStore.ativoAgora)" in controlador,
       "KwsController precisa checar o interruptor antes de consultar quem falou")

cartao = ler(LIB / "services" / "disparos_ativacao_card.dart")
for termo, desc in (
    ("ValueKey('disparos-identificar-pessoas')", "interruptor identificar pessoas"),
    ("if (!_identificarLigado) return '';", "desligado esconde quem falou"),
    ("quemFalouTexto", "mostra quem falou"),
):
    exigir(termo in cartao, f"disparos_ativacao_card.dart sem {desc}")
card_test = ler(APP / "test" / "disparos_ativacao_card_test.dart")
exigir("quem falou" in card_test and "Identificar pessoas: desligado" in card_test,
       "teste do cartão sem caso de quem falou/desligado")

pessoas_voz_serv = ler(LIB / "services" / "pessoas_voz_service.dart")
for termo, desc in (
    ("class PessoasVozService implements PessoasVozGateway", "serviço de voz da pessoa"),
    ("'cadastrarPessoa'", "canal cadastrarPessoa"),
    ("'removerVozPessoa'", "canal removerVozPessoa"),
    ("MissingPluginException", "canal ausente honesto"),
    ("pessoasComVoz", "lista de pessoas com voz"),
):
    exigir(termo in pessoas_voz_serv, f"pessoas_voz_service.dart sem {desc}")

pessoas_voz_page = ler(LIB / "services" / "pessoas_voz_page.dart")
for termo, desc in (
    ("ValueKey('pessoa-voz-consentimento')", "consentimento da voz da pessoa"),
    ("ValueKey('pessoa-voz-cadastrar')", "cadastro em 3 frases"),
    ("ValueKey('pessoa-voz-remover')", "remover voz"),
    ("_consentiu && disponivel", "cadastro bloqueado sem consentimento"),
    ("gateway.cadastrar(widget.pessoaId)", "chama o canal ao concluir"),
):
    exigir(termo in pessoas_voz_page, f"pessoas_voz_page.dart sem {desc}")
pagina_pessoas = ler(LIB / "services" / "pessoas_page.dart")
exigir("Cadastrar voz desta pessoa" in pagina_pessoas and
       "Remover voz" in pagina_pessoas and "VozDaPessoaPage" in pagina_pessoas,
       "tela de Pessoas sem botão de voz da pessoa")

for caminho in (
    APP / "tool" / "pessoas_voz_test.dart",
):
    exigir(caminho.is_file(), f"{caminho.relative_to(RAIZ)} ausente")
exigir("tool/pessoas_voz_test.dart" in dart_core,
       "teste puro pessoas_voz_test.dart fora de tests/test_dart_core.py")
exigir((RAIZ / "docs" / "relatorios" / "2026-12-23_fase-2-escuta-2c-pessoas.md").is_file(),
       "relatório desta entrega de 2C ausente")


# ---------------------------------------------------------------- 2D
grafias_dart = ler(LIB / "core" / "grafias_ultron.dart")
for termo, desc in (
    ("class GrafiasUltron", "GrafiasUltron em Dart"),
    ("static bool aceita(String texto)", "aceita"),
    ("static String? grafiaDe(String texto)", "grafiaDe"),
    ("'ultron'", "grafia ultron"),
    ("'ultrons'", "grafia ultrons"),
    ("'ultran'", "grafia ultran"),
    ("'ultrin'", "grafia ultrin"),
    ("'alltron'", "grafia alltron"),
    ("'ul tron'", "grafia ul tron"),
    ("'ultra on'", "grafia ultra on"),
    ("'outron'", "grafia outron"),
    ("'autron'", "grafia autron"),
    ("'jarvis'", "rejeição de Jarvis"),
    ("'ultravioleta'", "rejeição de ultravioleta"),
    ("'elétrico'", "rejeição de elétrico"),
    ("'elétron'", "rejeição de elétron"),
    ("distanciaAteUm(junto, alvoJunto)", "distância de edição"),
    ("alvoJunto.length < 5", "alvo mínimo de 5 letras"),
):
    exigir(termo in grafias_dart, f"grafias_ultron.dart sem {desc}")
lista_grafias = grafias_dart.split("static const List<String> grafias")[1].split("];")[0]
exigir("jarvis" not in lista_grafias, "Jarvis não pode estar na lista de grafias aceitas")

hotword_modo = ler(LIB / "core" / "hotword_por_modo.dart")
exigir("String chaveHotword(String texto) => _chaveHotword(texto);" in hotword_modo and
       "bool distanciaAteUm(String a, String b) => _distanciaAteUm(a, b);" in hotword_modo,
       "hotword_por_modo.dart sem versões públicas para o 2D")
exigir("alvo.length >= 5 && _distanciaAteUm(chave, alvo)" in hotword_modo,
       "contrato antigo de hotword_por_modo.dart preservado?")

portao_dart = ler(LIB / "core" / "portao_voz.dart")
exigir("class PortaoDeEnergia" in portao_dart and "bool temFala(" in portao_dart,
       "portao_voz.dart sem PortaoDeEnergia/temFala")

portao_kt = ler(APP / "android" / "JarvisPortaoVoz.kt")
for termo, desc in (
    ("class PortaoDeEnergia(val taxa: Int = 16000)", "PortaoDeEnergia no Kotlin"),
    ("var abriu: Boolean = false", "abriu"),
    ("fun fechou(): Boolean = !abriu", "fechou"),
    ("fun temFala(bloco: ShortArray): Boolean", "temFala"),
    ("var silencioMs: Int = 0", "silencioMs"),
    ("FATOR_ABERTURA", "fator de abertura"),
    ("FATOR_FECHAMENTO", "fator de fechamento"),
):
    exigir(termo in portao_kt, f"JarvisPortaoVoz.kt sem {desc}")
exigir("import android" not in portao_kt,
       "PortaoDeEnergia precisa ser puro, sem Android")

detector_kt = ler(APP / "android" / "JarvisDetectorHibrido.kt")
for termo, desc in (
    ("class JarvisDetectorHibrido", "JarvisDetectorHibrido"),
    ("object GrafiasUltron", "GrafiasUltron no Kotlin"),
    ("const val PREROLL_MS = 2000", "anel de pré-roll 2 s"),
    ("const val SILENCIO_FECHAMENTO_MS = 1200", "captura até 1,2 s de silêncio"),
    ("GrafiasUltron.aceita(texto)", "chama GrafiasUltron.aceita"),
    ("JarvisAsrLocal", "usa o ASR local"),
    ("locutor.invoke(trecho, TAXA)", "etapa do locutor"),
    ("onCandidato(texto, grafia)", "emite onCandidato(texto, grafia)"),
    ("ultimaDecisaoMs", "mede tempo de decisão"),
):
    exigir(termo in detector_kt, f"JarvisDetectorHibrido.kt sem {desc}")
bloco_det_hib = detector_kt.split("private fun runLoop()")[1]
idx_aceita = bloco_det_hib.find("GrafiasUltron.aceita(texto)")
idx_loc = bloco_det_hib.find("locutor.invoke(trecho, TAXA)")
idx_cand = bloco_det_hib.find("listener.onCandidato(texto, grafia)")
exigir(0 <= idx_aceita < idx_loc < idx_cand,
       "no detector: grafias antes do locutor e onCandidato só no fim")

asr_kt = ler(APP / "android" / "JarvisAsrLocal.kt")
exigir("fun transcrever(pcm: ShortArray, taxa: Int): String" in asr_kt,
       "JarvisAsrLocal sem transcrever")
exigir("fun disponivel(): Boolean" in asr_kt and "fun motivoIndisponivel(): String" in asr_kt,
       "JarvisAsrLocal sem disponivel/motivoIndisponivel")
exigir("OfflineRecognizer" in asr_kt and "OfflineWhisperModelConfig" in asr_kt,
       "JarvisAsrLocal não usa o OfflineRecognizer do AAR")

for termo, desc in (
    ('private const val CHAVE_ESCUTA_HIBRIDA = "flutter.jarvis.escuta.hibrida"',
     "chave nativa da escuta híbrida"),
    ('getString(CHAVE_ESCUTA_HIBRIDA, "desligado")', "padrão desligado"),
    ("fun usaEscutaHibrida(context: Context): Boolean", "regra do modo escolhido"),
    ('return modo == "ultron" && modoAtual(context) == "ultron"',
     "híbrido só no ULTRON quando escolhido ultron"),
    ('if (modo == "sempre") return true', "modo sempre respeitado"),
    ("JarvisDetectorHibrido(", "serviço instancia o detector híbrido"),
    ("if (hibridoPedido)", "ramo híbrido só quando pedido"),
    ("MotorKws(JarvisKwsEngine(", "KWS continua disponível como caminho normal"),
    ("avisoHibridoValor = detector.motivoIndisponivel()", "aviso quando falta modelo"),
    ('caminhoAtivoValor = "kws"', "falha cai para KWS"),
    ("private fun falharHibrido(mensagem: String)", "falha do híbrido"),
    ("hibridoEmFalha = true", "não fica em laço de falha"),
    ("Escuta híbrida do ULTRON ativa (portão + ASR local)", "notificação diz o caminho"),
):
    exigir(termo in kotlin, f"KwsForegroundService.kt sem {desc}")
exigir(kotlin.find("if (hibridoPedido)") < kotlin.find("motor = MotorKws(JarvisKwsEngine("),
       "caminho híbrido deve ser decidido antes de criar o KWS")
exigir("JarvisKwsEngine(" not in kotlin.split("if (hibridoPedido)")[1].split("val sensibilidade")[0],
       "com híbrido ligado o serviço não pode armar o KeywordSpotter")

for termo in ('"hibrida" to KwsForegroundService.escutaHibridaDe(this)',
              '"hibridaCaminho" to KwsForegroundService.caminhoAtivo()',
              '"hibridaCandidato" to KwsForegroundService.ultimoCandidatoHibrido()',
              '"hibridaDecisaoMs" to KwsForegroundService.ultimaDecisaoMs()',
              '"hibridaAviso" to KwsForegroundService.avisoHibrido()'):
    exigir(termo in principal, f"MainActivity.kt sem {termo!r}")

hib_serv = ler(LIB / "services" / "escuta_hibrida_service.dart")
for termo, desc in (
    ("static const String chave = 'jarvis.escuta.hibrida';", "chave da escolha"),
    ("static const String chaveNativa = 'flutter.jarvis.escuta.hibrida';", "chave nativa"),
    ("static const String desligado = 'desligado';", "valor desligado"),
    ("static const String padrao = desligado;", "padrão desligado"),
    ("static const String ultron = 'ultron';", "valor ultron"),
    ("static const String sempre = 'sempre';", "valor sempre"),
    ("static bool ativaPara(String escolha, Persona persona)", "ativaPara"),
    ("static String caminhoPara(String escolha, Persona persona)", "caminhoPara"),
    ("static const String custoBateria", "explica custo de bateria"),
    ("static const String avisoTeste", "aviso do teste de 20 s"),
    ("Future<String> carregar()", "carregar escolha"),
    ("Future<String> definir(String valor)", "definir escolha"),
):
    exigir(termo in hib_serv, f"escuta_hibrida_service.dart sem {desc}")
exigir("ativaPara(EscutaHibridaService.sempre, Persona.jarvis)" not in hib_serv and
       "persona == Persona.ultron" in hib_serv,
       "híbrido no modo ultron não pode valer para o JARVIS")

exigir('class EscutaHibridaCard' in tela and "EscutaHibridaCard(controller: controller)" in tela,
       "KwsSettingsPage sem o cartão da escuta híbrida")
for termo in ("escuta-hibrida-card", "ValueKey('escuta-hibrida-$modo')",
              "EscutaHibridaService.modos", "escuta-hibrida-ultimo", "escuta-hibrida-tempo",
              "escuta-hibrida-aviso", "EscutaHibridaService.custoBateria",
              "EscutaHibridaService.avisoTeste", "controller.aplicarHotword()"):
    exigir(termo in tela, f"kws_settings_page.dart sem {termo!r}")

for campo in ("hibrida", "hibridaCaminho", "hibridaCandidato", "hibridaDecisaoMs", "hibridaAviso"):
    exigir(campo in bridge, f"KwsStatus sem {campo}")

exigir("jarvis.escuta.hibrida" not in backup_prefixos and "hibrida" not in backup_prefixos,
       "escolha da escuta híbrida não pode entrar nos prefixos de backup")
exigir("jarvis.escuta.hibrida" not in ler(LIB / "services" / "backup_service.dart"),
       "backup do Flutter não deve tocar na escolha da escuta híbrida")

for arquivo in ("JarvisDetectorHibrido.kt", "JarvisAsrLocal.kt", "JarvisPortaoVoz.kt"):
    exigir(f'"{arquivo}"' in prep, f"prepare_android_kws.py não copia {arquivo}")
    conteudo = ler(APP / "android" / arquivo)
    for proibido in ("package:http", "okhttp", "java.net", "http://", "https://"):
        exigir(proibido not in conteudo, f"{arquivo} não pode usar rede ({proibido})")

for caminho in (
    APP / "tool" / "grafias_ultron_test.dart",
    APP / "tool" / "portao_voz_test.dart",
):
    exigir(caminho.is_file(), f"{caminho.relative_to(RAIZ)} ausente")
exigir("tool/grafias_ultron_test.dart" in dart_core and "tool/portao_voz_test.dart" in dart_core,
       "testes puros do 2D fora de tests/test_dart_core.py")
exigir((RAIZ / "docs" / "relatorios" / "2026-12-23_fase-2-escuta-2d-hibrida.md").is_file(),
       "relatório desta entrega de 2D ausente")


# ---------------------------------------------------------------- 2E
motor_core = ler(LIB / "core" / "motor_escuta.dart")
for termo, desc in (
    ("enum MotorEscuta { androidOffline, local, nuvem }", "enum com três motores"),
    ("static const String chave = 'jarvis.escuta.motor';", "chave da escolha"),
    ("static const String chaveNativa = 'flutter.jarvis.escuta.motor';", "chave nativa"),
    ("static const String chaveNuvemAceita = 'jarvis.escuta.nuvem.aceita';", "chave do aceite"),
    ("static const String androidOffline = 'android_offline';", "id android_offline"),
    ("static const String local = 'local';", "id local"),
    ("static const String nuvem = 'nuvem';", "id nuvem"),
    ("static const String padrao = androidOffline;", "padrão android_offline"),
    ("static const List<String> ids = <String>[androidOffline, local, nuvem];", "lista de ids"),
    ("Nada sai do aparelho", "aviso de processamento local"),
    ("o áudio sai do aparelho e vai para a nuvem", "aviso de envio à nuvem"),
    ("Groq", "aviso cita o provedor"),
    ("pacote offline pt-BR ausente", "texto do pacote offline ausente"),
    ("modelo local não baixado", "texto do modelo local ausente"),
    ("static bool valido(String? id)", "validação de id"),
    ("static MotorEscuta? deId(String? id)", "conversão de id"),
    ("static bool podeNuvem(", "regra da nuvem"),
    ("avisoAceito && chaveGroq", "nuvem exige aviso e chave"),
    ("abstract interface class ArmazenamentoDeMotor", "armazenamento abstrato"),
    ("class MotorEscutaGuardado", "guarda da escolha"),
    ("avisoNuvemAceito = false", "aceite explícito na gravação"),
    ("if (!aceito) return carregar();", "nuvem sem aceite não é gravada"),
    ("static String seguro(String? id) => valido(id) ? id! : padrao;",
     "id inválido vira padrão, nunca nuvem"),
):
    exigir(termo in motor_core, f"motor_escuta.dart sem {desc}")
exigir("semCaminhoNuvem" in motor_core and "Nenhum áudio sai do aparelho" in motor_core,
       "nuvem indisponível precisa dizer que nada sai do aparelho")
exigir("static bool exigeAvisoDeNuvem" in motor_core, "exigeAvisoDeNuvem")

escuta_cfg = ler(LIB / "services" / "escuta_config_service.dart")
for termo, desc in (
    ("class EscutaConfigService implements ArmazenamentoDeMotor", "serviço"),
    ("static const String chave = MotoresDeEscuta.chave;", "chave no serviço"),
    ("static const String chaveNuvemAceita = MotoresDeEscuta.chaveNuvemAceita;", "aceite no serviço"),
    ("Future<String> carregar()", "carregar"),
    ("Future<String> definir(String id, {bool avisoNuvemAceito = false})", "definir"),
    ("Future<bool> nuvemAceita()", "nuvemAceita"),
    ("Future<bool> aceitarNuvem(bool aceito)", "aceitarNuvem"),
    ("static String motivoIndisponivel(", "motivo por motor"),
    ("status.localDisponivel", "estado real do modelo local"),
    ("status.nuvemDisponivel", "estado real da nuvem"),
    ("status.offlineDisponivel", "estado real do pacote offline"),
):
    exigir(termo in escuta_cfg, f"escuta_config_service.dart sem {desc}")
exigir("package:http" not in escuta_cfg and "http://" not in escuta_cfg and "https://" not in escuta_cfg,
       "escolha do motor não pode fazer rede")
exigir("jarvis.escuta.motor" not in backup_prefixos and "escuta.nuvem" not in backup_prefixos and
       "jarvis.escuta" not in backup_prefixos,
       "escolha do motor e aceite de nuvem não entram no backup")
exigir("jarvis.escuta.motor" not in ler(LIB / "core" / "backup.dart"),
       "backup do núcleo não deve exportar a escolha do motor")

for campo in ("motorEscuta", "offlineDisponivel", "offlineMotivo",
              "localDisponivel", "localMotivo", "nuvemDisponivel", "nuvemMotivo"):
    exigir(campo in bridge, f"KwsStatus sem {campo}")
exigir("this.motorEscuta = 'android_offline'" in bridge,
       "KwsStatus deve começar no motor padrão")
exigir("const ['android_offline', 'local', 'nuvem']" in bridge,
       "KwsStatus valida o id do motor")

exigir("class EscutaMotorCard" in tela and "EscutaMotorCard(controller: controller)" in tela,
       "KwsSettingsPage sem o cartão do motor de transcrição")
for termo, desc in (
    ("motor-escuta-card", "cartão do motor"),
    ("ValueKey('motor-escuta-$id')", "chip por motor"),
    ("motor-escuta-em-uso", "motor em uso"),
    ("ValueKey('motor-escuta-estado-$id')", "estado real por motor"),
    ("motor-escuta-descricao", "descrição do motor"),
    ("motor-escuta-aviso", "aviso do motor"),
    ("EscutaConfigService.motivoIndisponivel(", "motivo real no cartão"),
    ("EscutaConfigService.rotulo(id)", "rótulo no cartão"),
    ("EscutaConfigService.aviso(_motor)", "aviso do motor escolhido"),
    ("widget.controller.aplicarHotword()", "rearma ao trocar o motor"),
    ("Nunca troca para outro em silêncio", "cartão não faz fallback silencioso"),
):
    exigir(termo in tela, f"kws_settings_page.dart sem {desc}")

asr_kt = ler(APP / "android" / "JarvisAsrLocal.kt")
for termo, desc in (
    ("MessageDigest.getInstance(\"SHA-256\")", "confere SHA-256"),
    ("const val MARCADOR = \"modelo.ok\"", "marcador do modelo conferido"),
    ("const val MOTIVO_AUSENTE", "motivo de ausência"),
    ("const val MOTIVO_CORROMPIDO", "motivo de corrupção"),
    ("SHA_ENCODER", "hash do encoder"),
    ("SHA_DECODER", "hash do decoder"),
    ("SHA_TOKENS", "hash dos tokens"),
    ("instalarAsset(", "confere antes de instalar"),
    ("fun disponivel(): Boolean", "disponivel"),
    ("fun motivoIndisponivel(): String", "motivoIndisponivel"),
    ("fun transcrever(pcm: ShortArray, taxa: Int): String", "transcrever"),
    ("OfflineRecognizer", "OfflineRecognizer"),
):
    exigir(termo in asr_kt, f"JarvisAsrLocal.kt sem {desc}")
exigir("http://" not in asr_kt and "https://" not in asr_kt and "java.net" not in asr_kt,
       "JarvisAsrLocal não pode usar rede")
exigir("if (conferePasta(dir))" in asr_kt and "gravarMarcador()" in asr_kt,
       "modelo instalado sem marcador precisa ser conferido antes de valer")
exigir("if (temp.length() != tamanho)" in asr_kt and "if (lido != hash)" in asr_kt,
       "cópia dos assets precisa conferir tamanho e hash")

baixar_asr = ler(RAIZ / "tools" / "baixar_modelo_asr.py")
for termo, desc in (
    ("sherpa-onnx-whisper-tiny.tar.bz2", "pacote do modelo"),
    ("asr-models", "release do pacote"),
    ("sherpa-onnx-whisper-tiny", "nome do modelo"),
    ('LICENCA = "MIT"', "licença MIT"),
    ("SHA_TARBALL", "hash do pacote"),
    ("ARQUIVOS = (", "lista de arquivos"),
    ("tiny-encoder.int8.onnx", "encoder int8"),
    ("tiny-decoder.int8.onnx", "decoder int8"),
    ("tiny-tokens.txt", "tokens"),
    ("whisper-encoder.onnx", "nome do encoder no APK"),
    ("whisper-decoder.onnx", "nome do decoder no APK"),
    ("conferir_arquivo(", "confere arquivo"),
    ("--conferir", "modo de conferência"),
    ("sha256_de(", "calcula SHA-256"),
):
    exigir(termo in baixar_asr, f"tools/baixar_modelo_asr.py sem {desc}")
for _, nome_apk, hash_esperado, tamanho_esperado in (
    ("encoder", "whisper-encoder.onnx", "d24fb083ae3b1041fc24e97971d60e280c9342201fbb67b0ab428a8b4a51a434", 12_937_772),
    ("decoder", "whisper-decoder.onnx", "d2fece8dd42771f1df975c6c0445770d0c292bf7547c2cae04a6c0cc57540925", 89_855_401),
    ("tokens", "tokens.txt", "b34b360dbb493e781e479794586d661700670d65564001f23024971d1f2fa126", 816_730),
):
    exigir(hash_esperado in baixar_asr, f"script sem SHA-256 do {nome_apk}")
    exigir(f"{tamanho_esperado:_}" in baixar_asr, f"script sem tamanho do {nome_apk}")
    exigir(hash_esperado in asr_kt, f"Kotlin sem SHA-256 do {nome_apk}")

licencas = ler(RAIZ / "docs" / "LICENCAS-DOS-MODELOS.md")
for termo in ("sherpa-onnx-whisper-tiny", "Whisper", "MIT", "baixar_modelo_asr.py",
              "d24fb083ae3b1041fc24e97971d60e280c9342201fbb67b0ab428a8b4a51a434",
              "d2fece8dd42771f1df975c6c0445770d0c292bf7547c2cae04a6c0cc57540925",
              "b34b360dbb493e781e479794586d661700670d65564001f23024971d1f2fa126"):
    exigir(termo in licencas, f"LICENCAS-DOS-MODELOS.md sem {termo!r}")
for wf in (".github/workflows/ci.yml", ".github/workflows/flutter-release-apk.yml",
           ".github/workflows/flutter-native.yml", ".github/workflows/flutter-apk-teste.yml",
           ".github/workflows/flutter-ci.yml"):
    exigir("baixar_modelo_asr.py android/app" in ler(RAIZ / wf),
           f"{wf} não baixa/confere o modelo de ASR")

for termo, desc in (
    ('private const val CHAVE_MOTOR_ESCUTA = "flutter.jarvis.escuta.motor"',
     "chave nativa do motor"),
    ("fun motorEscutaDe(context: Context): String", "leitura do motor"),
    ("MOTOR_ANDROID_OFFLINE", "motor padrão Android offline"),
    ("MOTOR_LOCAL", "motor local"),
    ("MOTOR_NUVEM", "motor nuvem"),
    ("const val MOTIVO_NUVEM_NAO_ACEITO", "motivo explícito sem aceite da nuvem"),
    ("if (valor == MOTOR_LOCAL || valor == MOTOR_NUVEM) valor else MOTOR_ANDROID_OFFLINE",
     "id inválido cai no Android offline"),
    ("fun offlineDisponivel(context: Context): Boolean", "estado do pacote offline"),
    ('"pacote offline pt-BR ausente"', "motivo do pacote offline"),
    ("fun localDisponivel(context: Context): Boolean", "estado do modelo local"),
    ("fun localMotivo(context: Context): String", "motivo do modelo local"),
    ("JarvisAsrLocal(context).disponivel()", "estado real do modelo local"),
    ("fun nuvemAceita(context: Context): Boolean", "aceite da nuvem lido no serviço"),
    ("fun nuvemDisponivel(context: Context): Boolean", "estado real da nuvem"),
    ("fun nuvemMotivo(context: Context): String", "motivo da nuvem"),
    ("finalizarComando(escutaComando.motivoIndisponivel())",
     "segundo plano mostra o motivo do motor escolhido"),
):
    exigir(termo in kotlin, f"KwsForegroundService.kt sem {desc}")
exigir("http://" not in kotlin and "https://" not in kotlin and "api.groq" not in kotlin,
       "serviço não pode ter envio de áudio à nuvem")
exigir("internet" not in kotlin.lower(), "serviço não pode citar internet")

escuta_kt = ler(APP / "android" / "JarvisEscutaFundo.kt")
for termo, desc in (
    ("private fun motorEscolhido(): String = KwsForegroundService.motorEscutaDe(context)",
     "escuta escolhe o motor"),
    ("KwsForegroundService.MOTOR_LOCAL -> JarvisAsrLocal(context).disponivel()",
     "disponivel pelo motor local"),
    ("KwsForegroundService.MOTOR_NUVEM -> JarvisAsrNuvem.disponivel(context)",
     "disponivel pela nuvem"),
    ("KwsForegroundService.MOTOR_NUVEM -> JarvisAsrNuvem.motivoIndisponivel(context)",
     "motivo da nuvem"),
    ("if (motor == KwsForegroundService.MOTOR_LOCAL) return ouvirPorCaptura(listener)",
     "desvia para a captura local"),
    ("if (motor == KwsForegroundService.MOTOR_NUVEM) return ouvirPorCaptura(listener)",
     "desvia para a captura da nuvem"),
    ("private fun ouvirPorCaptura(listener: Listener): Boolean",
     "captura PCM comum local/nuvem"),
    ("AudioRecord(", "captura PCM"),
    ("PortaoDeEnergia(taxa)", "portão de energia"),
    ("JarvisAsrLocal(context)", "transcreve no aparelho"),
    ("JarvisAsrNuvem(context).transcrever(pcm, taxa)",
     "transcrição na nuvem do PCM"),
    ("asr?.transcrever(pcm, taxa)", "transcrição local do PCM"),
    ("entregarLocal(listener, erro = erroNuvem)",
     "erro da nuvem é explícito, sem fallback"),
    ("PRE_ROLL_BLOCOS", "pré-roll de 2 s"),
    ("SILENCIO_FIM_MS", "corte no silêncio"),
    ("createOnDeviceSpeechRecognizer", "caminho Android offline preservado"),
):
    exigir(termo in escuta_kt, f"JarvisEscutaFundo.kt sem {desc}")
exigir("createSpeechRecognizer(" not in escuta_kt,
       "escuta não pode usar reconhecedor que vai para a nuvem")
exigir("http://" not in escuta_kt and "https://" not in escuta_kt and "api.groq" not in escuta_kt,
       "escuta não pode chamar a nuvem direto; o envio fica no Flutter")
exigir(escuta_kt.count("fun ouvir(listener: Listener): Boolean") == 1 and
       "private fun ouvirPorCaptura" in escuta_kt,
       "captura local/nuvem entra pelo mesmo ouvir")

for termo, desc in (
    ("val motor = KwsForegroundService.motorEscutaDe(this)", "app aberto lê o motor"),
    ("if (motor == KwsForegroundService.MOTOR_NUVEM)", "ramo da nuvem"),
    ("JarvisAsrNuvem.disponivel(this)", "confere aviso aceito antes de ouvir"),
    ("JarvisAsrNuvem.motivoIndisponivel(this)", "erro explícito da nuvem"),
    ("\"Nuvem (Groq Whisper)\"", "resultado diz o motor da nuvem"),
    ("if (motor == KwsForegroundService.MOTOR_LOCAL)", "ramo do modelo local"),
    ("val asrLocal = JarvisAsrLocal(this)", "confere modelo local antes de ouvir"),
    ("if (!asrLocal.disponivel())", "checa disponibilidade do modelo local"),
    ("asrLocal.motivoIndisponivel()", "erro explícito sem modelo"),
    ("iniciarEscutaLocalDoComando()", "escuta por captura no app aberto"),
    ("Modelo local (sherpa-onnx Whisper)", "resultado diz o motor local"),
    ("AudioRecord" if False else "JarvisEscutaFundo(applicationContext)", "usa a escuta por captura"),
):
    exigir(termo in principal, f"MainActivity.kt sem {desc}")
exigir(principal.find("if (motor == KwsForegroundService.MOTOR_LOCAL)") <
       principal.find("if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||"),
       "o ramo local precisa decidir antes da checagem do pacote do Android")
exigir("api.groq" not in principal.lower() and "HttpURLConnection" not in principal and
       "Bearer " not in principal,
       "MainActivity não pode mandar áudio direto para a nuvem; o envio fica no Flutter")
for termo in ('"motorEscuta" to KwsForegroundService.motorEscutaDe(this)',
              '"offlineDisponivel" to KwsForegroundService.offlineDisponivel(this)',
              '"offlineMotivo" to KwsForegroundService.offlineMotivo(this)',
              '"localDisponivel" to KwsForegroundService.localDisponivel(this)',
              '"localMotivo" to KwsForegroundService.localMotivo(this)',
              '"nuvemDisponivel" to KwsForegroundService.nuvemDisponivel(this)',
              '"nuvemMotivo" to KwsForegroundService.nuvemMotivo(this)'):
    exigir(termo in principal, f"statusMap() sem {termo!r}")

teste_motor = APP / "tool" / "motor_escuta_test.dart"
exigir(teste_motor.is_file(), "tool/motor_escuta_test.dart ausente")
exigir("tool/motor_escuta_test.dart" in dart_core, "teste puro do motor fora de test_dart_core.py")
teste_pagina = ler(APP / "test" / "kws_sensibilidade_page_test.dart")
for termo, desc in (
    ("cartão do motor mostra o estado real de cada um e explica a nuvem", "teste dos estados"),
    ("escolher motor indisponível não grava e explica o motivo", "teste do motor indisponível"),
    ("escolher o modelo local disponível grava e rearma o detector", "teste do local"),
    ("EscutaMotorCard(", "teste usa o cartão real"),
    ("pacote offline pt-BR ausente", "teste cita pacote offline ausente"),
    ("modelo local não baixado", "teste cita modelo local ausente"),
    ("Nuvem indisponível", "teste cita nuvem indisponível"),
    ("nuvem exige aviso aceito e chave da Groq", "teste do aceite da nuvem"),
    ("nuvem sem chave da Groq não grava", "teste da chave obrigatória"),
    ("motor-escuta-nuvem-aceite", "teste usa o aceite da nuvem"),
    ("motor-escuta-nuvem-chave", "teste mostra a chave da Groq"),
):
    exigir(termo in teste_pagina, f"kws_sensibilidade_page_test.dart sem {desc}")
exigir((RAIZ / "docs" / "relatorios" / "2026-12-23_fase-2-escuta-2e-stt-local.md").is_file(),
       "relatório desta entrega de 2E ausente")

# Caminho explícito de transcrição na nuvem (Groq) para a opção `nuvem`.
nuvem_core = ler(LIB / "core" / "nuvem_escuta.dart")
for termo, desc in (
    ("class NuvemEscuta", "núcleo da nuvem"),
    ("https://api.groq.com/openai/v1/audio/transcriptions", "endpoint da Groq"),
    ("static const String modelo = 'whisper-large-v3';", "modelo principal"),
    ("static const String modeloReserva = 'whisper-large-v3-turbo';", "modelo de reserva"),
    ("static const String idioma = 'pt';", "idioma português"),
    ("static const int limiteMs = 20000;", "limite de 20 s"),
    ("motivoAvisoNaoAceito", "motivo sem aceite"),
    ("motivoSemChave", "motivo sem chave"),
    ("static String motivoParaEnviar(", "regra antes do envio"),
    ("static Uint8List wavDePcm(", "monta WAV"),
    ("static String lerTexto(", "lê a resposta"),
    ("static String mensagemHttp(int status)", "mensagem por status HTTP"),
):
    exigir(termo in nuvem_core, f"nuvem_escuta.dart sem {desc}")
exigir(nuvem_core.count("outro motor") >= 4,
       "erros da nuvem precisam dizer que não há fallback")
exigir("Nada saiu do aparelho" in nuvem_core,
       "bloqueio por aviso/chave não envia áudio")

nuvem_serv = ler(LIB / "services" / "transcricao_nuvem_service.dart")
for termo, desc in (
    ("class TranscricaoNuvemService", "serviço de transcrição na nuvem"),
    ("_secrets.read('groq')", "lê a chave da Groq do cofre"),
    ("_avisoAceito", "confere o aviso aceito"),
    ("NuvemEscuta.motivoParaEnviar(", "usa a regra antes do envio"),
    ("http.MultipartRequest(", "envio multipart"),
    ("filename: 'audio.wav'", "arquivo WAV"),
    ("NuvemEscuta.mensagemHttp(", "erro HTTP explícito"),
    ("NuvemEscuta.motivoTempo", "tempo esgotado explícito"),
    ("NuvemEscuta.motivoRede", "falha de rede explícita"),
):
    exigir(termo in nuvem_serv, f"transcricao_nuvem_service.dart sem {desc}")
exigir("JarvisAsrLocal" not in nuvem_serv and "SpeechRecognizer" not in nuvem_serv,
       "nuvem não pode cair para o Android nem para o modelo local")

ponte_ia_dart = ler(LIB / "services" / "ponte_ia_fundo.dart")
exigir("'transcreverNuvem'" in ponte_ia_dart and
       "TranscricaoNuvemService(secrets: PlatformSecretStore())" in ponte_ia_dart,
       "ponte Flutter não expõe a transcrição na nuvem")
exigir("JarvisAsrNuvem.kt" in prep,
       "prepare_android_kws.py não copia JarvisAsrNuvem.kt")

asr_nuvem = ler(APP / "android" / "JarvisAsrNuvem.kt")
for termo, desc in (
    ("class JarvisAsrNuvem", "classe JarvisAsrNuvem"),
    ('const val CHAVE_ACEITE = "flutter.jarvis.escuta.nuvem.aceita"', "chave do aceite"),
    ("fun aceite(context: Context): Boolean", "lê o aceite"),
    ("fun disponivel(context: Context): Boolean", "disponivel"),
    ("fun motivoIndisponivel(context: Context): String", "motivoIndisponivel"),
    ("fun transcrever(pcm: ShortArray, taxa: Int): Resultado", "transcrever PCM"),
    ("JarvisPonteIa.transcreverNuvem(context, bytes, taxa)", "envia pela ponte Flutter"),
    ("MOTIVO_NAO_ACEITO", "bloqueio sem aceite"),
    ("MOTIVO_TEMPO", "tempo esgotado explícito"),
    ("Nada foi enviado a outro motor", "erro não cai para outro motor"),
):
    exigir(termo in asr_nuvem, f"JarvisAsrNuvem.kt sem {desc}")
for proibido in ("http://", "https://", "api.groq", "Authorization", "Bearer ",
                 "java.net", "HttpURLConnection"):
    exigir(proibido not in asr_nuvem,
           f"JarvisAsrNuvem.kt não pode abrir rede nem guardar chave ({proibido})")

ponte_ia_kt = ler(APP / "android" / "JarvisPonteIa.kt")
exigir("fun transcreverNuvem(" in ponte_ia_kt and
       'mapOf("pcm" to pcm, "taxa" to taxa)' in ponte_ia_kt and
       '"transcreverNuvem"' in ponte_ia_kt,
       "JarvisPonteIa.kt sem a chamada transcreverNuvem com PCM/taxa")
for proibido in ("api.groq", "Bearer ", "Authorization", "HttpURLConnection"):
    exigir(proibido not in ponte_ia_kt,
           f"JarvisPonteIa.kt não pode abrir rede nem guardar chave ({proibido})")

nuvem_teste = APP / "tool" / "nuvem_escuta_test.dart"
exigir(nuvem_teste.is_file(), "tool/nuvem_escuta_test.dart ausente")
exigir("tool/nuvem_escuta_test.dart" in dart_core,
       "teste puro da nuvem fora de test_dart_core.py")
ponte_teste = ler(APP / "test" / "ponte_ia_fundo_test.dart")
exigir("transcreverNuvem(" in ponte_teste and
       "Chave da Groq não configurada" in ponte_teste,
       "teste da ponte sem o caso de nuvem sem chave")
exigir((RAIZ / "docs" / "relatorios" / "2026-12-23_fase-2-escuta-2e-nuvem-groq.md").is_file(),
       "relatório da nuvem (Groq) do 2E ausente")

if falhas:
    for f in falhas:
        print(f"FALHA: {f}")
    print(f"\nFase 2 (2A + 2B + 2C + 2D + 2E + 2F): {len(falhas)} problema(s).")
    raise SystemExit(1)
print("OK: Fase 2 (2A + 2B + 2C + 2D + 2E + 2F) — boosting, pré-roll, reciclagem, "
      "locutor local cifrado, identificação entre pessoas com margem, "
      "detector híbrido do ULTRON com queda para o KWS, motor de transcrição "
      "explícito com modelo local conferido por SHA-256 e métricas da escuta "
      "sem conteúdo de fala.")
