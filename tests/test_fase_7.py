#!/usr/bin/env python3
"""Contrato dos blocos 7A e 7B da Fase 7 — roteador, recibos e laço de agente.

Fase 7 do roteiro, item 1:
1. Registro único de ferramentas (`core/ferramentas.dart`): risco
   (`ler`, `propor`, `alterar`, `irreversivel`), parâmetros, confirmação,
   validação de chamada e recibo (`ok`, `falha`, `pendente`). Sucesso sem
   evidência é recusado; id repetido derruba o registro.
2. Roteador único (`core/roteador.dart`): uma decisão por texto, unificando
   palco, telas do JARVIS, apelido, ficha, app com ação, Fases 4/5, comandos
   Android, mídia e plano Hermes. Conversa e pergunta não viram rota.
3. Executor (`services/executor_ferramentas.dart`): toda execução passa por
   `validarChamada` e termina em `ReciboFerramenta`; confirmação pendente não
   executa.
4. Caminho de voz: Fases 4/5 em `tarefas_da_voz.dart` passam pelo executor e
   devolvem o recibo; `voice_conversation_page.dart` registra recibo em
   `_concluirLocal` antes de responder.
5. Testes Dart puros em `tests/test_dart_core.py`; contrato em
   `npm run test:all`, depois de `test_fase_6.py`.

Bloco 7B (laço de agente):
6. `core/laco_agente.dart`: `PassoAgente`, `LimiteDoLaco` (8 passos, 2
   repetições, 120 s), `EstadoAgente`, `proximoPasso`, `detectarRepeticao`,
   `ParadaDeEmergencia`/`pararPorEmergencia`, `podeConcluir` (só com recibo ok
   de todas as ações), `respostaHonestaQuandoBloqueado`,
   `interpretarPlanejamento`, `mensagensDoPlanejador`, `objetivoMultiEtapa` e o
   laço `executarLacoDeAgente`.
7. `services/agente_service.dart`: usa o laço puro, o executor 7A, o provedor
   só para planejar e guarda recibos; sem provedor bloqueia honestamente.
8. Conversa: `objetivoMultiEtapa` ativa o laço antes das rotas simples;
   `_parar` e “para tudo” acionam a parada de emergência.
9. Teste Dart puro `tool/laco_agente_test.dart` registrado.

Bloco 7C (planos persistentes e retomada):
10. `core/plano_persistente.dart`: `EstadoTarefa`, `PassoPersistente`,
    `PlanoPersistente` (JSON versionado, `retomarDe`, `planoVencido` de 7 dias,
    `proximoPassoPendente`, `comPassoConcluido`), limite de 10 planos, JSON
    corrompido vira vazio e `avisoDoPlano` (resultado/bloqueio/decisão).
11. `services/planos_store.dart`: chave `jarvis.planos.v1` no
    `SharedPreferences` com `listar`, `salvar`, `apagar`, `retomar`.
12. `services/planos_ao_abrir.dart`: retoma ao abrir no `main.dart`, para
    permissão pendente sem executar e notifica só em resultado/bloqueio/decisão.
13. `services/planos_page.dart` listada em `EXCLUIDOS` do bloco 117; planos
    ficam fora do backup.
14. Teste Dart puro `tool/plano_persistente_test.dart` registrado.

Bloco 7D (busca web com citação e proteção SSRF):
15. `core/web_segura.dart`: só http/https públicos; bloqueia localhost, redes
    privadas, link-local, faixas reservadas, IPv6 local, `.local`/`.internal`,
    credenciais na URL e esquemas perigosos; redirecionamento conferido salto
    a salto e teto de 2 MB.
16. `core/web_busca.dart`: extrai texto do HTML, corta trecho de citação,
    reconhece “pesquisa X” e monta o resumo só com trecho de fonte pública —
    sem fonte, diz que não encontrou.
17. `services/web_busca_service.dart`: confere o endereço antes de cada GET,
    não segue redirecionamento automático, lê até 2 MB e devolve fontes
    citáveis (`FonteCitada`) com título, link e trecho.
18. `web.buscar` no registro 7A e no roteador; conversa responde “pesquisa X”
    com trecho, link e cartão por fonte.
19. Planos ligados à conversa: o laço de agente vira plano guardado
    (`planoDeResultadoDoAgente`) e “meus planos” responde com o estado real.
20. Testes Dart puros `tool/web_segura_test.dart` e `tool/web_busca_test.dart`
    registrados.
"""
from __future__ import annotations

import json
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


# ---------------------------------------------------------- Registro e recibos
ferramentas = ler(LIB / "core" / "ferramentas.dart")
for termo, desc in (
    ("enum RiscoFerramenta", "escala de risco"),
    ("ler(", "risco de leitura"),
    ("propor(", "risco de proposta"),
    ("alterar(", "risco de alteração"),
    ("irreversivel(", "risco irreversível"),
    ("class FerramentaRegistro", "registro de ferramenta"),
    ("class ChamadaFerramenta", "chamada de ferramenta"),
    ("class ReciboFerramenta", "recibo de ferramenta"),
    ("validarChamada", "validação da chamada"),
    ("reciboDeSucesso", "recibo de sucesso"),
    ("reciboDeFalha", "recibo de falha"),
    ("reciboPendente", "recibo de confirmação pendente"),
    ("registroUnico", "registro sem duplicatas"),
    ("catalogoFerramentas", "catálogo de ferramentas"),
    ("registroPadrao", "registro padrão"),
    ("FerramentaFase4.values", "catálogo cobre a Fase 4"),
    ("FerramentaFase5.values", "catálogo cobre a Fase 5"),
    ("acoesAndroid", "catálogo cobre os comandos Android"),
    ("exigeConfirmacao", "confirmação obrigatória"),
    ("HistoricoDeRecibos", "histórico de recibos"),
    ("paraMapa", "recibo para JSON"),
    ("deMapa", "recibo do JSON"),
    ("resumoDoRecibo", "resumo do recibo"),
    ("ArgumentError", "sucesso sem evidência e id repetido são erro"),
):
    exigir(termo in ferramentas, f"ferramentas.dart sem {desc}")
for proibido in ("package:flutter", "dart:io", "http.", "SharedPreferences"):
    exigir(proibido not in ferramentas,
           f"ferramentas.dart (puro) não pode usar {proibido}")
exigir("reciboDeSucesso sem evidência" in ferramentas
       or "sem evidência" in ferramentas,
       "recibo de sucesso precisa recusar evidência vazia")
for rota_id in ("palco.buscar", "tela.abrir", "app.acao", "contato.apelido",
                "pessoa.ficha", "midia.controlar", "hermes.plano"):
    exigir(f"'{rota_id}'" in ferramentas,
           f"registro sem a rota {rota_id}")

# --------------------------------------------------------------- Roteador único
roteador = ler(LIB / "core" / "roteador.dart")
for termo, desc in (
    ("enum OrigemRota", "origens da rota"),
    ("class RotaRoteador", "rota do roteador"),
    ("typedef RotaUnica", "nome RotaUnica"),
    ("decidirRota(", "decisão única"),
    ("RotaUnica", "alias da rota única"),
    ("rotaDaFerramenta4", "rota da Fase 4"),
    ("rotaDaFerramenta5", "rota da Fase 5"),
    ("pedidoPalco", "palco no roteador"),
    ("pedidoAbrir", "telas do JARVIS no roteador"),
    ("pedidoApelido", "apelido no roteador"),
    ("pedidoDeFicha", "ficha no roteador"),
    ("pedidoAppComAcao", "app com ação no roteador"),
    ("interpretarComandoFase5", "briefing no roteador"),
    ("interpretarComandoFase4", "Fase 4 no roteador"),
    ("InterpretadorComandos.interpretar", "comandos Android no roteador"),
    ("interpretarMidia", "mídia no roteador"),
    ("planejarPedido", "plano Hermes no roteador"),
    ("ferramentaPorId", "rota usa o registro"),
    ("exigeConfirmacao", "rota expõe a confirmação"),
    ("chamada", "rota vira chamada"),
):
    exigir(termo in roteador, f"roteador.dart sem {desc}")
for proibido in ("package:flutter", "dart:io", "http.", "SharedPreferences"):
    exigir(proibido not in roteador,
           f"roteador.dart (puro) não pode usar {proibido}")
exigir("return null;" in roteador,
       "roteador precisa devolver null quando não é ação")

