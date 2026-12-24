# Licenças dos modelos no APK

Os modelos não entram no repositório: os scripts de preparo os baixam no CI e
conferem o SHA-256 antes do Gradle. Nenhum deles está sob CC BY-NC.

| Modelo | Uso | Origem | Licença | Script | SHA-256 |
|---|---|---|---|---|---|
| `sherpa-onnx-kws-zipformer-gigaspeech-3.3M-2024-01-01` | palavra de ativação (KWS), em inglês | k2-fsa/sherpa-onnx, release `kws-models` (GigaSpeech) | Apache-2.0 | `preparar_kws.py` | conferido no preparo |
| `3dspeaker_speech_campplus_sv_zh_en_16k-common_advanced.onnx` | impressão de voz do locutor (multilíngue zh/en, taxa 16 kHz) | k2-fsa/sherpa-onnx, release `speaker-recongition-models` (nome original do upstream); modelo 3D-Speaker CAM++ | Apache-2.0 | `tools/baixar_modelo_locutor.py` | `53cab20ba8f2eb2f6e2d89ecc18e88ef3222169b61b4419cbc13666744a4574b` |
| `sherpa-onnx-whisper-tiny` (int8: `whisper-encoder.onnx`, `whisper-decoder.onnx`, `tokens.txt`) | transcrição local do comando e detector híbrido do ULTRON (Whisper tiny multilíngue quantizado) | k2-fsa/sherpa-onnx, release `asr-models`, `sherpa-onnx-whisper-tiny.tar.bz2`; pesos originais do Whisper (OpenAI) | MIT | `tools/baixar_modelo_asr.py` | encoder `d24fb083ae3b1041fc24e97971d60e280c9342201fbb67b0ab428a8b4a51a434` · decoder `d2fece8dd42771f1df975c6c0445770d0c292bf7547c2cae04a6c0cc57540925` · tokens `b34b360dbb493e781e479794586d661700670d65564001f23024971d1f2fa126` · pacote `c46116994e539aa165266d96b325252728429c12535eb9d8b6a2b10f129e66b1` |

## Observações

- **Runtime:** os dois modelos rodam no AAR `sherpa-onnx-1.13.8.aar` (mesmo SHA
  `633c24321e06b1fe79feafa03ea16cbc0f8a286641e2da3559bac91bdb13bd96`),
  verificado por `baixar_sherpa.py`.
- **Sonda do AAR (2B):** o AAR 1.13.8 contém
  `com.k2fsa.sherpa.onnx.SpeakerEmbeddingExtractor`,
  `SpeakerEmbeddingExtractorConfig` e `SpeakerEmbeddingManager`. O
  `SpeakerEmbeddingExtractor` expõe `createStream`, `acceptWaveform`,
  `inputFinished`, `compute(FloatArray)`, `dim` e `release`.
- **ASR local (2E):** `JarvisAsrLocal.kt` confere tamanho e SHA-256 dos três
  arquivos do Whisper tiny int8 na cópia dos assets e na primeira leitura do
  modelo instalado; um arquivo trocado fica indisponível com motivo explícito e
  nunca vira envio de áudio. O modelo é carregado uma vez em `filesDir`, com
  marcador `modelo.ok`, e só depois vai para o `OfflineRecognizer`.
- **Privacidade:** o vetor de voz é calculado no aparelho e guardado cifrado
  com chave do Android Keystore. Nada sai do aparelho e o vetor não entra em
  backup nem em exportação do Flutter.
- **Precisão:** o modelo foi treinado em chinês e inglês. O desempenho com voz
  brasileira e o limiar bom para cada pessoa só podem ser medidos em aparelho.
