"""Empacotamento: todo <script src> do index.html precisa existir no pacote do PC.

Regressão do release 1.42.5: a lista de .js copiados para o app ficou incompleta e o
projetista.js ficou de fora — o app abria com o painel do projetista inoperante.

A linha Android agora é Flutter e não empacota o HTML; quem embarca o núcleo web é o
Electron, e a lista dele é `build.files` no package.json.
"""
import fnmatch
import json
import re
from pathlib import Path

raiz = Path(__file__).resolve().parents[1]
html = (raiz / 'index.html').read_text(encoding='utf-8')
scripts = re.findall(r'<script[^>]*\bsrc="([^"]+)"', html)

pacote = json.loads((raiz / 'package.json').read_text(encoding='utf-8'))
arquivos_pc = pacote.get('build', {}).get('files', [])


def coberto(src: str) -> bool:
    """A lista do electron-builder aceita nome exato, glob e pasta com /**/*."""
    for padrao in arquivos_pc:
        if padrao == src:
            return True
        if padrao.endswith('/**/*') and src.startswith(padrao[:-4].rstrip('/') + '/'):
            return True
        if fnmatch.fnmatchcase(src, padrao):
            return True
    return False


faltando = [src for src in scripts if src.endswith('.js') and not coberto(src)]

checks = {
    'index.html carrega o projetista': 'projetista.js' in scripts,
    'pacote do PC inclui todos os scripts': not faltando,
    'projetista.js existe na raiz': (raiz / 'projetista.js').is_file(),
    # O comando único precisa continuar existindo e apontar para o script certo.
    'comando único de verificação existe': (
        pacote.get('scripts', {}).get('verificar') == 'python3 ci/verificar.py'
        and (raiz / 'ci' / 'verificar.py').is_file()
    ),
    # A pré-checagem Android é a primeira barreira do CI; precisa rodar também na suíte local.
    'pré-checagem Android roda na suíte': (
        'python3 ci/preflight_android.py' in pacote.get('scripts', {}).get('test:all', '')
        and (raiz / 'ci' / 'preflight_android.py').is_file()
    ),
    # A interface nativa também é barreira: sem WebView e com as seções da Fase 5.
    'pré-checagem da interface roda na suíte': (
        'python3 ci/preflight_interface.py' in pacote.get('scripts', {}).get('test:all', '')
        and (raiz / 'ci' / 'preflight_interface.py').is_file()
    ),
    # O workflow que compila o APK é revisado (ordem e conteúdo do pacote).
    'workflow do APK roda na suíte': (
        'python3 tests/test_workflow_flutter.py' in pacote.get('scripts', {}).get('test:all', '')
        and (raiz / 'tests' / 'test_workflow_flutter.py').is_file()
    ),
    # O SAF da memória é conferido por leitura estática (permissão durável e limites).
    'SAF da memória roda na suíte': (
        'python3 tests/test_saf_memoria.py' in pacote.get('scripts', {}).get('test:all', '')
        and (raiz / 'tests' / 'test_saf_memoria.py').is_file()
    ),
    # As fichas de pessoas são conferidas por privacidade (consentimento e armazenamento seguro).
    'fichas de pessoas rodam na suíte': (
        'python3 tests/test_pessoas_privacidade.py' in pacote.get('scripts', {}).get('test:all', '')
        and (raiz / 'tests' / 'test_pessoas_privacidade.py').is_file()
    ),
    # A integração com o sistema Android é preparada e testada com runner falso.
    'integração Android roda na suíte': (
        'python3 tests/test_sistema_android.py' in pacote.get('scripts', {}).get('test:all', '')
        and (raiz / 'flutter_app' / 'tool' / 'prepare_android_sistema.py').is_file()
    ),
    # A interface roda analyze e testes de widget quando há Flutter na máquina.
    'interface Flutter roda na suíte': (
        'python3 tests/test_flutter_ui.py' in pacote.get('scripts', {}).get('test:all', '')
        and (raiz / 'tests' / 'test_flutter_ui.py').is_file()
    ),
    # O núcleo Dart puro precisa rodar na suíte, mesmo sem Flutter.
    'núcleo Dart roda na suíte': (
        'python3 tests/test_dart_core.py' in pacote.get('scripts', {}).get('test:all', '')
        and (raiz / 'flutter_app' / 'tool' / 'stream_buffer_test.dart').is_file()
    ),
}
for rotulo, ok in checks.items():
    print(('OK' if ok else 'FALHOU') + ': ' + rotulo +
          ('' if ok else ' — ausente: ' + ', '.join(faltando)))
if not all(checks.values()):
    raise SystemExit(1)