# ------------------------------------------------------------------- Executor
executor = ler(LIB / "services" / "executor_ferramentas.dart")
for termo, desc in (
    ("class ExecutorFerramentas", "executor único"),
    ("Future<ResultadoFerramenta> executar(", "execução com recibo"),
    ("validarChamada", "valida antes de executar"),
    ("reciboDeSucesso", "fecha com recibo de sucesso"),
    ("reciboDeFalha", "fecha com recibo de falha"),
    ("reciboPendente", "confirmação pendente não executa"),
    ("HistoricoDeRecibos", "guarda os recibos"),
    ("confirmado", "confirmação explícita"),
    ("FerramentasFase4Service", "executa a Fase 4"),
    ("FerramentasFase5Service", "executa a Fase 5"),
    ("nada foi feito", "rota sem executor não inventa sucesso"),
):
    exigir(termo in executor, f"executor_ferramentas.dart sem {desc}")

# -------------------------------------------------------------- Caminho de voz
tarefas = ler(LIB / "services" / "tarefas_da_voz.dart")
for termo, desc in (
    ("ResultadoTarefa", "resultado com recibo"),
    ("ReciboFerramenta? recibo", "recibo no resultado"),
    ("ExecutorFerramentas()", "Fases 4/5 pelo executor"),
    ("rotaDaFerramenta4", "rota da Fase 4 no caminho de voz"),
    ("rotaDaFerramenta5", "rota da Fase 5 no caminho de voz"),
    ("interpretarComandoFase4", "interpretador Fase 4 preservado"),
    ("interpretarComandoFase5", "interpretador Fase 5 preservado"),
    ("FerramentasFase4Service", "serviço Fase 4 citado"),
    ("FerramentasFase5Service", "serviço Fase 5 citado"),
    ("recibo: resultado.recibo", "recibo devolvido pela tarefa"),
):
    exigir(termo in tarefas, f"tarefas_da_voz.dart sem {desc}")

voz = ler(LIB / "services" / "voice_conversation_page.dart")
for termo, desc in (
    ("ferramentas.dart", "conversa importa o registro"),
    ("HistoricoDeRecibos _recibos", "histórico de recibos na conversa"),
    ("ReciboFerramenta? recibo", "recibo opcional no fecho local"),
    ("ChamadaFerramenta(", "chamada montada no fecho local"),
    ("reciboDeSucesso(chamada", "sucesso com recibo e evidência"),
    ("reciboDeFalha(", "falha com recibo"),
    ("_recibos.adicionar(reciboFinal)", "todo fecho local registra recibo"),
    ("recibo: tarefa.recibo", "recibo da tarefa chega à conversa"),
):
    exigir(termo in voz, f"voice_conversation_page.dart sem {desc}")
trecho_fecho = voz.split("void _concluirLocal(")[-1][:2600]
exigir("_recibos.adicionar(reciboFinal)" in trecho_fecho,
       "_concluirLocal precisa registrar o recibo antes de responder")
exigir("conversa.adicionar(" in trecho_fecho
       and trecho_fecho.index("_recibos.adicionar(reciboFinal)")
       < trecho_fecho.index("conversa.adicionar("),
       "o recibo é registrado antes de a resposta entrar na conversa")

# -------------------------------------------------------------------- Testes
dart_core = ler(RAIZ / "tests" / "test_dart_core.py")
for nome, rotulo in (
    ("tool/ferramentas_test.dart", "ferramentas e recibos"),
    ("tool/roteador_test.dart", "roteador único"),
):
    exigir(nome in dart_core, f"{nome} precisa estar em tests/test_dart_core.py")
    exigir((APP / nome).is_file(), f"{nome} ausente")
ferr_test = ler(APP / "tool" / "ferramentas_test.dart")
for termo in ("reciboDeSucesso", "reciboDeFalha", "reciboPendente",
              "validarChamada", "registroUnico", "ArgumentError"):
    exigir(termo in ferr_test, f"ferramentas_test.dart sem {termo}")
rot_test = ler(APP / "tool" / "roteador_test.dart")
for termo in ("decidirRota", "OrigemRota", "conversa virou rota",
              "validarChamada"):
    exigir(termo in rot_test, f"roteador_test.dart sem {termo}")

pacote = json.loads(ler(RAIZ / "package.json"))
test_all = pacote.get("scripts", {}).get("test:all", "")
exigir("tests/test_fase_7.py" in test_all,
       "tests/test_fase_7.py precisa rodar em npm run test:all")
exigir("tests/test_fase_6.py" in test_all,
       "tests/test_fase_6.py precisa continuar em npm run test:all")
exigir(test_all.index("tests/test_fase_6.py") <
       test_all.index("tests/test_fase_7.py"),
       "test_fase_7.py roda depois de test_fase_6.py")


# -------------------------------- Bloco 7G: acessibilidade orientada a objetivo
acess_obj = ler(LIB / "core" / "acessibilidade_objetivo.dart")
for termo, desc in (
    ("appsBloqueadosNaAutomacao", "lista fechada de apps bloqueados"),
    ("appsProibidosAutomacao", "apelido da lista bloqueada"),
    ("appBloqueadoNaAutomacao(", "consulta de app bloqueado"),
    ("campoDeSenha", "reconhece campo de senha"),
    ("naoDigita", "declara que não digita"),
    ("naoDigitaEmCampoDeTexto", "não digita em campo de texto"),
    ("naoDigitaEmCampoDeSenha", "não digita em campo de senha"),
    ("enum EstadoAutomacaoObjetivo", "estados da automação"),
    ("class ObjetivoDeTela", "objetivo da tela"),
    ("class PassoDeObjetivo", "passo do objetivo"),
    ("PassoDeAutomacao", "apelido do passo"),
    ("PlanoDeObjetivo", "apelido do objetivo"),
    ("interpretarObjetivo(", "interpreta o objetivo"),
    ("class BarraDeParada", "barra de PARAR"),
    ("BarraStop", "apelido da barra"),
    ("BarraDeParadaObjetivo", "apelido da barra"),
    ("rotulo => 'PARAR'", "rótulo PARAR"),
    ("chave = 'barra-stop'", "chave barra-stop"),
    ("valueKey = 'barra-stop'", "valueKey barra-stop"),
    ("pararTudoNaTela", "atalho parar tudo"),
    ("pararAutomacao", "atalho parar automação"),
    ("paradaPedida", "consulta da parada"),
    ("automacaoParada", "consulta da automação parada"),
    ("DecisaoDoObjetivo", "decisão do objetivo"),
    ("ComandoDeAutomacao", "comandos da automação"),
    ("EsperarElemento", "esperar elemento"),
    ("VoltarNaTela", "voltar"),
    ("IrParaHome", "ir para home"),
    ("CapturarArvore", "capturar árvore"),
    ("PararAutomacaoObjetivo", "parar automação"),
    ("resultadoApareceuNaTela", "verifica resultado"),
    ("AutomacaoObjetivo", "serviço puro da automação"),
    ("limitePassosObjetivo = 12", "limite de passos"),
    ("limiteSegundosObjetivo = 120", "limite de segundos"),
    ("escopoDaAutomacaoObjetivo", "escopo da automação"),
):
    exigir(termo in acess_obj, f"acessibilidade_objetivo.dart sem {desc}")
for proibido in ("package:flutter", "dart:io", "http.", "SharedPreferences"):
    exigir(proibido not in acess_obj,
           f"acessibilidade_objetivo.dart (puro) não pode usar {proibido}")

for nome in ("automacao_objetivo.dart", "tela_objetivo.dart",
             "objetivo_acessibilidade.dart",
             "acessibilidade_orientada_objetivo.dart"):
    copia = ler(LIB / "core" / nome)
    exigir("class BarraDeParada" in copia,
           f"{nome} precisa ser cópia do núcleo de objetivo")

serv_obj = ler(LIB / "services" / "acessibilidade_objetivo_service.dart")
for termo, desc in (
    ("class AcessibilidadeObjetivoService", "serviço do objetivo"),
    ("iniciarObjetivo", "inicia o objetivo"),
    ("parar()", "para a automação"),
    ("paradaPedida", "expõe a parada"),
):
    exigir(termo in serv_obj, f"acessibilidade_objetivo_service.dart sem {desc}")

pagina_obj = ler(LIB / "services" / "acessibilidade_objetivo_page.dart")
for termo, desc in (
    ("barra-stop", "botão da barra de PARAR"),
    ("PARAR", "rótulo PARAR"),
    ("acessibilidade-objetivo", "campo do objetivo"),
):
    exigir(termo in pagina_obj, f"acessibilidade_objetivo_page.dart sem {desc}")

