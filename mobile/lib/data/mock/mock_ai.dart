// DEMO AI — rule-based stand-in until the real LLM/STT/TTS backend (Phase 5).
// Every reply is prefixed as a demo so it is never mistaken for real advice.
import '../catalog.dart';
import '../models/chat.dart';
import '../models/space_design.dart';
import '../models/weather.dart';
import '../repositories/repositories.dart';
import 'mock_data.dart';

String _t(String lang, String en, String ur) => lang == 'ur' ? ur : en;

/// Words suggesting an emergency (English, Roman Urdu, Urdu).
const urgentKeywords = [
  'bleeding', 'blood', 'not breathing', 'breathing hard', 'seizure', 'fits',
  'collapsed', 'poison', 'broken', 'not eating', 'stopped eating', 'bloat',
  'khoon', 'saans', 'daura', 'behosh', 'zehar', 'khana nahi', 'phool gaya',
  'خون', 'سانس', 'دورہ', 'بے ہوش', 'زہر', 'کھانا نہیں', 'پھول گیا',
];

bool looksUrgent(String text) {
  final t = text.toLowerCase();
  return urgentKeywords.any(t.contains);
}

class MockAiRepository implements AiRepository {
  final Map<String, Conversation> _store = {};

  @override
  Future<List<Conversation>> conversations() async {
    await mockLatency(300);
    return _store.values.where((c) => c.messages.isNotEmpty).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  @override
  Future<Conversation?> conversation(String id) async {
    await mockLatency(150);
    return _store[id];
  }

  @override
  Future<Conversation> create({String? animalId}) async {
    final c = Conversation(
      id: MockIds.next('c'),
      title: '',
      messages: const [],
      updatedAt: DateTime.now(),
      animalId: animalId,
    );
    _store[c.id] = c;
    return c;
  }

  @override
  Future<Conversation> send(
    String conversationId, {
    required String text,
    required AiContext context,
    String? imagePath,
    bool viaVoice = false,
  }) async {
    final existing = _store[conversationId];
    if (existing == null) throw const AppException('not_found');
    final userMsg = ChatMessage(
      id: MockIds.next('m'),
      role: ChatRole.user,
      text: text,
      imagePath: imagePath,
      viaVoice: viaVoice,
      createdAt: DateTime.now(),
    );
    await mockLatency(1200);
    final urgent = looksUrgent(text);
    final reply = ChatMessage(
      id: MockIds.next('m'),
      role: ChatRole.assistant,
      text: _reply(text, context, urgent: urgent, hasImage: imagePath != null),
      urgent: urgent,
      createdAt: DateTime.now(),
    );
    final title = existing.title.isNotEmpty
        ? existing.title
        : (text.length > 40 ? '${text.substring(0, 40)}…' : text);
    final updated = Conversation(
      id: existing.id,
      title: title,
      messages: [...existing.messages, userMsg, reply],
      updatedAt: DateTime.now(),
      animalId: existing.animalId,
    );
    _store[conversationId] = updated;
    return updated;
  }

  String _reply(String q, AiContext ctx, {required bool urgent, required bool hasImage}) {
    final lang = ctx.lang;
    final t = q.toLowerCase();
    final parts = <String>[
      _t(lang, '(Demo reply — AI service not connected yet)',
          '(ڈیمو جواب — AI سروس ابھی منسلک نہیں)'),
    ];

    if (urgent) {
      parts.add(_t(lang,
          'This could be urgent. Please contact a qualified veterinarian as soon as possible. Keep the animal calm, in shade, with access to clean water, and do not give any medicine without a vet\'s advice.',
          'یہ ہنگامی صورتحال ہو سکتی ہے۔ براہِ کرم جلد از جلد کسی مستند ویٹرنری ڈاکٹر سے رابطہ کریں۔ جانور کو پرسکون، سائے میں اور صاف پانی کے ساتھ رکھیں، اور ڈاکٹر کے مشورے کے بغیر کوئی دوا نہ دیں۔'));
      return parts.join('\n\n');
    }

    if (hasImage) {
      parts.add(_t(lang,
          'I received your photo. Image analysis will be available once the vision service is connected. Meanwhile, describe what you see (behaviour, eating, droppings) and I can give general guidance.',
          'آپ کی تصویر موصول ہو گئی۔ تصویر کا تجزیہ وژن سروس منسلک ہونے کے بعد دستیاب ہوگا۔ تب تک جو نظر آ رہا ہے (رویہ، کھانا، فضلہ) بتائیں تو میں عمومی رہنمائی دے سکتا ہوں۔'));
    }

    bool has(List<String> words) => words.any(t.contains);
    final heatSoon = ctx.weather?.tip == WeatherTip.heat;

    if (has(['heat', 'hot', 'garmi', 'گرمی', 'loo'])) {
      parts.add(_t(lang,
          'In hot weather: keep shade and airflow, change drinking water often, avoid handling or transport in the afternoon, and watch for panting or wings held away from the body.',
          'گرمی میں: سایہ اور ہوا کا گزر رکھیں، پینے کا پانی بار بار بدلیں، دوپہر میں جانوروں کو ہاتھ لگانے یا منتقل کرنے سے گریز کریں، اور ہانپنے یا پر جسم سے دور رکھنے پر نظر رکھیں۔'));
    } else if (has(['food', 'feed', 'eat', 'khana', 'khurak', 'chara', 'خوراک', 'کھانا', 'چارہ'])) {
      parts.add(_t(lang,
          'Feeding depends on species and age. Offer a balanced base feed suited to the species, fresh water at all times, and introduce any new food gradually. A local vet or experienced breeder can confirm amounts for your animals.',
          'خوراک نسل اور عمر پر منحصر ہے۔ نسل کے مطابق متوازن بنیادی خوراک دیں، ہر وقت صاف پانی رکھیں، اور نئی خوراک آہستہ آہستہ شامل کریں۔ مقدار کی تصدیق مقامی ویٹرنری ڈاکٹر یا تجربہ کار بریڈر سے کریں۔'));
    } else if (has(['cage', 'shed', 'house', 'space', 'pinjra', 'پنجرہ', 'شیڈ', 'جگہ'])) {
      parts.add(_t(lang,
          'For housing, focus on enough space to move freely, cross-ventilation without direct drafts, protection from rain and predators, and easy cleaning. Try the Space Planner for a conceptual layout.',
          'رہائش کے لیے آزادانہ حرکت کی جگہ، براہِ راست جھونکوں کے بغیر ہوا کا گزر، بارش اور شکاری جانوروں سے حفاظت، اور آسان صفائی پر توجہ دیں۔ تصوراتی نقشے کے لیے اسپیس پلانر آزمائیں۔'));
    } else {
      parts.add(_t(lang,
          'Thanks for your question. Once the AI service is connected I will answer using curated animal-care guidance, your animal details, city and weather.',
          'سوال کا شکریہ۔ AI سروس منسلک ہونے کے بعد میں منتخب معلومات، آپ کے جانور کی تفصیل، شہر اور موسم کو مدنظر رکھ کر جواب دوں گا۔'));
    }

    if (heatSoon && ctx.city != null) {
      parts.add(_t(lang,
          'Note: high temperatures are expected in ${ctx.city} over the next few days.',
          'نوٹ: اگلے چند دنوں میں ${ctx.city} میں زیادہ درجہ حرارت متوقع ہے۔'));
    }
    if (ctx.animalSummary != null) {
      parts.add(_t(lang, 'About your animal: ${ctx.animalSummary}.',
          'آپ کا جانور: ${ctx.animalSummary}۔'));
    }
    return parts.join('\n\n');
  }

  @override
  Future<void> delete(String id) async {
    await mockLatency(200);
    _store.remove(id);
  }

  @override
  Future<String> transcribe(String audioPath, {required String lang}) async {
    await mockLatency(1300);
    return _t(lang, 'How should I care for my birds in hot weather?',
        'گرمی میں اپنے پرندوں کا خیال کیسے رکھوں؟');
  }

  @override
  Future<String?> synthesize(String text, {required String lang}) async {
    await mockLatency(600);
    return null; // No real audio in demo mode; UI simulates playback.
  }

  @override
  Future<String> improveListingDescription({
    required String categoryId,
    required String title,
    required String lang,
    String? breed,
    String? age,
    int quantity = 1,
    String description = '',
  }) async {
    await mockLatency(1000);
    final cat = Catalog.byId(categoryId);
    // Uses ONLY seller-provided facts. Adds nothing about health, purity,
    // vaccination or pedigree.
    final facts = <String>[
      _t(lang, '${cat.en}${quantity > 1 ? ' × $quantity' : ''}',
          '${cat.ur}${quantity > 1 ? ' × $quantity' : ''}'),
      if (breed != null && breed.isNotEmpty) _t(lang, 'Breed (as stated by seller): $breed', 'نسل (فروخت کنندہ کے مطابق): $breed'),
      if (age != null && age.isNotEmpty) _t(lang, 'Age (as stated by seller): $age', 'عمر (فروخت کنندہ کے مطابق): $age'),
    ];
    final intro = _t(lang, '$title.', '$title۔');
    final body = description.trim().isEmpty
        ? ''
        : '\n\n${description.trim()}';
    final outro = _t(lang,
        '\n\nContact for details or to arrange a visit.',
        '\n\nمزید تفصیل یا دیکھنے کے لیے رابطہ کریں۔');
    return '$intro\n${facts.map((f) => '• $f').join('\n')}$body$outro';
  }
}

class MockPlannerRepository implements PlannerRepository {
  final List<SpaceDesign> _saved = [];

