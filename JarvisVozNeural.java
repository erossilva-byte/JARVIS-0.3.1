package com.jarvis.nova;

import android.content.Context;
import android.content.SharedPreferences;
import android.media.AudioAttributes;
import android.media.AudioFormat;
import android.media.AudioManager;
import android.media.AudioTrack;
import android.os.Build;
import android.util.Log;

import com.k2fsa.sherpa.onnx.GeneratedAudio;
import com.k2fsa.sherpa.onnx.OfflineTts;
import com.k2fsa.sherpa.onnx.OfflineTtsConfig;
import com.k2fsa.sherpa.onnx.OfflineTtsModelConfig;
import com.k2fsa.sherpa.onnx.OfflineTtsVitsModelConfig;

import org.apache.commons.compress.archivers.tar.TarArchiveEntry;
import org.apache.commons.compress.archivers.tar.TarArchiveInputStream;
import org.apache.commons.compress.compressors.bzip2.BZip2CompressorInputStream;

import java.io.BufferedInputStream;
import java.io.BufferedOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

/**
 * Voz neural offline do JARVIS e do ULTRON (sherpa-onnx / Piper VITS).
 *
 * O motor e os modelos são opcionais: o APK traz só as bibliotecas; cada voz
 * é baixada uma vez, por ação explícita, para o armazenamento privado do app.
 * Depois disso a síntese acontece no aparelho, sem internet e sem chave.
 *
 * A voz externa (Fish Audio) continua sendo tentada primeiro pelo Flutter.
 * Quando ela falha ou não há rede, esta voz local assume antes do TTS do
 * Android. Falha aqui nunca deixa o JARVIS mudo: quem chama volta ao TTS.
 *
 * Tudo que é pesado roda fora da thread principal (o MainActivity usa um
 * executor próprio). O status é só leitura de campos voláteis e arquivos.
 */
public class JarvisVozNeural {
    private static final String TAG = "JarvisVozNeural";
    private static final String BASE = "https://github.com/k2-fsa/sherpa-onnx/releases/download";
    private static final String MARCADOR = ".pronto";
    private static final String PREFS_FLUTTER = "FlutterSharedPreferences";
    private static final String PREFIXO_MODELO = "flutter.jarvis.voz.neural.";

    /** Um modelo de voz disponível para download. */
    private static final class Voz {
        final String id;
        final String nome;
        final String idioma;
        final String descricao;
        final String url;
        final long bytes;
        final String arquivoOnnx;

        Voz(String id, String nome, String idioma, String descricao, String url,
            long bytes, String arquivoOnnx) {
            this.id = id;
            this.nome = nome;
            this.idioma = idioma;
            this.descricao = descricao;
            this.url = url;
            this.bytes = bytes;
            this.arquivoOnnx = arquivoOnnx;
        }
    }

    /**
     * Catálogo único de vozes. Os dois modelos são VITS/Piper em português
     * brasileiro, licença CC0, dos pacotes oficiais do sherpa-onnx. O modelo
     * não vai no APK: só é baixado quando a pessoa pede.
     */
    private static final List<Voz> CATALOGO = Collections.unmodifiableList(Arrays.asList(
        new Voz(
            "cadu",
            "Cadu — voz masculina grave (português do Brasil)",
            "pt-BR",
            "Recomendada para o JARVIS. VITS/Piper treinada em português brasileiro, "
                + "licença CC0, 22,05 kHz. Timbre masculino grave e fala rápida no aparelho.",
            BASE + "/tts-models/vits-piper-pt_BR-cadu-medium.tar.bz2",
            67207562L,
            "pt_BR-cadu-medium.onnx"
        ),
        new Voz(
            "faber",
            "Faber — voz masculina clara (português do Brasil)",
            "pt-BR",
            "Alternativa mais clara, licença CC0, 22,05 kHz. Serve para o JARVIS ou para "
                + "dar ao ULTRON um timbre diferente do JARVIS, com o tom mais grave dele.",
            BASE + "/tts-models/vits-piper-pt_BR-faber-medium.tar.bz2",
            67183065L,
            "pt_BR-faber-medium.onnx"
        )
    ));