teste_obj = "tool/acessibilidade_objetivo_test.dart"
exigir(teste_obj in dart_core,
       f"{teste_obj} precisa estar em tests/test_dart_core.py")
exigir((APP / teste_obj).is_file(), f"{teste_obj} ausente")
fonte_obj = ler(APP / teste_obj)
for termo, desc in (
    ("appsBloqueadosNaAutomacao", "testa apps bloqueados"),
    ("campoDeSenha", "testa campo de senha"),
    ("naoDigita", "testa que não digita"),
    ("interpretarObjetivo", "testa o objetivo"),
    ("BarraDeParada", "testa a barra de PARAR"),
    ("pararTudoNaTela", "testa parar tudo"),
    ("resultadoApareceuNaTela", "testa verificação de resultado"),
    ("Escopo", "testa o escopo" if False else "escopo"),
):
    pass
for termo in ("appsBloqueadosNaAutomacao", "campoDeSenha", "naoDigita",
              "interpretarObjetivo", "BarraDeParada", "pararTudoNaTela",
              "resultadoApareceuNaTela", "escopoDaAutomacaoObjetivo"):
    exigir(termo in fonte_obj, f"acessibilidade_objetivo_test.dart sem {termo}")

fase7_doc = ler(RAIZ / "docs" / "FASE-7-TRABALHO-COMPLEXO.md")
exigir("## 7G" in fase7_doc, "documento da Fase 7 sem a seção 7G")
exigir((RAIZ / "docs" / "relatorios" / "2026-12-24_fase-7g.md").is_file(),
       "relatório do bloco 7G ausente")


# -------------------------------- Bloco 7H: canais remotos e MCP
canais = ler(LIB / "core" / "canais_remotos.dart")
for termo, desc in (
    ("canaisSuportados", "canais suportados fechados"),
    ("canalSuportado(", "consulta de canal suportado"),
    ("MensagemDeCanal", "mensagem de canal"),
    ("ConfiguracaoCanal", "configuração de canal"),
    ("ConfiguracaoTelegram", "configuração do Telegram"),
    ("remetentePermitido", "autorização de remetente"),
    ("paraMapaSeguro", "mapa seguro sem segredo"),
    ("CanalRemoto", "interface de canal remoto"),
    ("HistoricoCompartilhado", "histórico compartilhado"),
    ("pedidoDeCanalRemoto", "reconhece pedido de canal"),
    ("mensagemDeCanal", "monta mensagem de canal"),
    ("limiteAnexosCanal = 5", "limite de anexos"),
    ("limiteCaracteresCanal = 4000", "limite de caracteres"),
    ("paraJsonl", "JSONL idempotente"),
    ("deJsonl", "leitura de JSONL"),
):
    exigir(termo in canais, f"canais_remotos.dart sem {desc}")
for proibido in ("package:flutter", "dart:io", "http.", "SharedPreferences"):
    exigir(proibido not in canais,
           f"canais_remotos.dart (puro) não pode usar {proibido}")

for nome in ("canais.dart", "canais_remoto.dart", "canal_remoto.dart",
             "canais_remotos_mcp.dart", "canais_mcp.dart", "remotos_mcp.dart"):
    copia = ler(LIB / "core" / nome)
    exigir("class HistoricoCompartilhado" in copia,
           f"{nome} precisa ser cópia do núcleo de canais")

mcp = ler(LIB / "core" / "mcp.dart")
for termo, desc in (
    ("versaoMcp = '2024-11-05'", "versão do protocolo MCP"),
    ("PedidoMcp", "pedido JSON-RPC"),
    ("RespostaMcp", "resposta JSON-RPC"),
    ("ErroMcp", "erro JSON-RPC"),
    ("deJson", "leitura de JSON"),
    ("paraJson", "escrita de JSON"),
    ("FerramentaMcp", "ferramenta MCP"),
    ("RecursoMcp", "recurso MCP"),
    ("PromptMcp", "prompt MCP"),
    ("ServidorMcp", "servidor MCP"),
    ("RegistroMcp", "registro MCP"),
    ("comandoMcpPermitido", "comando permitido"),
    ("pedidoDeMcp", "reconhece pedido de MCP"),
    ("limiteServidoresMcp = 20", "limite de servidores"),
    ("limiteFerramentasMcp = 100", "limite de ferramentas"),
    ("metodoMcpToolsList", "método tools/list"),
    ("metodoMcpToolsCall", "método tools/call"),
):
    exigir(termo in mcp, f"mcp.dart sem {desc}")
for proibido in ("package:flutter", "dart:io", "http.", "SharedPreferences"):
    exigir(proibido not in mcp,
           f"mcp.dart (puro) não pode usar {proibido}")

combinado = ler(LIB / "core" / "canais_e_mcp.dart")
exigir("canais_remotos.dart" in combinado or "export" in combinado,
       "canais_e_mcp.dart precisa reunir os dois núcleos")

serv_canais = ler(LIB / "services" / "canais_remotos_service.dart")
for termo, desc in (
    ("class CanaisRemotosService", "serviço de canais remotos"),
    ("enviar", "envia mensagem"),
    ("receber", "recebe mensagens"),
):
    exigir(termo in serv_canais, f"canais_remotos_service.dart sem {desc}")

serv_mcp = ler(LIB / "services" / "mcp_service.dart")
for termo, desc in (
    ("class McpService", "serviço MCP"),
    ("registrarServidor", "registra servidor"),
    ("registrarFerramenta", "registra ferramenta"),
    ("ferramentaPorNome", "busca ferramenta"),
    ("montarPedido", "monta pedido"),
):
    exigir(termo in serv_mcp, f"mcp_service.dart sem {desc}")

for teste, rotulo in (
    ("tool/canais_remotos_test.dart", "canais remotos"),
    ("tool/mcp_test.dart", "MCP"),
):
    exigir(teste in dart_core, f"{teste} precisa estar em tests/test_dart_core.py")
    exigir((APP / teste).is_file(), f"{teste} ausente")
fonte_canais = ler(APP / "tool" / "canais_remotos_test.dart")
for termo in ("canalSuportado", "ConfiguracaoTelegram", "HistoricoCompartilhado",
              "pedidoDeCanalRemoto", "paraJsonl", "deJsonl"):
    exigir(termo in fonte_canais, f"canais_remotos_test.dart sem {termo}")
fonte_mcp = ler(APP / "tool" / "mcp_test.dart")
for termo in ("PedidoMcp", "RespostaMcp", "FerramentaMcp", "RegistroMcp",
              "comandoMcpPermitido", "pedidoDeMcp"):
    exigir(termo in fonte_mcp, f"mcp_test.dart sem {termo}")

fase7_doc = ler(RAIZ / "docs" / "FASE-7-TRABALHO-COMPLEXO.md")
exigir("## 7H" in fase7_doc, "documento da Fase 7 sem a seção 7H")
exigir((RAIZ / "docs" / "relatorios" / "2026-12-24_fase-7h.md").is_file(),
       "relatório do bloco 7H ausente")

# --------------------------------------------------------------------- Docs
exigir((RAIZ / "docs" / "FASE-7-TRABALHO-COMPLEXO.md").is_file(),
       "documento da Fase 7 ausente")
exigir((RAIZ / "docs" / "relatorios" / "2026-12-24_fase-7a.md").is_file(),
       "relatório do bloco 7A ausente")

# ------------------------------------------------------ Bloco 7B: laço agente
laco = ler(LIB / "core" / "laco_agente.dart")
for termo, desc in (
    ("enum PassoAgente", "etapas do laço"),
    ("planejar,", "etapa planejar"),
    ("agir,", "etapa agir"),
    ("observar,", "etapa observar"),
    ("corrigir,", "etapa corrigir"),
    ("concluir,", "etapa concluir"),
    ("bloquear,", "etapa bloquear"),
    ("class LimiteDoLaco", "tetos do laço"),
    ("maxPassos = 8", "teto de 8 passos"),
    ("maxRepeticoes = 2", "teto de 2 repetições"),
    ("prazoSegundos = 120", "prazo de 120 s"),
    ("class EstadoAgente", "estado do agente"),
    ("proximoPasso(", "próxima etapa"),
    ("detectarRepeticao(", "detecção de repetição"),
    ("pararPorEmergencia", "parada de emergência"),
    ("class ParadaDeEmergencia", "parada global"),
    ("podeConcluir(", "conclusão com recibo ok"),
    ("todosOsRecibosOk", "todos os recibos ok"),
    ("respostaHonestaQuandoBloqueado", "resposta honesta"),
    ("Não concluí o pedido", "bloqueio diz que não concluiu"),
    ("interpretarPlanejamento", "leitura do planejador"),
    ("mensagensDoPlanejador", "prompt do planejador"),
    ("objetivoMultiEtapa", "gatilho de multi-etapa"),
    ("executarLacoDeAgente", "laço executável"),
    ("detectarRepeticao(estado.passos", "repetição checada no ciclo"),
    ("excedeuPassos", "teto de passos no ciclo"),
    ("excedeuPrazo", "prazo no ciclo"),
):
    exigir(termo in laco, f"laco_agente.dart sem {desc}")
