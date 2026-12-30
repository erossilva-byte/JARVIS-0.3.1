"""Contrato da entrada visível do modo de estudo no PC e no celular.

Antes o modo de estudo só abria por comando de voz. Agora ele tem botão no
cabeçalho e na barra lateral (PC e web), ação no mapa de áreas, painel próprio
e item direto na gaveta do app no celular. Contrato estático: não abre tela.

Registro: todo mundo deve estar na suíte do `package.json` (`test:all`).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]
html = (RAIZ / "index.html").read_text(encoding="utf-8")
app = (RAIZ / "app.js").read_text(encoding="utf-8")
ui = (RAIZ / "interface.js").read_text(encoding="utf-8")
css = (RAIZ / "style.css").read_text(encoding="utf-8")
gaveta = (RAIZ / "flutter_app" / "lib" / "drawer.dart").read_text(encoding="utf-8")
home = (RAIZ / "flutter_app" / "lib" / "home_screen.dart").read_text(encoding="utf-8")
pacote = json.loads((RAIZ / "package.json").read_text(encoding="utf-8"))

checagens = {
    # PC / web: entradas visíveis.
    "Botão no cabeçalho": 'id="btn-estudo"' in html,
    "Botão na barra lateral": 'data-lat="estudo"' in html,
    "Ação no mapa de áreas": "{ rot: 'Modo de estudo', acao: 'estudo'" in ui,
    "Painel próprio de estudo": 'id="painel-estudo"' in html,
    "Seletor de modos no painel": all(i in html for i in (
        'id="estudo-modo"', 'value="explicar"', 'value="resumir"',
        'value="flashcards"', 'value="quiz"', 'value="plano"',
        'value="progresso"', 'id="estudo-executar"', 'id="estudo-saida"')),
    "Painel registrado na navegação": "'#painel-estudo'" in app,
    "Abertura pelo cabeçalho e pela barra lateral": (
        "abrirEstudo" in app and "document.getElementById('btn-estudo')" in app
        and "if (alvo === 'estudo') { abrirEstudo(); return; }" in app),
    "Ação do mapa de áreas ligada": "case 'estudo': abrirEstudo(); break;" in app,
    "Painel usa o núcleo puro de estudo": "window.EstudoJarvis" in app
        and "ESTUDO.resumir" in app and "ESTUDO.gerarFlashcards" in app
        and "ESTUDO.gerarQuiz" in app and "ESTUDO.gerarPlano" in app,
    "Estilo do resultado no CSS": ".estudo-cartao" in css,
    # Celular: gaveta e tela.
    "Item na gaveta do celular": "'Modo de estudo'" in gaveta
        and "gaveta-estudo" in gaveta and "onEstudo" in gaveta,
    "Gaveta abre a tela de estudo": "onEstudo: _openEstudo" in home
        and "const EstudoPage()" in home,
    "Teste de widget da entrada": (
        RAIZ / "flutter_app" / "test" / "estudo_entrada_test.dart").is_file(),
    # Suíte.
    "Contrato na suíte test:all": "python3 tests/test_estudo_entrada.py"
        in pacote["scripts"]["test:all"],
}

falhas = [nome for nome, ok in checagens.items() if not ok]
for nome, ok in checagens.items():
    print(("OK: " if ok else "FALHA: ") + nome)
if falhas:
    print(f"\n{len(falhas)} verificação(ões) da entrada do modo de estudo falharam.")
    sys.exit(1)
print(f"\nEntrada do modo de estudo: {len(checagens)} verificações aprovadas.")
