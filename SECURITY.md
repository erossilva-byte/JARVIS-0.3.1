# Segurança — J.A.R.V.I.S. Nova

## Como relatar uma falha

Não abra issue pública com segredo, token, chave de API, APK modificado ou
detalhe explorável. Envie ao dono do repositório (`erossilva-byte`) por canal
privado com:

- versão do app e do commit;
- aparelho e versão do Android ou do sistema do PC;
- passos para reproduzir;
- impacto observado (o que vaza, muda ou executa sem permissão).

Não há prazo formal de correção. O relato é registrado e tratado antes de
qualquer publicação que dependa do trecho afetado.

## Limites de segurança declarados

- **Ativação local**: o detector de palavra (`sherpa-onnx`) roda no aparelho e
  não envia áudio antes da palavra de ativação. O roteiro de prova está em
  `docs/FASE-4B-PRIVACIDADE.md`.
- **Canal celular ↔ PC**: só aceita endereço da rede local, usa HTTPS com
  certificado autoassinado preso nos dois lados, prova HMAC do código de 6
  dígitos (5 tentativas por oferta), limite global de 10 falhas por IP em 10
  minutos com bloqueio de 15 minutos, auditoria local sem token e revogação por
  `/jarvis/esquecer`.
- **PC (Electron)**: sandbox do Chromium sempre ligado (não existe variável
  para desligar), `contextIsolation`, sem Node no renderer, preload mínimo com
  validação de nome e argumentos, navegação bloqueada, links externos só em
  `https`, `http`, `mailto` e `tel`, CSP com `object-src 'none'`,
  `base-uri 'none'` e `frame-ancestors 'none'`, cofre de chaves via
  `safeStorage` (recusa gravar em texto puro).
- **OTA Android**: o APK só é oferecido para instalar depois de conferir o
  SHA-256 publicado, o mesmo certificado de assinatura do app instalado e um
  `versionCode` maior que o atual. A instalação final é sempre confirmada no
  Android; não há instalação silenciosa.
- **Permissões**: cada permissão declarada tem finalidade documentada em
  `docs/PERMISSOES-ANDROID.md`; `SEND_SMS` e armazenamento amplo ficam fora do
  manifesto.
- **Segredos**: chaves de IA não entram no repositório; no PC ficam no cofre
  cifrado do sistema; no Android ficam no `flutter_secure_storage` ou entram
  por `--dart-define` na esteira.

## Dados e privacidade

Política e mapa de dados: `docs/POLITICA-PRIVACIDADE.md` e
`docs/MAPA-DE-DADOS.md`. A tela de Backup permite exportar todos os dados
cifrados e apagar todos os dados locais do app.

## Versionamento e release

Regras em `docs/POLITICA-VERSIONAMENTO-RELEASE.md`. Tag, build e publicação de
APK só acontecem por decisão explícita do dono.

## Licença

O repositório ainda não tem um arquivo `LICENSE` definido. Até que o dono
escolha a licença, todos os direitos são reservados e o código não pode ser
redistribuído sem autorização. Esta pendência está registrada em
`docs/POLITICA-VERSIONAMENTO-RELEASE.md`.
