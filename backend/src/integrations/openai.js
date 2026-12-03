// Thin OpenAI client using fetch (chat, vision, speech-to-text, text-to-speech).
// Every call has a timeout; callers handle failures with a fallback.
const { env } = require('../config/env');

const isAiConfigured = () => Boolean(env.openaiApiKey);

async function call(path, init) {
  const res = await fetch(`${env.openaiBaseUrl}${path}`, {
    ...init,
    headers: { Authorization: `Bearer ${env.openaiApiKey}`, ...(init.headers || {}) },
    signal: AbortSignal.timeout(env.aiTimeoutMs),
  });
  if (!res.ok) {
    const body = await res.text().catch(() => '');
    const err = new Error(`openai_http_${res.status}`);
    err.status = res.status;
    err.body = body.slice(0, 300);
    throw err;
  }
  return res;
}

/**
 * messages: [{ role: 'system'|'user'|'assistant', content: string | parts[] }]
 * Returns the assistant text.
 */
async function chat(messages, { model, temperature = 0.4, json = false, maxTokens = 700 } = {}) {
  const res = await call('/chat/completions', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      model: model || env.openaiChatModel,
      messages,
      temperature,
      max_tokens: maxTokens,
      ...(json ? { response_format: { type: 'json_object' } } : {}),
    }),
  });
  const j = await res.json();
  return (j.choices?.[0]?.message?.content || '').trim();
}

/** Speech-to-text. `lang` is an ISO-639-1 hint ("ur" or "en"). */
async function transcribe(buffer, { mimeType = 'audio/m4a', filename = 'audio.m4a', lang = 'ur' } = {}) {
  const form = new FormData();
  form.append('file', new Blob([buffer], { type: mimeType }), filename);
  form.append('model', env.openaiSttModel);
  form.append('language', lang);
  const res = await call('/audio/transcriptions', { method: 'POST', body: form });
  const j = await res.json();
  return (j.text || '').trim();
}

/** Text-to-speech, returns an MP3 buffer. */
async function speech(text, { lang = 'ur' } = {}) {
  const res = await call('/audio/speech', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      model: env.openaiTtsModel,
      voice: env.openaiTtsVoice,
      input: text.slice(0, 4000),
      response_format: 'mp3',
      instructions:
        lang === 'ur'
          ? 'Speak in clear, warm, natural Pakistani Urdu at a calm pace.'
          : 'Speak clearly and warmly at a calm pace.',
    }),
  });
  return Buffer.from(await res.arrayBuffer());
}

module.exports = { isAiConfigured, chat, transcribe, speech };
