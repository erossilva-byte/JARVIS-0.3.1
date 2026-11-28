"""Bloco 140 — M4: memória que não esquece e rotinas de verdade.

Confere, no texto dos arquivos:

1. a memória de conversa existe, é Dart puro, poda por idade e limite e sabe
   buscar por assunto;
2. a conversa grava cada troca e manda o trecho relevante no contexto, num
   parâmetro próprio (sem mexer no que já existia);
3. a voz responde pergunta de memória e apaga quando o usuário pede — nada é
   apagado sozinho;
4. rotina é nome + horário + dias + vários passos, com próxima execução,
   vencida e “o que roda sem tela”;
5. a rotina é agendada pelo mesmo `AlarmManager` dos lembretes, roda as
   vencidas na abertura e reprograma depois de executar;
6. a voz cria, lista, executa e apaga rotina;
7. CHANGELOG e LEIA-ME registram o M4.

Não executa Dart, Android nem aparelho: é contrato de código.
"""
from __future__ import annotations

from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
APP = RAIZ / "flutter_app"
LIB = APP / "lib"
CORE = LIB / "core"
SERVICOS = LIB / "services"


def ler(caminho: Path) -> str:
    if not caminho.is_file():
        raise SystemExit(f"FALHOU: {caminho.relative_to(RAIZ)} não encontrado")
    return caminho.read_text(encoding="utf-8")


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        raise SystemExit(f"FALHOU: {mensagem}")


# 1. Memória de conversa.
memoria = ler(CORE / "memoria_conversa.dart")
for termo in ("class TrocaDeConversa", "List<TrocaDeConversa> podarTrocas",
              "List<TrocaDeConversa> buscarTrocas", "String contextoDeConversa",
              "String? respostaDeMemoria", "bool ehPedidoDeEsquecimento",
              "List<TrocaDeConversa> trocasAEsquecer", "diasDeMemoria",
              "limiteTrocas"):
    exigir(termo in memoria, f"memoria_conversa.dart sem {termo!r}")
exigir("import 'package:flutter" not in memoria,
       "memória de conversa não pode depender de Flutter")
exigir("fetch(" not in memoria and "http" not in memoria,
       "memória de conversa não pode ir à rede")

# 2. Gravação e contexto.
loja = ler(SERVICOS / "memoria_conversa_store.dart")
for termo in ("class MemoriaConversaStore", "jarvis.conversa.v1",
              "Future<bool> registrar", "Future<int> esquecer",
              "String contexto("):
    exigir(termo in loja, f"memoria_conversa_store.dart sem {termo!r}")
conversa = ler(SERVICOS / "voice_conversation_page.dart")
for termo in ("MemoriaConversaStore.abrir()", "_guardarNaMemoria(",
              "memoriaSessao: memoriaSessao", ".contexto(texto)"):
    exigir(termo in conversa, f"conversa sem {termo!r}")
busca = ler(CORE / "memoria_busca.dart")
exigir("String? memoriaSessao" in busca,
       "montarMensagens não aceita a memória da sessão")
exigir("if (memoriaSessao != null" in busca,
       "o bloco de memória não entra nas mensagens")

# 3. Voz responde memória e esquece só quando pedem.
tarefas = ler(SERVICOS / "tarefas_da_voz.dart")
for termo in ("_memoria(texto)", "ehPerguntaDeMemoria(", "ehPedidoDeEsquecimento(",
              "respostaDeMemoria(", "confirmacaoDeEsquecimento("):
    exigir(termo in tarefas, f"tarefas_da_voz.dart sem {termo!r}")

# 4. Modelo de rotina.
rotinas = ler(CORE / "rotinas.dart")
for termo in ("class Rotina", "class PassoRotina", "enum PassoDaRotina",
              "DateTime proximaExecucao", "bool vencida(", "passosSemTela",
              "List<PassoRotina> passosDitos", "Rotina? rotinaDoPedido",
              "({int hora, int minuto})? horarioDito", "List<int> diasDitos"):
    exigir(termo in rotinas, f"rotinas.dart sem {termo!r}")
exigir("import 'package:flutter" not in rotinas,
       "rotinas.dart não pode depender de Flutter")
exigir("baseDoAlarme = 50000" in rotinas,
       "id da rotina não reserva faixa própria de alarme")

# 5. Agendamento e execução.
guarda = ler(SERVICOS / "rotinas_store.dart")
for termo in ("class RotinasStore", "jarvis.rotinas.v1", "marcarExecutada",
              "int proximoId()"):
    exigir(termo in guarda, f"rotinas_store.dart sem {termo!r}")
servico = ler(SERVICOS / "rotinas_service.dart")
for termo in ("class RotinasService", "Future<bool> agendar(", "idDoAlarme",
              "executarVencidas(", "reagendarTodas(", "criarPorVoz(",
              "apagarPorNome("):
    exigir(termo in servico, f"rotinas_service.dart sem {termo!r}")
exigir("_agenda.agendar(" in servico,
       "rotina não usa o mesmo agendador dos lembretes")
exigir("_agenda.cancelar(rotina.idDoAlarme)" in servico,
       "apagar rotina não cancela o alarme")
abrir = ler(SERVICOS / "rotinas_ao_abrir.dart")
exigir("reagendarTodas()" in abrir and "executarVencidas()" in abrir,
       "abertura do app não reprograma nem executa rotinas vencidas")
principal = ler(LIB / "main.dart")
exigir("RotinasAoAbrir.iniciar()" in principal,
       "app não chama as rotinas na abertura")

# 6. Rotinas por voz.
for termo in ("_rotina(texto)", "criarPorVoz(texto)", "listarComoTexto()",
              "apagarPorNome(", "executarAgora("):
    exigir(termo in tarefas, f"voz sem rotina: {termo!r}")

# 7. Testes e documentação.
teste = ler(APP / "test" / "memoria_rotinas_test.dart")
for termo in ("respostaDeMemoria", "podarTrocas", "rotinaDoPedido",
              "proximaExecucao", "vencida("):
    exigir(termo in teste, f"teste do M4 sem {termo!r}")
historico = ler(RAIZ / "CHANGELOG.md").split("## 1.111.0")[0]
exigir("rotina" in historico.lower(), "CHANGELOG sem rotinas")
exigir("memória" in historico.lower() or "memoria" in historico.lower(),
       "CHANGELOG sem a memória das conversas")
leia = ler(RAIZ / "LEIA-ME.md").split("## 1.111.0")[0]
exigir("rotina" in leia.lower(), "LEIA-ME sem rotinas")

print("ok — bloco 140: conversa lembrada e rotinas com passos e horário")
