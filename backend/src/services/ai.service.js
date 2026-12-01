const { Knowledge, Category } = require('../models');
const ai = require('../integrations/openai');
const { getAiConfig } = require('./aiConfig');
const { logger } = require('../utils/logger');

const t = (lang, en, ur) => (lang === 'ur' ? ur : en);

/** Emergency keywords (English, Roman Urdu, Urdu). Server-side safety net. */
const URGENT = [
  'bleeding', 'blood', 'not breathing', 'breathing hard', 'cannot breathe', 'seizure', 'fits',
  'collapsed', 'poison', 'broken leg', 'broken bone', 'not eating', 'stopped eating', 'bloat',
  'khoon', 'saans', 'daura', 'behosh', 'zehar', 'khana nahi', 'phool gaya',
  'خون', 'سانس', 'دورہ', 'بے ہوش', 'زہر', 'کھانا نہیں', 'پھول گیا',
];
const looksUrgent = (text) => {
  const s = String(text || '').toLowerCase();
  return URGENT.some((k) => s.includes(k));
};

function systemPrompt(lang, ctx, extra) {
  const lines = [
    'You are Aangan AI, a friendly assistant for bird and livestock keepers in Pakistan.',
    `Always reply in ${lang === 'ur' ? 'simple Urdu script (اردو). If the user writes Roman Urdu, still reply in Urdu script.' : 'simple English'}.`,
    'Keep answers short and practical: 3–7 short sentences or a few bullet points. No long essays.',
    'Use local context: Pakistani climate, common local breeds, PKR, locally available feeds.',
    'SAFETY RULES (always follow):',
    '- Never give a definitive diagnosis. Describe possibilities and say you are not certain.',
    '- Never prescribe medicines, injections or dosages. Say a qualified veterinarian must decide.',
    '- If symptoms could be an emergency (bleeding, breathing trouble, seizures, collapse, poisoning, bloat, not eating for a day or more, severe injury), start your reply with the token [URGENT] and tell the user to contact a veterinarian immediately, plus simple safe first steps (calm, shade, clean water).',
    '- Do not invent facts. If unsure, say so.',
    '- Never help trade protected or illegally captured wildlife (e.g. falcons, wild native parrots, houbara, turtles, deer).',
    '- You only discuss animal care, housing, feeding, seasonal care, buying/selling animals responsibly and related topics. Politely decline unrelated requests.',
  ];
  if (ctx.city) lines.push(`User city: ${ctx.city}.`);
  if (ctx.season) lines.push(`Current season in Pakistan: ${ctx.season}.`);
  if (ctx.weather) lines.push(`Weather now: ${ctx.weather}.`);
  if (ctx.animal) lines.push(`The question is about the user's animal: ${ctx.animal}.`);
  if (ctx.knowledge?.length) {
    lines.push('Curated reference notes (prefer these over general knowledge):');
    ctx.knowledge.forEach((k, i) => lines.push(`[${i + 1}] ${k.title}: ${k.body.slice(0, 1200)}${k.source ? ` (source: ${k.source})` : ''}`));
  }
  if (extra) lines.push(`Admin instructions: ${extra}`);
  return lines.join('\n');
}

function seasonFor(date = new Date()) {
  const m = date.getMonth() + 1;
  if (m >= 4 && m <= 6) return 'summer (hot)';
  if (m >= 7 && m <= 9) return 'monsoon (hot and humid, rain)';
  if (m >= 10 && m <= 11) return 'autumn (mild)';
  return 'winter (cold nights)';
}

async function findKnowledge(question, categoryKey) {
  try {
    const filter = { status: 'active', $text: { $search: String(question).slice(0, 200) } };
    let docs = await Knowledge.find(filter, { score: { $meta: 'textScore' } })
      .sort({ score: { $meta: 'textScore' } })
      .limit(3)
      .lean();
    if (categoryKey) {
      const byCat = await Knowledge.find({ status: 'active', categories: categoryKey }).limit(2).lean();
      const ids = new Set(docs.map((d) => String(d._id)));
      docs = [...docs, ...byCat.filter((d) => !ids.has(String(d._id)))].slice(0, 4);
    }
    return docs;
  } catch {
    return []; // text index may not exist yet
  }
}