    private final Context appContext;
    private final Object trava = new Object();
    private final Set<String> cancelados = Collections.synchronizedSet(new HashSet<String>());

    private volatile OfflineTts motor;
    private volatile String motorId;
    private volatile boolean pararPedido;
    private volatile AudioTrack faixa;

    /** Progresso do download em curso, para a tela consultar sem bloquear. */
    private volatile String baixandoId = "";
    private volatile long baixandoRecebido;
    private volatile long baixandoTotal;

    public JarvisVozNeural(Context context) {
        this.appContext = context.getApplicationContext();
    }

    private static Voz achar(String id) {
        if (id == null) return null;
        for (Voz v : CATALOGO) {
            if (v.id.equals(id.trim().toLowerCase(Locale.ROOT))) return v;
        }
        return null;
    }

    private File raiz() {
        File d = new File(appContext.getFilesDir(), "voz-neural");
        if (!d.exists()) {
            //noinspection ResultOfMethodCallIgnored
            d.mkdirs();
        }
        return d;
    }

    private File pasta(Voz v) {
        return new File(raiz(), v.id);
    }

    /** Diretório que contém o .onnx (o pacote traz uma pasta com o nome do modelo). */
    private File pastaModelo(Voz v) {
        File base = pasta(v);
        if (new File(base, v.arquivoOnnx).isFile()) return base;
        File[] filhos = base.listFiles();
        if (filhos != null) {
            for (File f : filhos) {
                if (f.isDirectory() && new File(f, v.arquivoOnnx).isFile()) return f;
            }
        }
        return null;
    }

    private boolean instalado(Voz v) {
        File dir = pastaModelo(v);
        return dir != null && new File(pasta(v), MARCADOR).isFile();
    }

    private static long tamanho(File dir) {
        if (dir == null || !dir.exists()) return 0;
        File[] filhos = dir.listFiles();
        if (filhos == null) return dir.length();
        long total = dir.length();
        for (File f : filhos) total += tamanho(f);
        return total;
    }

    private boolean abiSuportada() {
        Set<String> abis = new HashSet<String>();
        if (Build.SUPPORTED_ABIS != null) {
            Collections.addAll(abis, Build.SUPPORTED_ABIS);
        }
        return abis.contains("arm64-v8a") || abis.contains("armeabi-v7a");
    }

    // ---------------------------------------------------------------- status

    /** Estado do motor e de cada voz. Seguro para chamar na thread principal. */
    public Map<String, Object> status() {
        Map<String, Object> out = new java.util.LinkedHashMap<String, Object>();
        boolean nativo = abiSuportada();
        String aviso = "";
        if (nativo) {
            try {
                // Carrega a classe agora: se o AAR não entrou no APK, isso vira
                // aviso na tela em vez de estourar no meio de uma resposta.
                Class.forName("com.k2fsa.sherpa.onnx.OfflineTts");
            } catch (Throwable t) {
                nativo = false;
                aviso = "O motor neural não está nesta instalação ("
                    + t.getClass().getSimpleName() + ").";
            }
        } else {
            aviso = "Este aparelho não tem ABI ARM compatível com o motor neural.";
        }
        out.put("suportado", nativo);
        out.put("aviso", aviso);
        out.put("motor", "sherpa-onnx 1.13.8 (Next-gen Kaldi, Apache-2.0)");
        List<String> abis = new ArrayList<String>();
        if (Build.SUPPORTED_ABIS != null) abis.addAll(Arrays.asList(Build.SUPPORTED_ABIS));
        out.put("abis", abis);

        List<Map<String, Object>> lista = new ArrayList<Map<String, Object>>();
        for (Voz v : CATALOGO) {
            File modelo = pastaModelo(v);
            Map<String, Object> o = new java.util.LinkedHashMap<String, Object>();
            o.put("id", v.id);
            o.put("nome", v.nome);
            o.put("idioma", v.idioma);
            o.put("descricao", v.descricao);
            o.put("bytes", v.bytes);
            o.put("downloadMB", Math.round(v.bytes / 1048576.0));
            o.put("instalado", instalado(v));
            o.put("disco", tamanho(pasta(v)));
            o.put("emUso", motorId != null && motorId.equals(v.id) && motor != null);
            o.put("modelo", modelo != null ? new File(modelo, v.arquivoOnnx).getAbsolutePath() : "");
            boolean baixando = v.id.equals(baixandoId);
            o.put("baixando", baixando);
            o.put("recebido", baixando ? baixandoRecebido : 0L);
            o.put("total", baixando ? baixandoTotal : 0L);
            o.put("porcentagem", baixando && baixandoTotal > 0
                ? Math.min(100, (int) (baixandoRecebido * 100 / baixandoTotal)) : 0);
            lista.add(o);
        }
        out.put("modelos", lista);
        out.put("emReproducao", faixa != null);
        return out;
    }