  @override
  Future<SpacePlan> generate(SpaceInput input, {required String lang, WeatherInfo? weather}) async {
    await mockLatency(1400);
    final bird = input.category.group == AnimalGroup.birds;
    final tip = weather?.tip;
    String t(String en, String ur) => _t(lang, en, ur);

    final zones = bird
        ? const [
            PlanZone(key: 'zone_perching', share: 0.4),
            PlanZone(key: 'zone_nesting', share: 0.25),
            PlanZone(key: 'zone_feed_water', share: 0.2),
            PlanZone(key: 'zone_cleaning', share: 0.15),
          ]
        : const [
            PlanZone(key: 'zone_shelter', share: 0.4),
            PlanZone(key: 'zone_open', share: 0.35),
            PlanZone(key: 'zone_feed_water', share: 0.15),
            PlanZone(key: 'zone_cleaning', share: 0.1),
          ];

    return SpacePlan(
      isDemo: true,
      zones: zones,
      ventilation: [
        input.indoor
            ? t('Place the enclosure where air can cross the room, but not directly in front of a fan or AC vent.',
                'پنجرہ ایسی جگہ رکھیں جہاں کمرے میں ہوا کا گزر ہو، مگر پنکھے یا اے سی کے بالکل سامنے نہیں۔')
            : t('Keep openings on two opposite sides for cross-ventilation; block the side facing prevailing dusty winds.',
                'ہوا کے گزر کے لیے آمنے سامنے دو اطراف کھلی رکھیں؛ گرد آلود ہوا والی سمت بند رکھیں۔'),
        t('Avoid ammonia build-up: remove droppings and wet bedding regularly.',
            'امونیا جمع ہونے سے بچیں: فضلہ اور گیلا بچھونا باقاعدگی سے صاف کریں۔'),
      ],
      shade: [
        input.indoor
            ? t('Avoid direct afternoon sun through windows.', 'کھڑکی سے آنے والی دوپہر کی براہِ راست دھوپ سے بچائیں۔')
            : t('Provide a solid roof over at least the shelter zone, with extra shade on the west side.',
                'کم از کم شیلٹر والے حصے پر پکی چھت اور مغربی جانب اضافی سایہ رکھیں۔'),
      ],
      weather: [
        if (tip == WeatherTip.heat)
          t('Hot days ahead in ${input.city}: consider reflective roofing and extra water points.',
              '${input.city} میں گرم دن متوقع ہیں: چمکدار/منعکس چھت اور پانی کی اضافی جگہوں پر غور کریں۔'),
        if (tip == WeatherTip.rain)
          t('Rain expected: raise the floor or add drainage so the space stays dry.',
              'بارش متوقع ہے: فرش اونچا کریں یا نکاسی کا انتظام کریں تاکہ جگہ خشک رہے۔'),
        if (tip == WeatherTip.cold)
          t('Cold nights expected: add wind protection and dry bedding in the shelter zone.',
              'سرد راتیں متوقع ہیں: شیلٹر میں ہوا سے بچاؤ اور خشک بچھونا رکھیں۔'),
        if (tip == null)
          t('Plan for Pakistan\'s summer heat and monsoon rain even if current weather is mild.',
              'موجودہ موسم معتدل ہو تب بھی گرمیوں اور مون سون کے لیے منصوبہ بندی کریں۔'),
      ],
      welfare: [
        t('Suitable capacity depends on species-specific guidance; this plan does not estimate how many animals fit.',
            'مناسب تعداد نسل کے مخصوص معیار پر منحصر ہے؛ یہ منصوبہ جانوروں کی تعداد کا اندازہ نہیں لگاتا۔'),
        t('Animals should be able to stand, turn, rest and move without crowding.',
            'جانور بغیر ہجوم کے کھڑے ہو سکیں، مڑ سکیں، آرام کر سکیں اور چل پھر سکیں۔'),
      ],
      improvements: [
        t('Add a separate area to isolate a new or unwell animal.', 'نئے یا بیمار جانور کو الگ رکھنے کے لیے علیحدہ جگہ بنائیں۔'),
        if (input.heightFt == null && bird)
          t('Add the height so flight space can be considered.', 'اونچائی شامل کریں تاکہ اڑنے کی جگہ کو مدنظر رکھا جا سکے۔'),
      ],
    );
  }

  @override
  Future<List<SpaceDesign>> savedDesigns() async {
    await mockLatency(300);
    return [..._saved]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<SpaceDesign?> design(String id) async {
    await mockLatency(150);
    return _saved.where((d) => d.id == id).firstOrNull;
  }

  @override
  Future<SpaceDesign> save(SpaceDesign design) async {
    await mockLatency(300);
    _saved.removeWhere((d) => d.id == design.id);
    _saved.add(design);
    return design;
  }

  @override
  Future<void> delete(String id) async {
    await mockLatency(200);
    _saved.removeWhere((d) => d.id == id);
  }
}