/** Rule-based answer used when no AI key is configured or the provider fails. */
function fallbackAnswer(q, lang, { urgent, hasImage, city, animal }) {
  const s = String(q).toLowerCase();
  const parts = [t(lang, '(Basic answer — the AI service is not available right now.)', '(بنیادی جواب — AI سروس اس وقت دستیاب نہیں۔)')];
  if (urgent) {
    parts.push(t(lang,
      'This could be urgent. Please contact a qualified veterinarian as soon as possible. Keep the animal calm, in shade, with clean water, and do not give any medicine without a vet\'s advice.',
      'یہ ہنگامی صورتحال ہو سکتی ہے۔ براہِ کرم جلد از جلد کسی مستند ویٹرنری ڈاکٹر سے رابطہ کریں۔ جانور کو پرسکون، سائے میں اور صاف پانی کے ساتھ رکھیں، اور ڈاکٹر کے مشورے کے بغیر کوئی دوا نہ دیں۔'));
    return parts.join('\n\n');
  }
  if (hasImage) parts.push(t(lang, 'I received your photo but cannot analyse images right now. Please describe what you see.', 'تصویر موصول ہوئی مگر ابھی اس کا تجزیہ ممکن نہیں۔ براہِ کرم جو نظر آ رہا ہے وہ لکھیں۔'));
  const has = (w) => w.some((x) => s.includes(x));
  if (has(['heat', 'hot', 'garmi', 'گرمی', 'loo'])) {
    parts.push(t(lang,
      'In hot weather: give shade and airflow, change drinking water often, avoid handling or transport in the afternoon, and watch for panting.',
      'گرمی میں: سایہ اور ہوا کا گزر رکھیں، پانی بار بار بدلیں، دوپہر میں جانوروں کو منتقل نہ کریں اور ہانپنے پر نظر رکھیں۔'));
  } else if (has(['food', 'feed', 'eat', 'khana', 'khurak', 'chara', 'خوراک', 'کھانا', 'چارہ'])) {
    parts.push(t(lang,
      'Feeding depends on species and age. Give a balanced feed suited to the species, fresh water at all times, and introduce new food slowly. A local vet can confirm amounts.',
      'خوراک نسل اور عمر پر منحصر ہے۔ متوازن خوراک اور ہر وقت صاف پانی دیں، نئی خوراک آہستہ شامل کریں۔ مقدار مقامی ڈاکٹر سے پوچھیں۔'));
  } else if (has(['cage', 'shed', 'house', 'space', 'pinjra', 'پنجرہ', 'شیڈ', 'جگہ'])) {
    parts.push(t(lang,
      'Housing needs room to move, airflow without direct drafts, protection from rain and predators, and easy cleaning. Try the Space Planner.',
      'رہائش میں حرکت کی جگہ، براہِ راست جھونکوں کے بغیر ہوا، بارش اور شکاری جانوروں سے حفاظت اور آسان صفائی ضروری ہے۔ اسپیس پلانر آزمائیں۔'));
  } else {
    parts.push(t(lang, 'Please try again in a little while for a detailed answer.', 'تفصیلی جواب کے لیے تھوڑی دیر بعد دوبارہ کوشش کریں۔'));
  }
  if (city) parts.push(t(lang, `City: ${city}.`, `شہر: ${city}۔`));
  if (animal) parts.push(t(lang, `Your animal: ${animal}.`, `آپ کا جانور: ${animal}۔`));
  return parts.join('\n\n');
}

/**
 * Answers a question in a conversation.
 * history: previous messages [{role, text}] (oldest first)
 * Returns { text, urgent, source: 'ai'|'fallback' }.
 */
