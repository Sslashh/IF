// Cloudflare Worker: Reliable Free TTS proxy for The Influence Feed
// Uses chunked Google TTS over HTTPS (zero WebSockets) with edge caching.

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

    const langVoices = LANG_MAP[lang] || LANG_MAP.en;
    const tl = langVoices[style] || langVoices.female;
    const speed = style === "anchor" ? "1.05" : "1";

    try {
      const chunks = chunkText(text, 180);
      const buffers = await Promise.all(chunks.map((c) => fetchGttsChunk(c, tl, speed)));
      const total = buffers.reduce((sum, b) => sum + b.byteLength, 0);
      const mp3 = new Uint8Array(total);
      let offset = 0;
      for (const b of buffers) {
        mp3.set(b, offset);
        offset += b.byteLength;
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