for proibido in ("package:flutter", "dart:io", "http.", "SharedPreferences"):
    exigir(proibido not in laco,
           f"laco_agente.dart (puro) não pode usar {proibido}")
voz_bloqueio = laco.split("String respostaHonestaQuandoBloqueado")[-1]
voz_bloqueio = voz_bloqueio.split("class DecisaoDoPlanejador")[0]
exigir("feito" not in voz_bloqueio.lower().replace("limite", ""),
       "resposta de bloqueio não pode usar a palavra de sucesso")

agente = ler(LIB / "services" / "agente_service.dart")
for termo, desc in (
    ("class AgenteService", "serviço do agente"),
    ("executarLacoDeAgente", "usa o laço puro"),
    ("ExecutorFerramentas", "usa o executor único do 7A"),
    ("executarComRoteador", "executor padrão pelo roteador"),
    ("ReciboFerramenta", "trabalha com recibos"),
    ("recibos.adicionar", "guarda os recibos"),
    ("concluido", "informa conclusão"),
    ("mensagem: resultado.mensagem", "devolve a frase do laço"),
):
    exigir(termo in agente, f"agente_service.dart sem {desc}")

for termo, desc in (
    ("laco_agente.dart", "conversa importa o laço"),
    ("agente_service.dart", "conversa importa o serviço do agente"),
    ("objetivoMultiEtapa(texto)", "ativa o laço só em objetivo multi-etapa"),
    ("_executarLacoDeAgente", "método do laço na conversa"),
    ("AgenteService(", "cria o serviço do agente"),
    ("service.complete(quem.id, mensagens)",
     "provedor só decide o próximo passo"),
    ("resultado.concluido", "conclusão vem do laço"),
    ("recibo: resultado.reciboFinal", "recibo final chega à conversa"),
    ("ParadaDeEmergencia.parar()", "parar cancela o laço"),
    ("ParadaDeEmergencia.limpar()", "laço novo limpa a parada"),
):
    exigir(termo in voz, f"voice_conversation_page.dart sem {desc}")
for termo, desc in (
    ("laco_agente.dart", "tarefas importam a parada do laço"),
    ("ParadaDeEmergencia.parar()", "para tudo aciona a emergência"),
):
    exigir(termo in tarefas, f"tarefas_da_voz.dart sem {desc}")

laco_test = "tool/laco_agente_test.dart"
exigir(laco_test in dart_core,
       f"{laco_test} precisa estar em tests/test_dart_core.py")
exigir((APP / laco_test).is_file(), f"{laco_test} ausente")
laco_fonte = ler(APP / laco_test)
for termo, desc in (
    ("executarLacoDeAgente", "roda o laço no teste"),
    ("detectarRepeticao", "testa repetição"),
    ("pararPorEmergencia", "testa parada de emergência"),
    ("limite de 2 passos", "testa o teto de passos"),
    ("resposta honesta", "testa bloqueio honesto"),
    ("não usa a palavra feita", "confere ausência da palavra de sucesso"),
    ("exemplo do roteiro é multi-etapa", "testa o gatilho de multi-etapa"),
):
    exigir(termo in laco_fonte, f"laco_agente_test.dart sem {desc}")

exigir((RAIZ / "docs" / "relatorios" / "2026-12-24_fase-7b.md").is_file(),
       "relatório do bloco 7B ausente")

# --------------------------------------------- Bloco 7C: planos persistentes
plano = ler(LIB / "core" / "plano_persistente.dart")
for termo, desc in (
    ("enum EstadoTarefa", "estados da tarefa"),
    ("pendente(", "estado pendente"),
    ("emCurso(", "estado em curso"),
    ("esperandoPermissao(", "estado esperando permissão"),
    ("concluida(", "estado concluída"),
    ("falhou(", "estado falhou"),
    ("cancelada(", "estado cancelada"),
    ("class PassoPersistente", "passo persistente"),
    ("class PlanoPersistente", "plano persistente"),
    ("retomarDe(", "retomada do plano"),
    ("planoVencido(", "vencimento do plano"),
    ("proximoPassoPendente", "próximo passo pendente"),
    ("comPassoConcluido", "registro do recibo no passo"),
    ("criarPlano(", "criação de plano"),
    ("planosDeJson(", "leitura da lista"),
    ("planosParaJson(", "gravação da lista"),
    ("adicionarPlano(", "limite e ordem dos planos"),
    ("chavePlanos = 'jarvis.planos.v1'", "chave da Fase 7C"),
    ("limitePlanos = 10", "limite de 10 planos"),
    ("validadePlano = Duration(days: 7)", "validade de 7 dias"),
    ("enum TipoAviso", "tipos de aviso"),
    ("avisoDoPlano(", "aviso do plano"),
    ("deveNotificar(", "só avisa quando precisa"),
    ("versaoPlano = 1", "JSON versionado"),
):
    exigir(termo in plano, f"plano_persistente.dart sem {desc}")
for proibido in ("package:flutter", "dart:io", "http.", "SharedPreferences"):
    exigir(proibido not in plano,
           f"plano_persistente.dart (puro) não pode usar {proibido}")

loja_planos = ler(LIB / "services" / "planos_store.dart")
for termo, desc in (
    ("class PlanosStore", "armazenamento dos planos"),
    ("SharedPreferences", "preferências do aparelho"),
    ("chavePlanos", "chave jarvis.planos.v1"),
    ("listar()", "listagem"),
    ("salvar(", "gravar plano"),
    ("apagar(", "apagar plano"),
    ("retomar(", "retomar plano"),
    ("listarRetomaveis(", "planos retomáveis"),
    ("planosParaJson", "gravação em JSON"),
    ("planosDeJson", "leitura do JSON"),
):
    exigir(termo in loja_planos, f"planos_store.dart sem {desc}")

abre_planos = ler(LIB / "services" / "planos_ao_abrir.dart")
for termo, desc in (
    ("class PlanosAoAbrir", "retomada na abertura"),
    ("retomarDe(", "usa a decisão de retomada"),
    ("esperarPermissao", "permissão pendente não executa"),
    ("avisoDoPlano", "aviso calculado pelo plano"),
    ("TipoAviso.nenhum", "plano em curso não notifica"),
    ("notificar", "canal de notificação"),
    ("com.jarvis.nova/briefing", "mesmo canal de aviso do briefing"),
    ("comPassoConcluido", "grava o recibo de cada passo"),
    ("listarRetomaveis", "só planos ainda retomáveis"),
    ("static void iniciar()", "abertura sem segurar a tela"),
):
    exigir(termo in abre_planos, f"planos_ao_abrir.dart sem {desc}")
trecho_aviso = abre_planos.split("static Future<void> _avisarSePreciso(")[-1]
trecho_aviso = trecho_aviso.split("\n  /// Retoma")[0]
exigir("avisoDoPlano(plano) == TipoAviso.nenhum" in trecho_aviso,
       "notificação só sai em resultado, bloqueio ou decisão")

main_dart = ler(LIB / "main.dart")
exigir("planos_ao_abrir.dart" in main_dart,
       "main.dart precisa importar planos_ao_abrir.dart")
exigir("PlanosAoAbrir.iniciar();" in main_dart,
       "main.dart precisa chamar PlanosAoAbrir.iniciar() na abertura")

plano_pagina = LIB / "services" / "planos_page.dart"
exigir(plano_pagina.is_file(), "planos_page.dart ausente")
exigir("class PlanosPage" in ler(plano_pagina),
       "planos_page.dart sem a tela PlanosPage")
bloco117 = ler(RAIZ / "tests" / "test_bloco_117.py")
exigir('"planos":' in bloco117,
       "tela planos precisa estar em EXCLUIDOS do test_bloco_117.py")

