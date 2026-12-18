# Política de versionamento e release — 2.4.0 (ADENDO G)

## Números de versão

- Correção: terceiro número sobe (`2.4.0` → `2.4.1`).
- Recurso leve: segundo número sobe (`2.4.0` → `2.5.0`).
- Mudança grande: primeiro número sobe (`2.x` → `3.0.0`).
- `versionCode` = `major * 10000 + minor * 100 + patch` (ex.: `2.4.0` →
  `240000`). Sempre maior que o anterior para o Android aceitar instalação por
  cima.
- `versionName` e `versionCode` andam juntos em `flutter_app/pubspec.yaml`,
  `VERSAO.json`, `package.json`, `package-lock.json` (só as linhas do projeto),
  `app.js` (`VERSAO_APP`), `index.html` (marcadores `vX.Y.Z`),
  `backup_service.dart` (`versaoApp`/`versionCode`) e contratos de teste.

## Antes do release

1. `VERSAO.json` com `build.resultado = "pendente"` e sem `sha256`/`bytes` até
   publicação real.
2. `CHANGELOG.md` e `LEIA-ME.md` com a seção da versão no topo, incluindo
   limites honestos (o que não foi testado em aparelho físico).
3. `flutter analyze`, `flutter test` e os contratos Python/Node da esteira
   verdes localmente.
4. Tag só é criada por decisão explícita do dono. A esteira
   `flutter-release-apk.yml` confere tag × pubspec × `VERSAO.json`, exige chave
   de release (nunca debug), gera APK arm64 + `.sha256` e publica no Release.
5. Depois da publicação, `VERSAO.json` e docs recebem `sha256`, `bytes` e nome
   do Release lidos do artefato real — nunca estimados.

## OTA

O app só oferece instalar um APK se: SHA-256 publicado bater, certificado de
assinatura for o mesmo do app instalado e `versionCode` for maior que o atual.
Instalação silenciosa não existe: a confirmação final é sempre do Android.

## Atualização do PC

Pacote do PC é validado com assinatura Ed25519 (`atualizacao-publica.pem`),
SHA-256, tamanho e versão antes de aplicar; versão igual, mais antiga ou abaixo
da mínima é recusada.

## Licença

`LICENSE` ainda não foi definido pelo dono. Enquanto isso, todos os direitos
são reservados e o código não pode ser redistribuído sem autorização. Pendência
registrada também em `SECURITY.md`.
