// Google Gemini client (free tier available, no card needed).
// Accepts OpenAI-style messages so the rest of the code is provider-agnostic.
const { env } = require('../config/env');

const isGeminiConfigured = () => Boolean(env.geminiApiKey);

async function toPart(part) {
  if (typeof part === 'string') return { text: part };
  if (part.type === 'text') return { text: part.text };
  if (part.type === 'image_url') {
    // Gemini needs the image bytes; fetch from our own storage (Cloudinary).
    const res = await fetch(part.image_url.url, { signal: AbortSignal.timeout(15000) });
    if (!res.ok) throw new Error(`image_fetch_${res.status}`);
    const mimeType = (res.headers.get('content-type') || 'image/jpeg').split(';')[0];
    const data = Buffer.from(await res.arrayBuffer()).toString('base64');
    return { inlineData: { mimeType, data } };
  }
  return { text: String(part.text || '') };
}

async function generate(body, model) {
  const res = await fetch(`${env.geminiBaseUrl}/models/${model || env.geminiModel}:generateContent`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', 'x-goog-api-key': env.geminiApiKey },
    body: JSON.stringify(body),
    signal: AbortSignal.timeout(env.aiTimeoutMs),
  });
  if (!res.ok) {
    const err = new Error(`gemini_http_${res.status}`);
    err.status = res.status;
    err.body = (await res.text().catch(() => '')).slice(0, 300);
    throw err;
  }
  const j = await res.json();
  const parts = j.candidates?.[0]?.content?.parts || [];
  return parts.map((p) => p.text || '').join('').trim();
}

/** messages: [{ role: 'system'|'user'|'assistant', content: string | parts[] }] */
async function chat(messages, { model, temperature = 0.4, json = false, maxTokens = 700 } = {}) {
  const system = messages.filter((m) => m.role === 'system').map((m) => m.content).join('\n\n');
  const contents = [];
  for (const m of messages.filter((x) => x.role !== 'system')) {
    const parts = Array.isArray(m.content) ? await Promise.all(m.content.map(toPart)) : [{ text: m.content }];
    contents.push({ role: m.role === 'assistant' ? 'model' : 'user', parts });
  }
  return generate({
    ...(system ? { systemInstruction: { parts: [{ text: system }] } } : {}),
    contents,
    generationConfig: {
      temperature,
      // Thinking models count reasoning tokens as output: leave headroom.
      maxOutputTokens: Math.max(2048, maxTokens * 3),
      ...(json ? { responseMimeType: 'application/json' } : {}),
    },
  }, model);
}

/** Speech-to-text by asking the model to transcribe the audio. */
async function transcribe(buffer, { mimeType = 'audio/wav', lang = 'ur' } = {}) {
  const instruction = lang === 'ur'
    ? 'Transcribe this audio exactly. The speaker uses Urdu (possibly mixed with English). Write Urdu in Urdu script. Output only the transcript, nothing else. If there is no speech, output nothing.'
    : 'Transcribe this audio exactly. Output only the transcript, nothing else. If there is no speech, output nothing.';
  return generate({
    contents: [{ role: 'user', parts: [{ text: instruction }, { inlineData: { mimeType, data: buffer.toString('base64') } }] }],
    generationConfig: { temperature: 0, maxOutputTokens: 2048 },
  });
}

module.exports = { isGeminiConfigured, chat, transcribe };