trecho_prefixos = ler(LIB / "core" / "backup.dart").split(
    "prefixosDePreferencia")[1].split("];")[0]
exigir("jarvis.planos" not in trecho_prefixos,
       "planos guardados ficam fora do backup")

teste_plano = "tool/plano_persistente_test.dart"
exigir(teste_plano in dart_core,
       f"{teste_plano} precisa estar em tests/test_dart_core.py")
exigir((APP / teste_plano).is_file(), f"{teste_plano} ausente")
fonte_plano = ler(APP / teste_plano)
for termo, desc in (
    ("retomarDe(", "testa retomada"),
    ("planoVencido", "testa vencimento"),
    ("limite de 10 planos", "testa o limite de planos"),
    ("texto quebrado vira vazio", "testa JSON corrompido"),
    ("esperandoPermissao", "testa permissão pendente"),
    ("recibos dos passos 1 e 2", "testa retomada do passo 3 com recibos"),
    ("avisoDoPlano", "testa notificação só em resultado/bloqueio/decisão"),
):
    exigir(termo in fonte_plano, f"plano_persistente_test.dart sem {desc}")

exigir((RAIZ / "docs" / "relatorios" / "2026-12-24_fase-7c.md").is_file(),
       "relatório do bloco 7C ausente")

exigir((RAIZ / "docs" / "FASE-7-TRABALHO-COMPLEXO.md").is_file(),
       "documento da Fase 7 ausente")

# --------------------------------------------------------- Bloco 7D: web/SSRF
web_segura = ler(LIB / "core" / "web_segura.dart")
for termo, desc in (
    ("urlPermitidaParaBusca(", "consulta de URL permitida"),
    ("motivoUrlBloqueada(", "motivo do bloqueio"),
    ("motivoIpv4(", "checagem de IPv4"),
    ("motivoIpv6(", "checagem de IPv6"),
    ("motivoRedirecionamentoBloqueado(", "bloqueio de redirecionamento"),
    ("redirecionamentoSeguro(", "redirecionamento seguro"),
    ("limiteBytesPagina = 2 * 1024 * 1024", "teto de 2 MB"),
    ("limiteTextos = 5", "teto de 5 textos"),
    ("só http ou https são aceitos", "só http/https"),
    ("uri.userInfo.isNotEmpty", "bloqueia credenciais na URL"),
    ("host == 'localhost'", "bloqueia localhost"),
    ("host.endsWith('.local')", "bloqueia .local"),
    ("host.endsWith('.internal')", "bloqueia .internal"),
    ("a == 10", "bloqueia 10/8"),
    ("a == 127", "bloqueia loopback"),
    ("a == 169 && b == 254", "bloqueia link-local"),
    ("a == 172 && b >= 16 && b <= 31", "bloqueia 172.16/12"),
    ("a == 192 && b == 168", "bloqueia 192.168/16"),
    ("host == '::1'", "bloqueia IPv6 loopback"),
    ("host.startsWith('fc') || host.startsWith('fd')", "bloqueia IPv6 interno"),
    ("host.startsWith('fe8')", "bloqueia IPv6 link-local"),
    ("host.startsWith('::ffff:')", "bloqueia IPv4 mapeado em IPv6"),
):
    exigir(termo in web_segura, f"web_segura.dart sem {desc}")
for proibido in ("package:flutter", "dart:io", "http.", "SharedPreferences"):
    exigir(proibido not in web_segura,
           f"web_segura.dart (puro) não pode usar {proibido}")
exigir("motivoUrlBloqueada(de)" in web_segura,
       "redirecionamento precisa conferir a origem bloqueada também")
exigir("return motivoUrlBloqueada(para)" in web_segura,
       "redirecionamento precisa conferir o destino pela mesma regra")

web_busca = ler(LIB / "core" / "web_busca.dart")
for termo, desc in (
    ("class ResultadoBuscaWeb", "resultado da busca"),
    ("class FonteCitada", "fonte citada"),
    ("limiteCaracteresTexto = 24000", "limite do texto extraído"),
    ("limiteCaracteresCitacao = 240", "limite do trecho citado"),
    ("extrairTextoDaPagina(", "extração de HTML"),
    ("trechoParaCitacao(", "trecho para citação"),
    ("tituloDaPagina(", "título da página"),
    ("consultaDeBuscaWeb(", "reconhece o pedido de busca"),
    ("montarResumoComFontes(", "resumo com citação"),
    ("_blocoRemovido", "remove script/style/head"),
    ("&amp;", "decodifica entidades"),
    ("Não encontrei fontes", "sem fonte não inventa resumo"),
    ("fontes citadas", "resumo cita as fontes"),
    ("urlPermitidaParaBusca(f.url)", "descarta fonte com URL bloqueada"),
):
    exigir(termo in web_busca, f"web_busca.dart sem {desc}")
for proibido in ("package:flutter", "dart:io", "http.", "SharedPreferences"):
    exigir(proibido not in web_busca,
           f"web_busca.dart (puro) não pode usar {proibido}")

web_service = ler(LIB / "services" / "web_busca_service.dart")
for termo, desc in (
    ("class WebBuscaException", "falha traduzida"),
    ("class WebBuscaService", "serviço de busca web"),
    ("FonteCitada", "devolve fonte citável"),
    ("motivoUrlBloqueada(", "checa SSRF"),
    ("redirecionamentoSeguro(", "checa redirecionamento"),
    ("followRedirects = false", "não segue redirecionamento automático"),
    ("TimeoutException", "prazo de rede"),
    ("Duration(seconds: 15)", "prazo de 15 s"),
    ("limiteBytesPagina", "teto de bytes da página"),
    ("User-Agent", "identificação do app"),
    ("utf8.decode(bytes, allowMalformed: true)", "charset inválido não derruba"),
    ("pt.wikipedia.org", "fonte pública sem chave"),
):
    exigir(termo in web_service, f"web_busca_service.dart sem {desc}")
trecho_baixar = web_service.split("Future<String> _baixarSeguro(")[-1]
pos_bloqueio = trecho_baixar.find("motivoUrlBloqueada(")
pos_get = trecho_baixar.find("_client.send(")
exigir(pos_bloqueio >= 0 and pos_get > pos_bloqueio,
       "SSRF: motivoUrlBloqueada precisa vir antes de qualquer GET")
pos_redir = trecho_baixar.find("redirecionamentoSeguro(")
pos_salto = trecho_baixar.find("return _baixarSeguro(")
exigir(pos_redir >= 0 and pos_salto > pos_redir,
       "SSRF: todo salto de redirecionamento passa por redirecionamentoSeguro")
exigir("WebBuscaException" in trecho_baixar,
       "recusa SSRF lança WebBuscaException")

for termo, desc in (
    ("id: 'web.buscar'", "ferramenta web.buscar no registro"),
    ("pesquisar na web com citação da fonte", "nome da ferramenta web"),
):
    exigir(termo in ferramentas, f"ferramentas.dart sem {desc}")
registro_web = ferramentas.split("id: 'web.buscar'")[-1].split("FerramentaRegistro(")[0]
exigir("RiscoFerramenta.ler" in registro_web,
       "web.buscar é de leitura (risco ler)")
exigir("obrigatorio: true" in registro_web,
       "web.buscar exige o parâmetro consulta")

for termo, desc in (
    ("OrigemRota.web", "origem web no roteador"),
    ("consultaDeBuscaWeb(", "roteia busca web"),
    ("'web.buscar'", "rota web.buscar"),
):
    exigir(termo in roteador, f"roteador.dart sem {desc}")
for termo, desc in (
    ("OrigemRota.web", "executor atende a rota web"),
    ("WebBuscaService", "executor usa a busca web"),
    ("montarResumoComFontes(", "executor fecha com resumo citado"),
    ("reciboDeFalha", "falha da busca vira recibo de falha"),
):
    exigir(termo in executor, f"executor_ferramentas.dart sem {desc}")

voz = ler(LIB / "services" / "voice_conversation_page.dart")
for termo, desc in (
    ("consultaDeBuscaWeb(", "conversa reconhece “pesquisa X”"),
    ("_responderBuscaWeb(", "resposta da busca web na conversa"),
    ("WebBuscaService()", "conversa usa o serviço de busca"),
    ("montarResumoComFontes(", "conversa responde só com trecho citado"),
    ("BlocoCartao(", "cartão com link da fonte"),
    ("TipoPalco.noticia", "cartão de fonte no chat"),
    ("WebBuscaException", "falha da busca tratada na conversa"),
    ("blocos: blocos ?? const []", "mensagem aceita blocos"),
):
    exigir(termo in voz, f"voice_conversation_page.dart sem {desc}")

