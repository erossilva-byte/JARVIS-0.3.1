# Política de privacidade — J.A.R.V.I.S. Nova 2.4.0

Última atualização: 2026-12-18. Este texto descreve o que o app faz com dados
no aparelho e o que pode sair pela rede. Ele acompanha o mapa técnico em
`docs/MAPA-DE-DADOS.md`.

## Princípio

O JARVIS é um assistente local primeiro. Preferências, memória, histórico de
conversa, fichas de pessoas, tarefas, rotinas, pareamento e cofre ficam no
aparelho. A ativação por palavra roda local (`sherpa-onnx`) e não envia áudio
antes da palavra de ativação.

## O que fica só no aparelho

- Preferências (`SharedPreferences`), memória, histórico, persona ativa,
  calibração da palavra e ajustes de HUD.
- Fichas de pessoas (nome, relação, consentimento e campos que você digitar) no
  armazenamento seguro do sistema (`flutter_secure_storage`). O app não usa
  câmera, reconhecimento facial nem rede nas fichas.
- Chaves de IA no cofre seguro do aparelho.
- Pareamento com o PC (token) e auditoria local de pareamento/comandos.
- Backups locais cifrados com AES-256-GCM e senha escolhida por você.

## O que pode sair para terceiros

| Serviço | Quando | O que sai | Observação |
|---|---|---|---|
| Provedor de IA escolhido (Groq, OpenRouter, DeepSeek, Cerebras, Mistral, Gemini, etc.) | quando você faz uma pergunta que precisa de modelo | texto da pergunta, histórico recente enviado no pedido e, se você escolher, bloco de ficha de pessoa | sujeito à política do provedor configurado por você |
| Fish Audio | quando a voz externa está ativa com chave/ID | texto da resposta a ser falada e o ID de voz | a voz do ID é clone na nuvem; não existe offline |
| GitHub API | quando você pede para verificar atualização | IP e cabeçalho do app | só para listar releases; o APK só instala após conferir SHA-256, certificado e versão |
| Clima e Wikipedia | quando você pede clima ou resumo | consulta e IP | conforme o provedor público |
| Rede local (celular ↔ PC) | pareamento e controle do PC | dados do status e comandos da lista fechada | só na rede local, HTTPS com certificado preso |

Não há anúncios, rastreamento nem venda de dados.

## Permissões e consentimento

Cada permissão tem finalidade em `docs/PERMISSOES-ANDROID.md`. O app explica o
motivo antes de pedir permissão sensível e, quando você recusa, diz que a
função não está ativa em vez de fingir. Fichas de pessoas exigem consentimento
marcado. Você pode negar contatos, telefone, microfone, câmera, localização e
acessibilidade; o que depende delas avisa o que faltou.

## Retenção e apagar dados

- Os dados ficam no aparelho até você apagar, desinstalar o app ou usar
  **Backup e restauração → Apagar todos os dados**. Essa ação limpa
  preferências (memória e histórico inclusos), fichas de pessoas, chaves do
  cofre e backups locais da pasta do app. Ela não apaga arquivos que você
  copiou para fora do app nem o pareamento do PC (revogue em “Esquecer o PC”).
- **Exportar** gera um arquivo cifrado com senha; sem a senha ninguém lê.
  Guarde a senha fora do celular. O texto exportado contém também as chaves de
  IA do cofre e as fichas de pessoas — trate-o como segredo.
- Backups automáticos feitos antes de restaurar seguem na pasta do app e são
  apagados pelo mesmo botão.

## Crianças e dados sensíveis

O app não é direcionado a crianças. O bloco de fichas de pessoas não envia
contatos, observações, compromissos ou histórico para a IA; só o que a tela
mostra como usado. Assunto sensível na persona ULTRON tem recuo obrigatório.

## Contato

Assunto de privacidade segue o canal descrito em `SECURITY.md`.