    /** Estado do motor em uma linha curta, sem baixar nem carregar nada. */
    public String resumir() {
        for (Voz v : CATALOGO) {
            if (instalado(v)) return v.id;
        }
        return "";
    }

    // ---------------------------------------------------------------- download

    /**
     * Baixa e extrai uma voz. Bloqueia até o fim: o MainActivity chama isto
     * fora da thread principal. Devolve um mapa com o resultado.
     */
    public Map<String, Object> baixar(String id) throws Exception {
        final Voz v = achar(id);
        if (v == null) throw new IOException("Modelo de voz desconhecido: " + id);
        if (!abiSuportada()) throw new IOException("Este aparelho não tem ABI ARM compatível.");
        Map<String, Object> out = new java.util.LinkedHashMap<String, Object>();
        out.put("id", v.id);
        if (instalado(v)) {
            out.put("instalado", true);
            out.put("jaExistia", true);
            out.put("disco", tamanho(pasta(v)));
            return out;
        }
        cancelados.remove(v.id);
        File destino = pasta(v);
        File temporario = new File(raiz(), v.id + ".tar.bz2.part");
        baixandoId = v.id;
        baixandoRecebido = 0L;
        baixandoTotal = v.bytes;
        try {
            if (destino.exists() && !instalado(v)) apagar(destino);
            if (!destino.exists() && !destino.mkdirs()) {
                throw new IOException("Não consegui criar a pasta da voz.");
            }
            baixarArquivo(v, temporario);
            extrair(temporario, destino);
            if (!temporario.delete()) Log.w(TAG, "não consegui apagar o arquivo temporário");
            File modelo = pastaModelo(v);
            if (modelo == null) throw new IOException("O pacote baixado não tem " + v.arquivoOnnx);
            OutputStream m = new FileOutputStream(new File(destino, MARCADOR));
            try {
                m.write(v.id.getBytes("UTF-8"));
            } finally {
                m.close();
            }
            baixandoId = "";
            out.put("instalado", true);
            out.put("jaExistia", false);
            out.put("disco", tamanho(destino));
            return out;
        } catch (Exception e) {
            temporario.delete();
            apagar(pasta(v));
            throw e;
        } finally {
            baixandoId = "";
            baixandoRecebido = 0L;
            baixandoTotal = 0L;
        }
    }

    public Map<String, Object> cancelar(String id) {
        String alvo = id == null ? "" : id.trim().toLowerCase(Locale.ROOT);
        cancelados.add(alvo);
        Map<String, Object> out = new java.util.LinkedHashMap<String, Object>();
        out.put("id", alvo);
        out.put("cancelado", true);
        return out;
    }

    public Map<String, Object> remover(String id) throws Exception {
        final Voz v = achar(id);
        if (v == null) throw new IOException("Modelo de voz desconhecido: " + id);
        synchronized (trava) {
            if (v.id.equals(motorId)) liberarMotor();
        }
        boolean apagou = apagar(pasta(v));
        Map<String, Object> out = new java.util.LinkedHashMap<String, Object>();
        out.put("id", v.id);
        out.put("removido", apagou || !pasta(v).exists());
        return out;
    }