for nome in ("tool/web_segura_test.dart", "tool/web_busca_test.dart"):
    exigir(nome in dart_core,
           f"{nome} precisa estar em tests/test_dart_core.py")
    exigir((APP / nome).is_file(), f"{nome} ausente")
seg_test = ler(APP / "tool" / "web_segura_test.dart")
for termo in ("urlPermitidaParaBusca", "redirecionamentoSeguro",
              "169.254.169.254", "[::1]", "file:///etc/passwd"):
    exigir(termo in seg_test, f"web_segura_test.dart sem {termo}")
busca_test = ler(APP / "tool" / "web_busca_test.dart")
for termo in ("extrairTextoDaPagina", "trechoParaCitacao",
              "consultaDeBuscaWeb", "montarResumoComFontes",
              "não inventa"):
    exigir(termo in busca_test, f"web_busca_test.dart sem {termo}")

# ----------------------------------- Planos ligados à conversa (7C/7D)
plano_conversa = ler(LIB / "core" / "plano_da_conversa.dart")
for termo, desc in (
    ("planoDeResultadoDoAgente(", "laço vira plano guardado"),
    ("pedidoDeListarPlanos(", "reconhece “meus planos”"),
    ("respostaDosPlanos(", "resposta com estado real"),
    ("EstadoTarefa.concluida", "laço concluído vira plano concluído"),
    ("EstadoTarefa.esperandoPermissao", "pendente vira esperando permissão"),
    ("EstadoTarefa.falhou", "laço bloqueado vira plano falhou"),
    ("recibo.ok", "estado do passo vem do recibo"),
    ("Nenhum plano guardado", "sem plano responde honesto"),
):
    exigir(termo in plano_conversa, f"plano_da_conversa.dart sem {desc}")
for proibido in ("package:flutter", "dart:io", "http.", "SharedPreferences"):
    exigir(proibido not in plano_conversa,
           f"plano_da_conversa.dart (puro) não pode usar {proibido}")
for termo, desc in (
    ("plano_da_conversa.dart", "conversa importa a ponte de planos"),
    ("planos_store.dart", "conversa importa o armazenamento de planos"),
    ("planos_store.dart", "conversa importa o armazenamento de planos"),
    ("planoDeResultadoDoAgente(resultado)", "laço executado vira plano"),
    ("PlanosStore.abrir()).salvar(planoDoLaco)", "plano do laço é guardado"),
    ("pedidoDeListarPlanos(texto)", "“meus planos” atende na conversa"),
    ("respostaDosPlanos(guardados)", "resposta usa os planos guardados"),
):
    exigir(termo in voz, f"voice_conversation_page.dart sem {desc}")
for termo, desc in (
    ("planoDeResultadoDoAgente(", "teste da ponte do laço"),
    ("pedidoDeListarPlanos(", "teste de “meus planos”"),
    ("respostaDosPlanos(", "teste da resposta de planos"),
    ("laço bloqueado vira plano falhou", "teste do laço bloqueado"),
    ("recibo pendente vira plano esperando permissão", "teste do pendente"),
):
    exigir(termo in fonte_plano, f"plano_persistente_test.dart sem {desc}")

# ----------------------------------- Bloco 7E: sandbox e delegação ao PC
sandbox = ler(LIB / "core" / "sandbox_codigo.dart")
for termo, desc in (
    ("protocoloSandbox = 'jarvis/sandbox/1'", "protocolo do sandbox"),
    ("tamanhoMaximoCodigo = 8000", "teto de código"),
    ("tamanhoMaximoSaida = 4000", "teto de saída"),
    ("prazoSandboxSegundos = 10", "prazo padrão"),
    ("prazoMaximoSandboxSegundos = 30", "prazo máximo"),
    ("validadeNonceSandboxSegundos = 300", "validade do nonce"),
    ("enum ModoSandbox", "modos do sandbox"),
    ("restrito(", "modo restrito do celular"),
    ("linguagensSandbox", "lista fechada de linguagens"),
    ("linguagemSandboxPython", "Python na lista"),
    ("linguagemSandboxJavascript", "JavaScript na lista"),
    ("linguagemSandboxDe(", "linguagem pelo id"),
    ("class PedidoSandbox", "pedido de sandbox"),
    ("validarPedidoSandbox(", "validação do pedido"),
    ("sinaisDeRiscoDoCodigo(", "sinais de risco do código"),
    ("respostaDoModoRestrito(", "resposta honesta do celular"),
    ("Nada rodou aqui", "modo restrito declara que nada rodou"),
    ("class ResultadoSandbox", "resultado do sandbox"),
    ("idDeSandbox(", "id do pedido"),
    ("pedidoDeSandbox(", "envelope do pedido"),
    ("pedidoDeSandboxNoTexto(", "reconhece o comando com código"),
    ("lerRespostaDeSandbox(", "leitura da resposta do PC"),
    ("codigoSaida", "registro de término do processo"),
    ("ArgumentError", "pedido torto é erro de código"),
):
    exigir(termo in sandbox, f"sandbox_codigo.dart sem {desc}")
for proibido in ("package:flutter", "dart:io", "http.", "SharedPreferences"):
    exigir(proibido not in sandbox,
           f"sandbox_codigo.dart (puro) não pode usar {proibido}")
trecho_restrito = sandbox.split("String respostaDoModoRestrito(")[-1]
trecho_restrito = trecho_restrito.split("class ResultadoSandbox")[0]
exigir("O celular não roda" in trecho_restrito,
       "modo restrito precisa dizer que o celular não roda código")
for palavra in ("feito", "executado", "concluído"):
    exigir(palavra not in trecho_restrito.lower(),
           f"modo restrito não pode usar a palavra de sucesso: {palavra}")
exigir("while\\s*\\(\\s*true" in sandbox or "while" in sandbox,
       "sinais de risco cobrem laço infinito")
exigir("pedidoDeSandbox(pedido:" in sandbox
       or "pedidoDeSandbox(\n" in sandbox
       or "validarPedidoSandbox(pedido)" in sandbox,
       "envelope valida o pedido antes de montar")

servico_sandbox = ler(LIB / "services" / "sandbox_codigo_service.dart")
for termo, desc in (
    ("class SandboxCodigoService", "serviço do sandbox"),
    ("rotaSandbox = '/jarvis/sandbox'", "rota do sandbox no PC"),
    ("pedidoDeSandbox(", "monta o envelope"),
    ("lerRespostaDeSandbox(", "lê a resposta do PC"),
    ("credencial.canalSeguro", "exige certificado preso"),
    ("impressaoConfiada: credencial.certificado", "prende a impressão do PC"),
    ("abrirPareamentoStore", "lê o pareamento do aparelho"),
    ("respostaDoModoRestrito(", "sem PC responde no modo restrito"),
    ("sinaisDeRiscoDoCodigo(", "mostra os sinais de risco"),
    ("delegarDoAparelho(", "caminho do aparelho"),
    ("modoRestrito(", "modo restrito isolado"),
):
    exigir(termo in servico_sandbox, f"sandbox_codigo_service.dart sem {desc}")
for proibido in ("'http://", '"http://', "dart:io"):
    exigir(proibido not in servico_sandbox,
           f"sandbox_codigo_service.dart não pode usar {proibido}")

pc_sandbox = ler(RAIZ / "platforms" / "desktop" / "sandbox_codigo.js")
for termo, desc in (
    ("PROTOCOLO_SANDBOX = 'jarvis/sandbox/1'", "protocolo do sandbox"),
    ("LINGUAGENS_SANDBOX", "lista fechada de linguagens"),
    ("python:", "Python no PC"),
    ("javascript:", "JavaScript no PC"),
    ("TAMANHO_MAXIMO_CODIGO = 8000", "teto de código no PC"),
    ("TAMANHO_MAXIMO_SAIDA = 4000", "teto de saída no PC"),
    ("PRAZO_MAXIMO_MS = 30000", "prazo máximo no PC"),
    ("validarPedidoSandbox(", "validação no PC"),
    ("executarIsolado(", "execução em processo separado"),
    ("spawn(config.comando, [...config.args, codigo], {", "processo separado com argumentos"),
    ("shell: false", "sem shell"),
    ("mkdtempSync", "pasta temporária por pedido"),
    ("rmSync", "pasta temporária apagada"),
    ("SIGKILL", "encerra o processo no prazo"),
    ("env: ambiente", "ambiente mínimo"),
    ("process.env.PATH", "só o PATH do ambiente mínimo"),
    ("não é contêiner", "declara o limite: não é contêiner"),
):
    exigir(termo in pc_sandbox, f"sandbox_codigo.js sem {desc}")
