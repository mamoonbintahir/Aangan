const ai = require('../integrations/llm');
const { logger } = require('../utils/logger');

const t = (lang, en, ur) => (lang === 'ur' ? ur : en);
const ZONE_KEYS = ['zone_perching', 'zone_nesting', 'zone_feed_water', 'zone_cleaning', 'zone_shelter', 'zone_open'];

function defaultZones(group) {
  return group === 'birds'
    ? [
        { key: 'zone_perching', share: 0.4 },
        { key: 'zone_nesting', share: 0.25 },
        { key: 'zone_feed_water', share: 0.2 },
        { key: 'zone_cleaning', share: 0.15 },
      ]
    : [
        { key: 'zone_shelter', share: 0.4 },
        { key: 'zone_open', share: 0.35 },
        { key: 'zone_feed_water', share: 0.15 },
        { key: 'zone_cleaning', share: 0.1 },
      ];
}

/** Deterministic, conservative plan. Never estimates capacity. */
function rulePlan(input, { lang, group, tip }) {
  const bird = group === 'birds';
  return {
    source: 'rules',
    zones: defaultZones(group),
    ventilation: [
      input.indoor
        ? t(lang, 'Place the enclosure where air can cross the room, but not directly in front of a fan or AC vent.', 'پنجرہ ایسی جگہ رکھیں جہاں کمرے میں ہوا کا گزر ہو، مگر پنکھے یا اے سی کے بالکل سامنے نہیں۔')
        : t(lang, 'Keep openings on two opposite sides for cross-ventilation; block the side facing dusty winds.', 'ہوا کے گزر کے لیے آمنے سامنے دو اطراف کھلی رکھیں؛ گرد آلود ہوا والی سمت بند رکھیں۔'),
      t(lang, 'Avoid ammonia build-up: remove droppings and wet bedding regularly.', 'امونیا جمع ہونے سے بچیں: فضلہ اور گیلا بچھونا باقاعدگی سے صاف کریں۔'),
    ],
    shade: [
      input.indoor
        ? t(lang, 'Avoid direct afternoon sun through windows.', 'کھڑکی سے آنے والی دوپہر کی براہِ راست دھوپ سے بچائیں۔')
        : t(lang, 'Provide a solid roof over at least the shelter zone, with extra shade on the west side.', 'کم از کم شیلٹر والے حصے پر پکی چھت اور مغربی جانب اضافی سایہ رکھیں۔'),
    ],
    weather: [
      tip === 'heat' && t(lang, `Hot days ahead in ${input.city}: consider reflective roofing and extra water points.`, `${input.city} میں گرم دن متوقع ہیں: منعکس چھت اور پانی کی اضافی جگہوں پر غور کریں۔`),
      tip === 'rain' && t(lang, 'Rain expected: raise the floor or add drainage so the space stays dry.', 'بارش متوقع ہے: فرش اونچا کریں یا نکاسی کا انتظام کریں تاکہ جگہ خشک رہے۔'),
      tip === 'cold' && t(lang, 'Cold nights expected: add wind protection and dry bedding in the shelter zone.', 'سرد راتیں متوقع ہیں: شیلٹر میں ہوا سے بچاؤ اور خشک بچھونا رکھیں۔'),
      !tip && t(lang, "Plan for Pakistan's summer heat and monsoon rain even if the weather is mild now.", 'موجودہ موسم معتدل ہو تب بھی گرمیوں اور مون سون کے لیے منصوبہ بندی کریں۔'),
    ].filter(Boolean),
    welfare: [
      t(lang, 'Suitable capacity depends on species-specific guidance; this plan does not estimate how many animals fit.', 'مناسب تعداد نسل کے مخصوص معیار پر منحصر ہے؛ یہ منصوبہ جانوروں کی تعداد کا اندازہ نہیں لگاتا۔'),
      t(lang, 'Animals should be able to stand, turn, rest and move without crowding.', 'جانور بغیر ہجوم کے کھڑے ہو سکیں، مڑ سکیں، آرام کر سکیں اور چل پھر سکیں۔'),
    ],
    improvements: [
      t(lang, 'Add a separate area to isolate a new or unwell animal.', 'نئے یا بیمار جانور کو الگ رکھنے کے لیے علیحدہ جگہ بنائیں۔'),
      bird && !input.heightFt && t(lang, 'Add the height so flight space can be considered.', 'اونچائی شامل کریں تاکہ اڑنے کی جگہ کو مدنظر رکھا جا سکے۔'),
    ].filter(Boolean),
  };
}