    private void baixarArquivo(Voz v, File destino) throws IOException {
        HttpURLConnection conexao = null;
        try {
            URL url = new URL(v.url);
            conexao = (HttpURLConnection) url.openConnection();
            conexao.setInstanceFollowRedirects(true);
            conexao.setConnectTimeout(20000);
            conexao.setReadTimeout(30000);
            conexao.setRequestProperty("User-Agent", "JARVIS-Nova/Android");
            conexao.connect();
            int codigo = conexao.getResponseCode();
            if (codigo != HttpURLConnection.HTTP_OK) throw new IOException("HTTP " + codigo);
            long total = conexao.getContentLengthLong();
            if (total <= 0) total = v.bytes;
            baixandoTotal = total;
            InputStream entrada = new BufferedInputStream(conexao.getInputStream(), 65536);
            OutputStream saida = new BufferedOutputStream(new FileOutputStream(destino), 65536);
            byte[] buffer = new byte[65536];
            long recebido = 0;
            int lido;
            try {
                while ((lido = entrada.read(buffer)) > 0) {
                    if (cancelados.contains(v.id)) throw new IOException("cancelado");
                    saida.write(buffer, 0, lido);
                    recebido += lido;
                    baixandoRecebido = recebido;
                }
            } finally {
                try {
                    saida.flush();
                    saida.close();
                } catch (IOException e) {
                    // O arquivo incompleto será recusado na extração.
                }
                entrada.close();
            }
            if (recebido < 1024) throw new IOException("o download veio vazio");
            baixandoRecebido = recebido;
        } finally {
            if (conexao != null) conexao.disconnect();
        }
    }

    /** Extrai o .tar.bz2 recusando caminhos que escapariam da pasta da voz. */
    private void extrair(File pacote, File destino) throws IOException {
        String prefixo = destino.getCanonicalPath() + File.separator;
        InputStream arquivo = new BufferedInputStream(new FileInputStream(pacote), 65536);
        try {
            BZip2CompressorInputStream bz = new BZip2CompressorInputStream(arquivo, true);
            TarArchiveInputStream tar = new TarArchiveInputStream(bz);
            try {
                TarArchiveEntry e;
                while ((e = tar.getNextTarEntry()) != null) {
                    if (cancelados.contains(destino.getName())) throw new IOException("cancelado");
                    String nome = e.getName().replace('\\', '/');
                    if (nome.contains("..")) continue;
                    File alvo = new File(destino, nome);
                    if (!alvo.getCanonicalPath().startsWith(prefixo)) continue;
                    if (e.isDirectory()) {
                        if (!alvo.exists() && !alvo.mkdirs()) throw new IOException("pasta: " + nome);
                    } else if (e.isFile()) {
                        File pai = alvo.getParentFile();
                        if (pai != null && !pai.exists() && !pai.mkdirs()) {
                            throw new IOException("pasta: " + nome);
                        }
                        OutputStream s = new BufferedOutputStream(new FileOutputStream(alvo), 65536);
                        try {
                            byte[] buf = new byte[65536];
                            int n;
                            while ((n = tar.read(buf)) > 0) s.write(buf, 0, n);
                        } finally {
                            s.close();
                        }
                    }
                }
            } finally {
                tar.close();
            }
        } finally {
            arquivo.close();
        }
    }

    // ---------------------------------------------------------------- síntese

    /** Modelo escolhido para a persona; vazio/inválido cai na primeira voz instalada. */
    private Voz vozDaPersona(String persona, String modeloPedido) {
        Voz pedida = achar(modeloPedido);
        if (pedida != null && instalado(pedida)) return pedida;
        try {
            SharedPreferences prefs = appContext.getSharedPreferences(PREFS_FLUTTER, Context.MODE_PRIVATE);
            String salvo = prefs.getString(PREFIXO_MODELO + persona, "");
            Voz escolhida = achar(salvo);
            if (escolhida != null && instalado(escolhida)) return escolhida;
        } catch (Exception ignorada) {
            // Preferência ilegível: escolhe a primeira instalada.
        }
        for (Voz v : CATALOGO) {
            if (instalado(v)) return v;
        }
        return null;
    }

