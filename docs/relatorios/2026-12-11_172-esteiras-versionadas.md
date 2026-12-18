# Bloco 172 — esteiras honestas: versão conferida e Capacitor fora

Data: 2026-12-11. Sem bump de versão: o CHANGELOG só ganha seção antes da publicação.

## O que faltava

O roteiro lista três defeitos para resolver **antes de qualquer função nova**.
Dois não dependem de aparelho:

1. **`ci.yml` era uma esteira morta.** Ela copiava dezenas de arquivos JS para
   `www/`, rodava `npx cap add android`, compilava a árvore Capacitor — que não
   é este app — e publicava um artefato chamado `jarvis-nova-1.110.0-apk-ci`.
2. **A esteira de APK de teste não conferia versão.** A oficial comparava tag,
   `pubspec.yaml` e `VERSAO.json`; a de teste só lia o `pubspec.yaml`. Um APK
   de teste podia sair com número diferente do publicado e sem ninguém ver.

O terceiro (nenhum portão de "APK instalado em aparelho") continua aberto:
sem aparelho, não há evidência de uso real.

## O que este bloco entrega

- **`ci/conferir_versao.py`** — regra única de versão: `pubspec.yaml` e
  `VERSAO.json` com a mesma versão e o mesmo versionCode, `package.json` com a
  mesma versão e, opcionalmente, a tag do Release. Mensagens claras e código 1
  em divergência.
- **`ci.yml` reescrita** — agora roda nas branches de trabalho
  (`feat/**`, `fix/**`, `integration/**`, `work/**`) e na `main` por PR:
  `flutter analyze`, `flutter test`, contratos Python e, num segundo job,
  `flutter build apk --debug` com conferência de versão. O caminho Capacitor
  saiu; o artefato com versão de meses atrás também.
- **`flutter-apk-teste.yml`** — ganhou o passo de versão antes de compilar, com
  o mesmo script da oficial.
- **`tests/test_v1_46_0.py`** atualizado: em vez de exigir o job Capacitor,
  exige que a esteira compile o APK Flutter e que os restos do Capacitor não
  voltem.

## Testes

- `tests/test_conferir_versao.py` — 19 verificações herméticas: versão igual,
  tag com e sem `v`, divergência de versão, de versionCode e de `package.json`,
  tag errada, pubspec sem versionCode, arquivo ausente (falha sem traceback) e
  o projeto real.
- `tests/test_bloco_172.py` — prende o conteúdo das duas esteiras, que o
  Capacitor não voltou, a ordem "versão antes de compilar" e os registros.

## Limites, ditos sem enfeite

- **Nada foi executado no GitHub Actions.** Os YAML foram lidos e presos por
  contrato, não rodados. Um erro de sintaxe do Actions só aparece no primeiro
  push.
- **O APK de debug da esteira de branches não é instalado em aparelho.** Ele
  prova que compila, não que funciona.
- **A esteira de teste continua sem a chave de release**, de propósito. Ela
  instala, mas não recebe atualização por cima do APK oficial.
- **O portão de versão não confere o `pubspec.lock` nem dependências.** Só os
  três números.
- **A esteira oficial não foi unificada.** Ela mantém o bloco de versão próprio;
  usar o script lá é um passo pequeno, mas não foi feito para não mexer no
  caminho de publicação sem necessidade.
