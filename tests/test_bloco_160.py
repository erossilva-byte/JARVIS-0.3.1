"""Bloco 160 — Fase 1: memória viva local e preservada no backup.

O que este teste prende:

1. o modelo de memória tem os cinco tipos (preferência, pessoa, projeto,
   compromisso, fato), mantém o tema legado e converte notas antigas;
2. a captura explícita por voz/texto (“lembre que…”, “guarde que…”,
   “anote que…”) só age quando o pedido é explícito;
3. o armazenamento local filtra por tipo e preserva o tipo em JSON e Markdown;
4. a tela permite ver, filtrar, editar, apagar e escolher o tipo;
5. o backup ganha uma seção própria de memória, com contagem, resumo e
   restauração conferida, sem entrar na lista fechada de preferências;
6. há testes Flutter para a memória viva e o contrato roda no `test:all`.
"""

from __future__ import annotations

import json
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
FLUTTER = RAIZ / "flutter_app"
LIB = FLUTTER / "lib"
TESTES = FLUTTER / "test"


def ler(caminho: Path) -> str:
    return caminho.read_text(encoding="utf-8")


def exigir(condicao: bool, mensagem: str) -> None:
    if not condicao:
        raise SystemExit(f"FALHOU: {mensagem}")


# 1. Modelo com cinco tipos e compatibilidade com o tema legado.
memoria = ler(LIB / "core" / "memoria.dart")
for termo in ("tiposMemoria", "tipoValido", "tipoDeTema", "temaDeTipo",
              "classificarMemoria", "analisarPedidoDeMemoria",
              "PedidoDeMemoria", "final String tipo", "'tipo': tipo"):
    exigir(termo in memoria, f"modelo de memória sem {termo!r}")
for tipo in ("preferencia", "pessoa", "projeto", "compromisso", "fato"):
    exigir(f"'{tipo}':" in memoria, f"tipo {tipo!r} ausente em tiposMemoria")
exigir("temaValido" in memoria and "temasMemoria" in memoria,
       "compatibilidade com o tema legado quebrada")
exigir("tipoDeTema(tema)" in memoria,
       "nota antiga sem tipo não é convertida pelo tema")

# 2. Captura explícita.
for prefixo in ("lembre que ", "guarde que ", "anote que "):
    exigir(f"'{prefixo}'" in memoria, f"prefixo de captura {prefixo!r} ausente")
exigir("bruto.endsWith('?')" in memoria,
       "pergunta com '?' não é ignorada na captura")

# 3. Armazenamento local e filtro.
store = ler(LIB / "services" / "memoria_store.dart")
exigir("List<NotaMemoria> listar({String? tipo})" in store,
       "armazenamento não filtra por tipo")
exigir("jarvis.memoria.v1" in store, "chave local da memória mudou")

# 4. Tela: ver, filtrar, editar, apagar e tipo no editor.
pagina = ler(LIB / "services" / "memoria_page.dart")
for termo in ("Memória viva", "Nova memória", "Apagar memória?",
              "Tipo de memória", "ChoiceChip", "filtroTipo", "tiposMemoria",
              "Editar", "Apagar"):
    exigir(termo in pagina, f"tela de memória sem {termo!r}")

# 5. Captura ligada às tarefas da voz.
tarefas = ler(LIB / "services" / "tarefas_da_voz.dart")
for termo in ("analisarPedidoDeMemoria", "_guardarMemoriaViva",
              "memoriaNotas", "MemoriaStore.abrir", "guardar memória viva"):
    exigir(termo in tarefas, f"tarefas da voz sem {termo!r}")

# 6. Backup: seção própria, contagem, resumo e restauração.
nucleo = ler(LIB / "core" / "backup.dart")
exigir("const secaoMemoria = 'memoria'" in nucleo,
       "seção de memória ausente no núcleo do backup")
exigir("secaoMemoria," in nucleo.split("secoesDoBackup = <String>[")[1]
       .split("];")[0], "memória fora de secoesDoBackup")
exigir("secaoMemoria: tamanho(secoes[secaoMemoria])" in nucleo,
       "contagem da memória ausente no backup")
exigir("somar(conferencia.contagens[secaoMemoria]" in nucleo,
       "resumo do backup não fala das memórias")
# Memória não pode entrar na lista fechada de preferências: ela tem seção própria.
exigir("jarvis.memoria" not in nucleo,
       "memória entrou na lista de preferências do backup")

servico = ler(LIB / "services" / "backup_service.dart")
for termo in ("Object? lerMemoria()", "secaoMemoria: lerMemoria()",
              "secaoMemoria => await _restaurarMemoria",
              "Future<int> _restaurarMemoria", "MemoriaStore.chave",
              "jsonDeNotas(notas)", "memória(s) restaurada(s)"):
    exigir(termo in servico, f"serviço de backup sem {termo!r}")

tela_backup = ler(LIB / "services" / "backup_page.dart")
exigir("memória viva" in tela_backup.lower(),
       "tela de backup ainda não diz que a memória entra no arquivo")
exigir("Ficam de fora as conversas" in tela_backup,
       "tela de backup perdeu o aviso do que fica de fora")

# 7. Testes e suíte.
for nome in ("memoria_viva_test.dart", "memoria_page_test.dart",
             "memoria_store_test.dart", "backup_test.dart",
             "backup_service_test.dart"):
    exigir((TESTES / nome).is_file(), f"falta o teste {nome}")

teste_viva = ler(TESTES / "memoria_viva_test.dart")
for termo in ("analisarPedidoDeMemoria", "classificarMemoria",
              "TarefasDaVoz", "Lembre que", "Guarde que"):
    exigir(termo in teste_viva, f"teste da memória viva sem {termo!r}")

teste_backup = ler(TESTES / "backup_service_test.dart")
exigir("secaoMemoria" in teste_backup,
       "teste do serviço de backup não confere a seção de memória")
exigir("MemoriaStore.chave" in teste_backup and "preferencia" in teste_backup,
       "teste do backup não prova ida e volta da memória")

pacote = json.loads(ler(RAIZ / "package.json"))
exigir("tests/test_bloco_160.py" in pacote["scripts"]["test:all"],
       "package.json não roda tests/test_bloco_160.py no test:all")

print("ok — bloco 160: memória viva local preservada no backup")