async function answer({ question, history = [], lang = 'ur', imageUrl, city, weather, animal, categoryKey }) {
  const cfg = await getAiConfig();
  const keywordUrgent = looksUrgent(question);
  if (!cfg.enabled || !ai.isAiConfigured()) {
    return { text: fallbackAnswer(question, lang, { urgent: keywordUrgent, hasImage: Boolean(imageUrl), city, animal }), urgent: keywordUrgent, source: 'fallback' };
  }
  const knowledge = await findKnowledge(question, categoryKey);
  const sys = systemPrompt(lang, { city, weather, animal, knowledge, season: seasonFor() }, cfg.extraInstructions);
  const msgs = [{ role: 'system', content: sys }];
  for (const m of history.slice(-cfg.maxHistory)) msgs.push({ role: m.role, content: m.text });
  const userContent = imageUrl && cfg.visionEnabled
    ? [{ type: 'text', text: question }, { type: 'image_url', image_url: { url: imageUrl } }]
    : question;
  msgs.push({ role: 'user', content: userContent });
  try {
    let text = await ai.chat(msgs, { model: cfg.model || undefined, temperature: cfg.temperature });
    let urgent = keywordUrgent;
    if (text.startsWith('[URGENT]')) {
      urgent = true;
      text = text.replace(/^\[URGENT\]\s*/, '');
    }
    if (!text) throw new Error('empty_ai_reply');
    return { text, urgent, source: 'ai' };
  } catch (err) {
    logger.warn({ err: err.message, status: err.status }, 'AI chat failed, using fallback');
    return { text: fallbackAnswer(question, lang, { urgent: keywordUrgent, hasImage: Boolean(imageUrl), city, animal }), urgent: keywordUrgent, source: 'fallback' };
  }
}

/** Listing assistant: rewrites only seller-provided facts. */
async function improveListing({ title, categoryKey, breed, age, quantity = 1, description = '', lang = 'ur' }) {
  const cat = await Category.findOne({ key: categoryKey }).lean();
  const catName = cat ? (lang === 'ur' ? cat.ur : cat.en) : categoryKey;
  const facts = { title, category: catName, breed: breed || null, age: age || null, quantity, description };
  if (ai.isAiConfigured()) {
    try {
      const text = await ai.chat([
        {
          role: 'system',
          content: [
            'You write short, honest marketplace descriptions for animals in Pakistan.',
            `Write in ${lang === 'ur' ? 'simple Urdu script' : 'simple English'}, 2–5 short sentences, no emojis, no hashtags.`,
            'STRICT RULES: Use ONLY the facts provided. Do NOT add or imply health status, vaccination, breed purity, pedigree, weight, milk yield, age, gender, ownership verification or any other claim that is not in the facts.',
            'If a fact is missing, leave it out. Mark breed and age as "as stated by the seller" when present.',
            'Return only the description text.',
          ].join('\n'),
        },
        { role: 'user', content: JSON.stringify(facts) },
      ], { temperature: 0.3, maxTokens: 300 });
      if (text) return { text, source: 'ai' };
    } catch (err) {
      logger.warn({ err: err.message }, 'Listing assistant failed, using template');
    }
  }
  const lines = [
    t(lang, `${title}.`, `${title}۔`),
    `• ${catName}${quantity > 1 ? ` × ${quantity}` : ''}`,
    breed ? t(lang, `• Breed (as stated by seller): ${breed}`, `• نسل (فروخت کنندہ کے مطابق): ${breed}`) : null,
    age ? t(lang, `• Age (as stated by seller): ${age}`, `• عمر (فروخت کنندہ کے مطابق): ${age}`) : null,
    description.trim() ? `\n${description.trim()}` : null,
    t(lang, '\nContact for details or to arrange a visit.', '\nمزید تفصیل یا دیکھنے کے لیے رابطہ کریں۔'),
  ].filter(Boolean);
  return { text: lines.join('\n'), source: 'template' };
}

/** Short conversation title from the first question. */
function titleFrom(text) {
  const s = String(text).replace(/\s+/g, ' ').trim();
  return s.length > 48 ? `${s.slice(0, 48)}…` : s;
}

module.exports = { answer, improveListing, looksUrgent, fallbackAnswer, titleFrom, seasonFor, systemPrompt };
