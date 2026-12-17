// Cloudflare Worker: Free Neural TTS proxy for The Influence Feed
// Streams Microsoft Edge Neural voices with CORS + edge caching.

const VOICE_MAP = {
  en: {
    female: "en-IN-NeerjaExpressiveNeural",
    male: "en-IN-PrabhatNeural",
    anchor: "en-US-AndrewMultilingualNeural",
  },
  hi: {
    female: "hi-IN-SwaraNeural",
    male: "hi-IN-MadhurNeural",
    anchor: "hi-IN-SwaraNeural",
  },
  ta: { female: "ta-IN-PallaviNeural", male: "ta-IN-ValluvarNeural", anchor: "ta-IN-PallaviNeural" },
  te: { female: "te-IN-ShrutiNeural", male: "te-IN-MohanNeural", anchor: "te-IN-ShrutiNeural" },
  bn: { female: "bn-IN-TanishaaNeural", male: "bn-IN-BashkarNeural", anchor: "bn-IN-TanishaaNeural" },
  mr: { female: "mr-IN-AarohiNeural", male: "mr-IN-ManoharNeural", anchor: "mr-IN-AarohiNeural" },
  kn: { female: "kn-IN-SapnaNeural", male: "kn-IN-GaganNeural", anchor: "kn-IN-SapnaNeural" },
  ml: { female: "ml-IN-SobhanaNeural", male: "ml-IN-MidhunNeural", anchor: "ml-IN-SobhanaNeural" },
  gu: { female: "gu-IN-DhwaniNeural", male: "gu-IN-NiranjanNeural", anchor: "gu-IN-DhwaniNeural" },
  pa: { female: "pa-IN-GurpreetNeural", male: "pa-IN-GurpreetNeural", anchor: "pa-IN-GurpreetNeural" },
};

const TRUSTED_CLIENT_TOKEN = "6A5AA1D4EAFF4E9FB37E23D68491D6F4";
const EDGE_WSS_BASE =
  "https://speech.platform.bing.com/consumer/speech/synthesize/readaloud/edge/v1";

function escapeXml(str) {
  return str
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&apos;");
}

function uuidHex() {
  return crypto.randomUUID().replace(/-/g, "");
}

async function secMsGec() {
  const winTicks = BigInt(Math.floor(Date.now() / 1000) + 11644473600) * 10000000n;
  const rounded = winTicks - (winTicks % 3000000000n);
  const input = `${rounded}${TRUSTED_CLIENT_TOKEN}`;
  const hash = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(input));
  return Array.from(new Uint8Array(hash))
    .map((b) => b.toString(16).padStart(2, "0").toUpperCase())
    .join("");
}

async function synthesizeMp3(text, voice, rate = "+0%") {
  const connId = uuidHex();
  const reqId = uuidHex();
  const gec = await secMsGec();
  const wsUrl = `${EDGE_WSS_BASE}?TrustedClientToken=${TRUSTED_CLIENT_TOKEN}&Sec-MS-GEC=${gec}&Sec-MS-GEC-Version=1-130.0.2849.68&ConnectionId=${connId}`;

  const resp = await fetch(wsUrl, {
    headers: {
      Upgrade: "websocket",
      Origin: "chrome-extension://jdiccldimpdaibmpdkjnbmckianbfold",
      "User-Agent":
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Safari/537.36 Edg/130.0.0.0",
    },
  });

  const ws = resp.webSocket;
  if (!ws) throw new Error("WebSocket upgrade failed");
  ws.accept();

  return await new Promise((resolve, reject) => {
    const chunks = [];
    const timer = setTimeout(() => {
      try { ws.close(); } catch (_) {}
      reject(new Error("TTS synthesis timeout"));
    }, 15000);

    ws.addEventListener("message", (event) => {
      if (typeof event.data === "string") {
        if (event.data.includes("Path:turn.end")) {
          clearTimeout(timer);
          try { ws.close(); } catch (_) {}
          const totalLen = chunks.reduce((acc, c) => acc + c.byteLength, 0);
          const out = new Uint8Array(totalLen);
          let offset = 0;
          for (const c of chunks) {
            out.set(c, offset);
            offset += c.byteLength;
          }
          resolve(out);
        }
      } else if (event.data instanceof ArrayBuffer) {
        const view = new DataView(event.data);
        const headerLen = view.getUint16(0, false);
        const audioOffset = 2 + headerLen;
        if (audioOffset < event.data.byteLength) {
          chunks.push(new Uint8Array(event.data, audioOffset));
        }
      }
    });

    ws.addEventListener("error", () => {
      clearTimeout(timer);
      reject(new Error("WebSocket error"));
    });

    const timestamp = new Date().toISOString();
    const configMsg =
      `X-Timestamp:${timestamp}\r\n` +
      `Content-Type:application/json; charset=utf-8\r\n` +
      `Path:speech.config\r\n\r\n` +
      JSON.stringify({
        context: {
          synthesis: {
            audio: {
              metadataoptions: {
                sentenceBoundaryEnabled: "false",
                wordBoundaryEnabled: "false",
              },
              outputFormat: "audio-24khz-48kbitrate-mono-mp3",
            },
          },
        },
      });
    ws.send(configMsg);

    const ssml =
      `<speak version='1.0' xmlns='http://www.w3.org/2001/10/synthesis' xml:lang='en-US'>` +
      `<voice name='${voice}'><prosody pitch='+0Hz' rate='${rate}'>${escapeXml(text)}</prosody></voice>` +
      `</speak>`;

    const ssmlMsg =
      `X-RequestId:${reqId}\r\n` +
      `Content-Type:application/ssml+xml\r\n` +
      `X-Timestamp:${timestamp}\r\n` +
      `Path:ssml\r\n\r\n` +
      ssml;
    ws.send(ssmlMsg);
  });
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

    const langVoices = VOICE_MAP[lang] || VOICE_MAP.en;
    const voice = langVoices[style] || langVoices.female;
    const rate = style === "anchor" ? "+10%" : "+0%";

    try {
      const mp3 = await synthesizeMp3(text, voice, rate);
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