    private OfflineTts motorPara(Voz v) throws IOException {
        synchronized (trava) {
            if (motor != null && v.id.equals(motorId)) return motor;
            liberarMotor();
            File dir = pastaModelo(v);
            if (dir == null) throw new IOException("voz ainda não baixada");
            String modelo = new File(dir, v.arquivoOnnx).getAbsolutePath();
            String tokens = new File(dir, "tokens.txt").getAbsolutePath();
            File dados = new File(dir, "espeak-ng-data");
            String dataDir = dados.isDirectory() ? dados.getAbsolutePath() : "";

            OfflineTtsModelConfig mc = new OfflineTtsModelConfig();
            OfflineTtsVitsModelConfig vit = new OfflineTtsVitsModelConfig();
            vit.setModel(modelo);
            vit.setTokens(tokens);
            vit.setDataDir(dataDir);
            mc.setVits(vit);
            mc.setNumThreads(Math.max(2, Math.min(4, Runtime.getRuntime().availableProcessors() - 1)));
            mc.setDebug(false);
            OfflineTtsConfig cfg = new OfflineTtsConfig();
            cfg.setModel(mc);
            cfg.setMaxNumSentences(4);
            // AssetManager nulo: os arquivos estão em caminhos absolutos no
            // armazenamento privado do app.
            motor = new OfflineTts((android.content.res.AssetManager) null, cfg);
            motorId = v.id;
            return motor;
        }
    }

    private void liberarMotor() {
        synchronized (trava) {
            try {
                if (motor != null) motor.release();
            } catch (Throwable t) {
                Log.w(TAG, "falha ao liberar motor: " + t.getMessage());
            }
            motor = null;
            motorId = null;
        }
    }

    /** Pré-carrega o modelo para a primeira resposta não esperar a carga. */
    public boolean aquecer(String id) throws Exception {
        Voz v = achar(id);
        if (v == null || !instalado(v)) {
            v = vozDaPersona(JarvisTimbre.INSTANCE.personaAtiva(appContext), id);
        }
        if (v == null) return false;
        motorPara(v);
        return true;
    }

    /**
     * Sintetiza e toca uma frase no aparelho. Bloqueia até o áudio terminar
     * (ou ser interrompido). Devolve `true` quando o áudio chegou a tocar;
     * `false` só quando não houve síntese possível — aí quem chamou usa o TTS.
     */
    public boolean falar(String texto, String modeloId, String persona) throws Exception {
        return falar(texto, modeloId, persona, 0, 1.0f, 0.9f);
    }

    public boolean falar(
        String texto,
        String modeloId,
        String persona,
        int falante,
        float velocidadePedida,
        float tomPedido
    ) throws Exception {
        String limpo = texto == null ? "" : texto.trim();
        if (limpo.isEmpty()) return false;
        String alvo = persona == null ? "" : persona.trim().toLowerCase(Locale.ROOT);
        if (alvo.isEmpty()) alvo = JarvisTimbre.INSTANCE.personaAtiva(appContext);
        Voz v = vozDaPersona(alvo, modeloId);
        if (v == null) return false;
        if (!instalado(v)) return false;

        float velocidade = Math.max(0.5f, Math.min(2.0f, velocidadePedida));
        float tom = Math.max(0.6f, Math.min(1.4f, tomPedido));
        if (alvo.equals("ultron") && tomPedido == 0.9f) tom = 0.78f;
        if (alvo.equals("ultron") && velocidadePedida == 1.0f) velocidade = 0.92f;
        pararPedido = false;

        final float[] amostras;
        final int taxa;
        // Mesmo cadeado de liberarMotor(): remover a voz ou fechar o app no meio
        // da síntese não pode soltar o motor nativo debaixo do generate().
        synchronized (trava) {
            OfflineTts m = motorPara(v);
            GeneratedAudio audio = m.generate(limpo, falante, velocidade);
            amostras = audio.getSamples();
            taxa = audio.getSampleRate();
        }
        if (amostras == null || amostras.length < 1000) {
            throw new IOException("o motor não gerou áudio (texto não fonetizável?)");
        }
        float[] prontas = mudarTom(amostras, tom);
        normalizar(prontas);
        tocar(prontas, taxa);
        return true;
    }

    /** Preferência de quem fala no aparelho: solta o modelo da memória. */
    public boolean liberar() {
        synchronized (trava) {
            liberarMotor();
        }
        return true;
    }

    public void parar() {
        pararPedido = true;
        AudioTrack atual = faixa;
        if (atual != null) {
            try {
                atual.pause();
                atual.flush();
                atual.stop();
            } catch (Exception e) {
                Log.w(TAG, "parar: " + e.getMessage());
            }
        }
    }

