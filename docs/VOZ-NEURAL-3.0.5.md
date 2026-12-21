# Voz externa primeiro e voz neural offline — 3.0.5

## Ordem da fala

1. **Voz externa (Fish Audio)**: é a primeira tentativa. Nasce ligada, e
   “Sempre externa” também nasce ligado. Rede móvel e bateria baixa não trocam
   a voz da nuvem pela do celular.
2. **Voz neural offline**: entra quando a externa falha ou não há rede, se
   houver um modelo baixado no aparelho. Fala qualquer texto, sem internet, sem
   chave e sem cota.
3. **Voz do Android (TTS)**: último recurso, quando a externa e a neural não
   conseguem falar.

Quem desligar a voz externa de propósito continua com a voz neural (se baixada)
e depois a do Android.

## Modelos disponíveis

| ID | Nome | Idioma | Licença | Tamanho | Arquivo |
| --- | --- | --- | --- | --- | --- |
| `cadu` | Cadu — voz masculina grave | pt-BR | CC0 | 67.207.562 bytes | `vits-piper-pt_BR-cadu-medium.tar.bz2` |
| `faber` | Faber — voz masculina clara | pt-BR | CC0 | 67.183.065 bytes | `vits-piper-pt_BR-faber-medium.tar.bz2` |

Os dois vêm dos Releases oficiais do `k2-fsa/sherpa-onnx`, em
`https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/`.
O download é HTTPS, com prazo, progresso e cancelamento. O pacote `.tar.bz2` é
extraído para o armazenamento privado do app; a extração recusa caminhos que
tentem sair da pasta do modelo. Nada é baixado sem a pessoa tocar em “Baixar”.

## JARVIS e ULTRON

- A escolha de voz é separada por persona (`jarvis.voz.neural.jarvis` e
  `jarvis.voz.neural.ultron`). Sem escolha, usa a primeira voz instalada.
- O JARVIS usa tom 0.9 e velocidade 1.0; o ULTRON usa tom 0.78 e velocidade
  0.92 na voz neural, para soar mais grave e mais pausado.
- O mesmo modelo pode ser usado pelas duas personas ou cada uma pode escolher o
  seu.

## Segundo plano

O serviço da palavra de ativação usa a mesma ordem: tenta a voz externa; se
falhar, tenta a voz neural baixada; por último, a voz do Android. O motor
neural é encerrado quando o serviço termina.

## Limites honestos

- O APK 3.0.5 foi compilado e publicado no Release `android-v3.0.5` pela
  esteira da tag `v3.0.5` (execução 50704813149, commit 4d44fac; SHA-256
  `ce7aa8012fb5926e959b499f335f0376f350297638f3453f264ea79f1ba871f3`, 121134634 bytes).
- Nada foi testado em aparelho físico. Download, extração, síntese, áudio e
  troca de voz só podem ser conferidos num aparelho Android.
- A voz do ID (clone do Fish Audio) continua sendo um clone na nuvem: não
  existe offline. Sem rede, falam as frases previstas e a voz neural baixada.