exigir("shell: true" not in pc_sandbox, "sandbox_codigo.js não pode usar shell")

controle_js = ler(RAIZ / "platforms" / "desktop" / "controle.js")
for termo, desc in (
    ("/jarvis/sandbox", "rota do sandbox no servidor de controle"),
    ("sandbox_codigo.js", "servidor usa o módulo do sandbox"),
    ("executarSandbox", "executor do sandbox injetável"),
    ("receberSandbox", "tratamento da rota do sandbox"),
    ("TAMANHO_MAXIMO_SANDBOX", "corpo maior para código"),
):
    exigir(termo in controle_js, f"controle.js sem {desc}")
main_js = ler(RAIZ / "platforms" / "desktop" / "main.js")
for termo, desc in (
    ("sandbox_codigo.js", "app do PC usa o módulo do sandbox"),
    ("executarSandbox: (pedido) => SANDBOX.executarIsolado(pedido)",
     "app do PC liga o sandbox ao servidor"),
    ("SANDBOX.LINGUAGENS_SANDBOX", "estado do controle mostra as linguagens"),
):
    exigir(termo in main_js, f"main.js sem {desc}")

for termo, desc in (
    ("id: 'codigo.executar'", "ferramenta codigo.executar no registro"),
    ("rodar código no sandbox do PC pareado", "nome da ferramenta de código"),
):
    exigir(termo in ferramentas, f"ferramentas.dart sem {desc}")
registro_codigo = ferramentas.split("id: 'codigo.executar'")[-1].split("FerramentaRegistro(")[0]
exigir("RiscoFerramenta.irreversivel" in registro_codigo,
       "codigo.executar é irreversível (pede confirmação)")
for parametro in ("linguagem", "codigo"):
    exigir(f"nome: '{parametro}', obrigatorio: true" in registro_codigo,
           f"codigo.executar exige o parâmetro {parametro}")

for termo, desc in (
    ("OrigemRota.codigo", "origem de código no roteador"),
    ("pedidoDeSandboxNoTexto(", "roteia o pedido de sandbox"),
    ("'codigo.executar'", "rota codigo.executar"),
):
    exigir(termo in roteador, f"roteador.dart sem {desc}")
for termo, desc in (
    ("OrigemRota.codigo", "executor atende a rota de código"),
    ("SandboxCodigoService", "executor usa o serviço do sandbox"),
    ("delegarDoAparelho(", "executor delega ao PC pareado"),
    ("evidencia: prova", "recibo guarda a saída do processo"),
    ("reciboDeFalha", "falha do sandbox vira recibo de falha"),
):
    exigir(termo in executor, f"executor_ferramentas.dart sem {desc}")
for termo, desc in (
    ("sandbox_codigo.dart", "conversa importa o sandbox"),
    ("sandbox_codigo_service.dart", "conversa importa o serviço do sandbox"),
    ("pedidoDeSandboxNoTexto(texto)", "conversa reconhece o pedido de sandbox"),
    ("_responderSandboxDeCodigo(", "resposta do sandbox na conversa"),
    ("SandboxCodigoService.delegarDoAparelho(pedido)",
     "conversa delega pelo serviço"),
    ("sandbox de código (", "ação registrada no recibo da conversa"),
):
    exigir(termo in voz, f"voice_conversation_page.dart sem {desc}")

for nome, rotulo in (
    ("tool/sandbox_codigo_test.dart", "sandbox de código"),
):
    exigir(nome in dart_core,
           f"{nome} precisa estar em tests/test_dart_core.py")
    exigir((APP / nome).is_file(), f"{nome} ausente")
sb_test = ler(APP / "tool" / "sandbox_codigo_test.dart")
for termo, desc in (
    ("pedidoDeSandboxNoTexto", "testa o comando de sandbox"),
    ("respostaDoModoRestrito", "testa o modo restrito"),
    ("validarPedidoSandbox", "testa a validação"),
    ("lerRespostaDeSandbox", "testa a leitura da resposta"),
    ("sinaisDeRiscoDoCodigo", "testa os sinais de risco"),
    ("Nada rodou aqui", "testa a declaração do modo restrito"),
    ("não usa a palavra feita", "testa ausência da palavra de sucesso"),
    ("não é sucesso", "testa que ok sem prova não vira sucesso"),
):
    exigir(termo in sb_test, f"sandbox_codigo_test.dart sem {desc}")

node_sandbox = RAIZ / "tests" / "test_sandbox_pc.js"
exigir(node_sandbox.is_file(), "tests/test_sandbox_pc.js ausente")
node_fonte = ler(node_sandbox)
for termo, desc in (
    ("LINGUAGENS_SANDBOX", "testa a lista fechada"),
    ("validarPedidoSandbox", "testa a validação no PC"),
    ("executarIsolado", "testa a execução em processo separado"),
    ("setTimeout", "testa o prazo com processo lento"),
    ("/jarvis/sandbox", "testa a rota autenticada"),
    ("503", "testa PC sem sandbox configurado"),
):
    exigir(termo in node_fonte, f"test_sandbox_pc.js sem {desc}")
exigir("node tests/test_sandbox_pc.js" in test_all,
       "node tests/test_sandbox_pc.js precisa rodar em npm run test:all")
exigir(test_all.index("node tests/test_sandbox_pc.js")
       < test_all.index("tests/test_fase_7.py"),
       "test_sandbox_pc.js roda antes de test_fase_7.py")

# -------------------------------- Bloco 7F: memória FTS, fatos e sessão
mfts = ler(LIB / "core" / "memoria_fts.dart")
for termo, desc in (
    ("versaoFormatoMemoria = 2", "versão do formato v2"),
    ("formatoMemoriaV2 = 'jarvis-memoria-fts'", "marca do formato v2"),
    ("chaveMemoriaV2 = 'jarvis.memoria.v2'", "chave nova"),
    ("chaveMemoriaLegada = 'jarvis.memoria.v1'", "chave antiga preservada"),
    ("chaveBuscaHibrida = 'jarvis.memoria.hibrida'", "chave da híbrida"),
    ("esquemaSqliteFts5", "esquema SQLite+FTS5 pronto"),
    ("USING fts5(", "tabela virtual FTS5 no esquema"),
    ("unicode61 remove_diacritics 2", "tokenizer do FTS5"),
    ("PRAGMA user_version = 2", "versão do banco no esquema"),
    ("Não é executado no aparelho", "declara que o SQL não roda no APK"),
    ("memoriaParaJsonV2(", "gravação no formato v2"),
    ("lerMemoriaArmazenada(", "leitura com migração"),
    ("migrouDaV1", "marca da migração do v1"),
    ("corrompido", "JSON quebrado e versão futura"),
    ("class MemoriaLida", "resultado da leitura"),
    ("tokensFts(", "tokenização"),
    ("interpretarConsultaFts(", "interpreta a consulta"),
    ("class ConsultaFts", "consulta interpretada"),
    ("class IndiceFts", "índice invertido"),
    ("class ResultadoFts", "acerto lexical"),
    ("_bm25(", "escore BM25"),
    ("k1 = 1.2", "parâmetro k1 do BM25"),
    ("_pesosColuna", "pesos por coluna"),
    ("busca parcial", "fallback OU explicado"),
    ("buscarNotasFts(", "busca lexical"),
    ("enum ModoBusca", "modo da busca"),
    ("class ResultadoHibrido", "acerto híbrido"),
    ("buscarNotasHibridas(", "busca híbrida opcional"),
    ("hibrida = false", "híbrida desligada por padrão"),
    ("busca híbrida (FTS + similaridade)", "motivo diz que é híbrida"),
    ("contextoHibrido(", "contexto híbrido"),
):
    exigir(termo in mfts, f"memoria_fts.dart sem {desc}")
for proibido in ("package:flutter", "dart:io", "http.", "SharedPreferences"):
    exigir(proibido not in mfts,
           f"memoria_fts.dart (puro) não pode usar {proibido}")

