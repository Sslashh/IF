// Cloudflare Worker: Hybrid Free + Google Cloud Neural2 TTS for The Influence Feed
// - `anchor` (and fallback) uses free chunked Google HTTPS TTS (`en-US` at 1.05x)
// - `female` & `male` use Google Cloud Neural2/WaveNet when `env.GOOGLE_TTS_API_KEY` is set

const LANG_MAP = {
  en: { female: "en-IN", male: "en-GB", anchor: "en-US" },
  hi: { female: "hi", male: "hi", anchor: "hi" },
  ta: { female: "ta", male: "ta", anchor: "ta" },
  te: { female: "te", male: "te", anchor: "te" },
  bn: { female: "bn", male: "bn", anchor: "bn" },
  mr: { female: "mr", male: "mr", anchor: "mr" },
  kn: { female: "kn", male: "kn", anchor: "kn" },
  ml: { female: "ml", male: "ml", anchor: "ml" },
  gu: { female: "gu", male: "gu", anchor: "gu" },
  pa: { female: "pa", male: "pa", anchor: "pa" },
};

const CLOUD_VOICE_MAP = {
  en: {
    female: { languageCode: "en-IN", name: "en-IN-Neural2-A" },
    male: { languageCode: "en-IN", name: "en-IN-Neural2-B" },
  },
  hi: {
    female: { languageCode: "hi-IN", name: "hi-IN-Neural2-A" },
    male: { languageCode: "hi-IN", name: "hi-IN-Neural2-B" },
  },
  ta: {
    female: { languageCode: "ta-IN", name: "ta-IN-Wavenet-A" },
    male: { languageCode: "ta-IN", name: "ta-IN-Wavenet-B" },
  },
  te: {
    female: { languageCode: "te-IN", name: "te-IN-Standard-A" },
    male: { languageCode: "te-IN", name: "te-IN-Standard-B" },
  },
  bn: {
    female: { languageCode: "bn-IN", name: "bn-IN-Wavenet-A" },
    male: { languageCode: "bn-IN", name: "bn-IN-Wavenet-B" },
  },
  mr: {
    female: { languageCode: "mr-IN", name: "mr-IN-Wavenet-A" },
    male: { languageCode: "mr-IN", name: "mr-IN-Wavenet-B" },
  },
  kn: {
    female: { languageCode: "kn-IN", name: "kn-IN-Wavenet-A" },
    male: { languageCode: "kn-IN", name: "kn-IN-Wavenet-B" },
  },
  ml: {
    female: { languageCode: "ml-IN", name: "ml-IN-Wavenet-A" },
    male: { languageCode: "ml-IN", name: "ml-IN-Wavenet-B" },
  },
  gu: {
    female: { languageCode: "gu-IN", name: "gu-IN-Wavenet-A" },
    male: { languageCode: "gu-IN", name: "gu-IN-Wavenet-B" },
  },
  pa: {
    female: { languageCode: "pa-IN", name: "pa-IN-Wavenet-A" },
    male: { languageCode: "pa-IN", name: "pa-IN-Wavenet-B" },
  },
};

function chunkText(text, maxLen = 180) {
  const words = text.replace(/\s+/g, " ").trim().split(" ");
  const chunks = [];
  let cur = "";
  for (const w of words) {
    if ((cur + " " + w).trim().length <= maxLen) {
      cur = (cur + " " + w).trim();
    } else {
      if (cur) chunks.push(cur);
      cur = w.slice(0, maxLen);
    }
  }
  if (cur) chunks.push(cur);
  return chunks;
}

async function fetchGttsChunk(chunk, tl, speed = "1") {
  const u =
    `https://translate.google.com/translate_tts?ie=UTF-8` +
    `&q=${encodeURIComponent(chunk)}&tl=${encodeURIComponent(tl)}` +
    `&client=tw-ob&ttsspeed=${speed}`;
  const res = await fetch(u, {
    headers: {
      "User-Agent":
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Safari/537.36",
      Referer: "https://translate.google.com/",
    },
  });
  if (!res.ok) throw new Error(`Upstream TTS HTTP ${res.status}`);
  return new Uint8Array(await res.arrayBuffer());
}

async function synthesizeGoogleCloud(text, lang, style, apiKey) {
  const table = CLOUD_VOICE_MAP[lang] || CLOUD_VOICE_MAP.en;
  const voice = table[style] || table.female;
  const res = await fetch(
    `https://texttospeech.googleapis.com/v1/text:synthesize?key=${encodeURIComponent(apiKey)}`,
    {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        input: { text },
        voice,
        audioConfig: { audioEncoding: "MP3", speakingRate: 1.0 },
      }),
    }
  );
  if (!res.ok) {
    const errText = await res.text();
    throw new Error(`Cloud TTS ${res.status}: ${errText.slice(0, 120)}`);
  }
  const data = await res.json();
  const bin = atob(data.audioContent);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return bytes;
}

export default {
  async fetch(request, env, ctx) {
    if (request.method === "OPTIONS") {
      return new Response(null, {
        headers: {
          "Access-Control-Allow-Origin": "*",
          "Access-Control-Allow-Methods": "GET, OPTIONS",
          "Access-Control-Allow-Headers": "Content-Type",
        },
      });
    }

    const url = new URL(request.url);
    const text = (url.searchParams.get("text") || "").trim().slice(0, 900);
    const lang = (url.searchParams.get("lang") || "en").toLowerCase();
    const style = (url.searchParams.get("style") || "female").toLowerCase();

    if (!text) {
      return new Response("Missing text", { status: 400 });
    }

    const cache = caches.default;
    const cached = await cache.match(request);
    if (cached) return cached;

    try {
      let mp3;
      if (style !== "anchor" && env.GOOGLE_TTS_API_KEY) {
        mp3 = await synthesizeGoogleCloud(text, lang, style, env.GOOGLE_TTS_API_KEY);
      } else {
        const langVoices = LANG_MAP[lang] || LANG_MAP.en;
        const tl = langVoices[style] || langVoices.female;
        const speed = style === "anchor" ? "1.05" : "1";
        const chunks = chunkText(text, 180);
        const buffers = await Promise.all(chunks.map((c) => fetchGttsChunk(c, tl, speed)));
        const total = buffers.reduce((sum, b) => sum + b.byteLength, 0);
        mp3 = new Uint8Array(total);
        let offset = 0;
        for (const b of buffers) {
          mp3.set(b, offset);
          offset += b.byteLength;
        }
      }

      const response = new Response(mp3, {
        headers: {
          "Content-Type": "audio/mpeg",
          "Cache-Control": "public, max-age=86400",
          "Access-Control-Allow-Origin": "*",
        },
      });
      ctx.waitUntil(cache.put(request, response.clone()));
      return response;
    } catch (err) {
      return new Response(`TTS Error: ${err.message}`, {
        status: 502,
        headers: { "Access-Control-Allow-Origin": "*" },
      });
    }
  },
};