const strList = (v, max = 5) =>
  Array.isArray(v) ? v.filter((x) => typeof x === 'string' && x.trim()).map((x) => x.trim().slice(0, 400)).slice(0, max) : [];

/** Validates/normalises AI JSON; returns null if unusable. */
function sanitizeAiPlan(j, group) {
  if (!j || typeof j !== 'object') return null;
  let zones = Array.isArray(j.zones)
    ? j.zones.filter((z) => ZONE_KEYS.includes(z?.key) && Number(z.share) > 0).map((z) => ({ key: z.key, share: Number(z.share) }))
    : [];
  if (zones.length < 2) zones = defaultZones(group);
  const sum = zones.reduce((a, z) => a + z.share, 0);
  zones = zones.map((z) => ({ key: z.key, share: Math.round((z.share / sum) * 100) / 100 }));
  const plan = {
    source: 'ai',
    zones,
    ventilation: strList(j.ventilation),
    shade: strList(j.shade),
    weather: strList(j.weather),
    welfare: strList(j.welfare),
    improvements: strList(j.improvements),
  };
  if (!plan.ventilation.length || !plan.welfare.length) return null;
  return plan;
}

async function generatePlan(input, { lang = 'ur', group, categoryName, weather }) {
  const tip = weather?.tip || null;
  if (!ai.isAiConfigured()) return rulePlan(input, { lang, group, tip });
  try {
    const raw = await ai.chat(
      [
        {
          role: 'system',
          content: [
            'You are an animal housing advisor for Pakistan. Produce CONCEPTUAL guidance only, not engineering or construction plans.',
            `Write every string in ${lang === 'ur' ? 'simple Urdu script' : 'simple English'}; each item one short sentence.`,
            'Never state how many animals fit and never claim a space is suitable without species-specific standards. Never recommend overcrowding.',
            'Account for the city climate and the weather summary given.',
            `Respond ONLY with JSON: {"zones":[{"key":one of ${JSON.stringify(ZONE_KEYS)},"share":0-1}],"ventilation":[..],"shade":[..],"weather":[..],"welfare":[..],"improvements":[..]}. 2–4 items per list, 3–5 zones whose shares sum to 1.`,
          ].join('\n'),
        },
        {
          role: 'user',
          content: JSON.stringify({
            animal: categoryName,
            group,
            lengthFt: input.lengthFt,
            widthFt: input.widthFt,
            heightFt: input.heightFt || null,
            indoor: input.indoor,
            city: input.city,
            notes: input.notes || null,
            setupType: input.setupType || null,
            breed: input.breed || null,
            weather: weather ? { now: `${weather.tempC}°C ${weather.condition}`, next3Days: weather.days?.slice(0, 3), tip } : null,
          }),
        },
      ],
      { json: true, temperature: 0.3, maxTokens: 900 },
    );
    const plan = sanitizeAiPlan(JSON.parse(raw), group);
    if (plan) return plan;
    throw new Error('invalid_ai_plan');
  } catch (err) {
    logger.warn({ err: err.message }, 'AI planner failed, using rules');
    return rulePlan(input, { lang, group, tip });
  }
}

module.exports = { generatePlan, rulePlan, sanitizeAiPlan, ZONE_KEYS };