fatos_core = ler(LIB / "core" / "memoria_fatos.dart")
for termo, desc in (
    ("origemFatoAutomatico = 'fato-automatico'", "origem do fato"),
    ("origemBackupDeFato = 'fato-backup'", "origem do backup"),
    ("class FatoExtraido", "fato extraído"),
    ("extrairFatosDaMensagem(", "extração automática"),
    ("não vira fato", "pergunta não vira fato"),
    ("contains('?')", "frase com interrogação é ignorada"),
    ("notaDeFato(", "nota do fato"),
    ("'Fato · ", "título do fato"),
    ("class ConflitoDeFato", "conflito de fato"),
    ("class ResultadoDosFatos", "resultado dos fatos"),
    ("aplicarFatosExtraidos(", "aplica fatos com conflito"),
    ("'fato-backup-", "nota de backup do fato"),
    ("(versão anterior)", "backup avisa que é versão anterior"),
    ("avisoDeConflitoDeFatos(", "aviso de conflito"),
):
    exigir(termo in fatos_core, f"memoria_fatos.dart sem {desc}")
for proibido in ("package:flutter", "dart:io", "http.", "SharedPreferences"):
    exigir(proibido not in fatos_core,
           f"memoria_fatos.dart (puro) não pode usar {proibido}")

sessao_core = ler(LIB / "core" / "memoria_sessao.dart")
for termo, desc in (
    ("origemResumoSessao = 'resumo-sessao'", "origem do resumo"),
    ("minimoTrocasParaResumo = 3", "mínimo de trocas"),
    ("trocasNovasPorResumo = 4", "trocas novas por resumo"),
    ("maximoResumosDeSessao = 5", "máximo de resumos"),
    ("assuntosDaSessao(", "assuntos da sessão"),
    ("resumoDeSessao(", "resumo de sessão"),
    ("'Resumo da sessão —", "título do resumo"),
    ("Assuntos:", "lista assuntos"),
    ("Perguntas:", "lista perguntas"),
    ("assuntos.isEmpty", "sem assunto não inventa resumo"),
    ("precisaDeResumoSessao(", "quando resumir"),
    ("trocasDepoisDoResumo(", "trocas ainda não resumidas"),
    ("podarResumosDeSessao(", "poda dos resumos"),
    ("ehResumoDeSessao(", "reconhece resumo"),
):
    exigir(termo in sessao_core, f"memoria_sessao.dart sem {desc}")
for proibido in ("package:flutter", "dart:io", "http.", "SharedPreferences"):
    exigir(proibido not in sessao_core,
           f"memoria_sessao.dart (puro) não pode usar {proibido}")

loja_mem = ler(LIB / "services" / "memoria_store.dart")
for termo, desc in (
    ("chaveNova = chaveMemoriaV2", "grava no formato v2"),
    ("lerMemoriaArmazenada(", "lê v2 e migra v1"),
    ("chaveMemoriaLegada", "usa a chave antiga na migração"),
    ("memoriaParaJsonV2(", "gravação v2"),
    ("buscarNotasFts(", "busca lexical pelo índice"),
    ("buscaHibridaAtiva", "preferência da busca híbrida"),
    ("definirBuscaHibrida(", "liga e desliga a híbrida"),
    ("buscarHibrida(", "busca híbrida no cofre"),
    ("buscarNotasHibridas(", "usa a busca híbrida opcional"),
    ("contextoHibrido(", "contexto híbrido quando ligada"),
    ("aprenderDaConversa(", "aprende fatos da conversa"),
    ("aplicarFatosExtraidos(", "aplica fatos salvando backup"),
    ("guardarResumoDeSessao(", "guarda resumo de sessão"),
    ("precisaDeResumoSessao(", "confere quando resumir"),
    ("podarResumosDeSessao(", "poda os resumos ao gravar"),
    ("SharedPreferences", "preferências do aparelho"),
):
    exigir(termo in loja_mem, f"memoria_store.dart sem {desc}")

pagina_mem = ler(LIB / "services" / "memoria_page.dart")
for termo, desc in (
    ("buscaHibrida", "estado da busca híbrida na tela"),
    ("memoria-busca-hibrida", "botão da busca híbrida"),
    ("_alternarHibrida", "alterna a busca híbrida"),
    ("buscarHibrida(", "tela usa a busca híbrida"),
    ("Busca híbrida ligada", "tela diz quando a híbrida está ligada"),
):
    exigir(termo in pagina_mem, f"memoria_page.dart sem {desc}")

for termo, desc in (
    ("aprenderDaConversa(", "conversa aprende fatos"),
    ("guardarResumoDeSessao(", "conversa guarda resumo de sessão"),
    ("nunca da resposta da IA", "fatos saem só da fala da pessoa"),
):
    exigir(termo in voz, f"voice_conversation_page.dart sem {desc}")

for nome, rotulo in (
    ("tool/memoria_fts_test.dart", "memória FTS"),
    ("tool/memoria_fatos_test.dart", "memória de fatos"),
):
    exigir(nome in dart_core,
           f"{nome} precisa estar em tests/test_dart_core.py")
    exigir((APP / nome).is_file(), f"{nome} ausente")
mfts_test = ler(APP / "tool" / "memoria_fts_test.dart")
for termo, desc in (
    ("lerMemoriaArmazenada", "testa migração e v2"),
    ("migrouDaV1", "testa marca de migração"),
    ("corrompido", "testa JSON quebrado e versão futura"),
    ("BM25", "testa o BM25"),
    ("prefixo", "testa prefixo"),
    ("frase", "testa frase entre aspas"),
    ("Hibrida", "testa busca híbrida"),
    ("hibrida: true", "testa híbrida ligada"),
    ("ModoBusca.fts", "testa híbrida desligada por padrão"),
    ("USING fts5(", "testa o esquema FTS5"),
):
    exigir(termo in mfts_test, f"memoria_fts_test.dart sem {desc}")
fatos_test = ler(APP / "tool" / "memoria_fatos_test.dart")
for termo, desc in (
    ("extrairFatosDaMensagem", "testa a extração"),
    ("pergunta não vira fato", "testa que pergunta não vira fato"),
    ("aplicarFatosExtraidos", "testa a aplicação"),
    ("origemBackupDeFato", "testa o backup do conflito"),
    ("(versão anterior)", "testa o aviso de versão anterior"),
    ("resumoDeSessao", "testa o resumo de sessão"),
    ("precisaDeResumoSessao", "testa quando resumir"),
    ("podarResumosDeSessao", "testa a poda dos resumos"),
    ("sessão curta não vira resumo", "testa que sessão curta não vira resumo"),
):
    exigir(termo in fatos_test, f"memoria_fatos_test.dart sem {desc}")

fase7_doc = ler(RAIZ / "docs" / "FASE-7-TRABALHO-COMPLEXO.md")
exigir("## 7F" in fase7_doc, "documento da Fase 7 sem a seção 7F")
exigir((RAIZ / "docs" / "relatorios" / "2026-12-24_fase-7f.md").is_file(),
       "relatório do bloco 7F ausente")
exigir("não tem driver SQLite" in fase7_doc or "sem driver SQLite" in fase7_doc
       or "não tem driver SQLite" in mfts,
       "limite do SQLite precisa estar declarado")

# --------------------------------------------------------------------- Docs
exigir((RAIZ / "docs" / "relatorios" / "2026-12-24_fase-7d.md").is_file(),
       "relatório do bloco 7D ausente")
exigir((RAIZ / "docs" / "relatorios" / "2026-12-24_fase-7e.md").is_file(),
       "relatório do bloco 7E ausente")

if falhas:
    for f in falhas:
        if f:
            print(f"FALHA: {f}")
    print(f"\nFase 7A: {len(falhas)} problema(s).")
    raise SystemExit(1)
print("OK: Fase 7A/7B/7C/7D/7E/7F/7G/7H — roteador único, registro e recibos; "
      "laço de agente com tetos, repetição, parada de emergência e resposta "
      "honesta; planos persistentes com retomada, aviso só em resultado/"
      "bloqueio/decisão e ligados à conversa; busca web com citação e "
      "proteção SSRF; sandbox de código com modo restrito no celular e "
      "delegação ao PC pareado em processo separado; memória com formato v2 "
      "migrado, índice FTS/BM25, busca híbrida opcional, fatos automáticos "
      "com conflito preservado e resumo de sessão; acessibilidade orientada a "
      "objetivo com barra de PARAR; canais remotos e MCP.")