    public void shutdown() {
        parar();
        synchronized (trava) {
            liberarMotor();
        }
    }

    /**
     * Abaixa o tom reamostrando o áudio gerado. Sem mudar a taxa de reprodução,
     * a fala fica mais grave e um pouco mais lenta — a cadência do ULTRON e do
     * JARVIS do cinema.
     */
    private static float[] mudarTom(float[] amostras, float fator) {
        if (fator <= 0f || Math.abs(fator - 1f) < 0.01f) return amostras;
        int n = (int) (amostras.length / fator);
        if (n < 16) return amostras;
        float[] saida = new float[n];
        for (int i = 0; i < n; i++) {
            float pos = i * fator;
            int a = (int) pos;
            float resto = pos - a;
            float x = amostras[Math.min(a, amostras.length - 1)];
            float y = amostras[Math.min(a + 1, amostras.length - 1)];
            saida[i] = x + (y - x) * resto;
        }
        return saida;
    }

    /** Sobe o volume até 90% do máximo, sem distorcer. */
    private static void normalizar(float[] amostras) {
        float pico = 0f;
        for (float a : amostras) pico = Math.max(pico, Math.abs(a));
        if (pico <= 0.001f || pico >= 0.9f) return;
        float ganho = 0.9f / pico;
        for (int i = 0; i < amostras.length; i++) amostras[i] *= ganho;
    }

    private void tocar(float[] amostras, int taxa) throws IOException {
        int bytesBuffer = Math.max(
            AudioTrack.getMinBufferSize(taxa, AudioFormat.CHANNEL_OUT_MONO, AudioFormat.ENCODING_PCM_FLOAT),
            amostras.length * 4);
        AudioTrack trilha = new AudioTrack(
            new AudioAttributes.Builder()
                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                .setUsage(AudioAttributes.USAGE_ASSISTANT)
                .build(),
            new AudioFormat.Builder()
                .setEncoding(AudioFormat.ENCODING_PCM_FLOAT)
                .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                .setSampleRate(taxa)
                .build(),
            bytesBuffer,
            AudioTrack.MODE_STREAM,
            AudioManager.AUDIO_SESSION_ID_GENERATE);
        if (trilha.getState() != AudioTrack.STATE_INITIALIZED) {
            trilha.release();
            throw new IOException("AudioTrack não inicializou");
        }
        float volume = JarvisSensores.INSTANCE.modoNoturno(appContext)
            ? JarvisSensores.VOLUME_NOTURNO : 1f;
        try {
            trilha.setVolume(volume);
        } catch (Exception ignorada) {
            // Volume padrão já é 1.0.
        }
        faixa = trilha;
        try {
            trilha.play();
            int escritos = 0;
            while (escritos < amostras.length && !pararPedido) {
                int n = Math.min(4096, amostras.length - escritos);
                int r = trilha.write(amostras, escritos, n, AudioTrack.WRITE_BLOCKING);
                if (r <= 0) break;
                escritos += r;
            }
            // Espera o buffer tocar antes de soltar a trilha, senão o fim da frase
            // seria cortado. O limite evita travar se o aparelho não informar posição.
            long limite = System.currentTimeMillis() + (long) (amostras.length * 1000L / taxa) + 5000;
            while (!pararPedido && System.currentTimeMillis() < limite) {
                if (trilha.getPlaybackHeadPosition() >= amostras.length - 1024) break;
                try {
                    Thread.sleep(40);
                } catch (InterruptedException e) {
                    Thread.currentThread().interrupt();
                    break;
                }
            }
        } finally {
            faixa = null;
            try {
                trilha.stop();
            } catch (Exception e) {
                // já parada
            }
            trilha.release();
        }
    }

    // ---------------------------------------------------------------- utilidades

    private static boolean apagar(File f) {
        if (f == null || !f.exists()) return false;
        boolean ok = true;
        if (f.isDirectory()) {
            File[] filhos = f.listFiles();
            if (filhos != null) {
                for (File x : filhos) ok &= apagar(x);
            }
        }
        return f.delete() && ok;
    }
}
