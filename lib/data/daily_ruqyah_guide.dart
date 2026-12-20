import 'package:http/http.dart' as http;

import '../models/recitation.dart';
import '../services/ruqyah_api_service.dart';

/// One topic of the Daily Ruqyah Guide: a short list of ayahs and prophetic
/// duas, by [Ayah.ref], read and played together.
///
/// Refs in the app's own catalogue open offline. Others ("9:14") are fetched
/// from the Quran API on first open and kept on the phone after that.
class RuqyahGuideTopic {
  final String id;
  final String title;
  final String arabicTitle;
  final String summary;
  final List<String> refs;

  /// Place in the guide (smaller first). Null: the built-in place for a
  /// built-in id, else the end. See [mergeGuideTopics].
  final int? order;

  /// False hides the topic (a document can hide a built-in topic this way).
  final bool published;

  const RuqyahGuideTopic({
    required this.id,
    required this.title,
    required this.arabicTitle,
    required this.summary,
    required this.refs,
    this.order,
    this.published = true,
  });

  /// A topic from the admin site (Firestore `ruqyah_topics/{id}`). Refs the
  /// app could not open are dropped. A published topic needs a title and at
  /// least one usable ref, else this throws [FormatException] and the
  /// document is skipped.
  factory RuqyahGuideTopic.fromMap(Map<String, dynamic> data, String id) {
    final published = data['published'] != false;
    final title = (data['title'] as String? ?? '').trim();
    final refs = [
      for (final r in data['refs'] as List? ?? const [])
        if (r is String && _canOpen(r.trim())) r.trim(),
    ];
    if (published && (title.isEmpty || refs.isEmpty)) {
      throw FormatException('Topic $id needs a title and a verse.');
    }
    final order = data['order'];
    return RuqyahGuideTopic(
      id: id,
      title: title,
      arabicTitle: (data['arabic_title'] as String? ?? '').trim(),
      summary: (data['summary'] as String? ?? '').trim(),
      refs: refs,
      order: order is num ? order.toInt() : null,
      published: published,
    );
  }

  /// A Quran verse (fetched if need be) or a dua the app carries.
  static bool _canOpen(String ref) =>
      _isQuranRef.hasMatch(ref) || RuqyahApiService.findByRef(ref) != null;

  String get trackId => 'guide_$id';

  /// Whether every verse is already on the phone, so [load] needs no network.
  bool get isReady => refs.every((r) => RuqyahApiService.findByRef(r) != null);

  /// "6 verses • 2 duas": Quran refs ("2:255") are verses, the rest duas.
  String get countLabel {
    final verses = refs.where(_isQuranRef.hasMatch).length;
    return RuqyahGuideTopic.countLabelFor(verses, refs.length - verses);
  }

  static final RegExp _isQuranRef = RegExp(r'^\d+:\d+$');

  /// The topic as a recitation, in [refs] order. Verses the app doesn't hold
  /// are fetched once and kept; throws [MissingVersesException] if that
  /// fails.
  Future<RecitationContent> load({http.Client? client}) async {
    final ayahs = await RuqyahApiService.resolveRefs(refs, client: client);
    return RecitationContent(
      id: trackId,
      title: title,
      arabicTitle: arabicTitle,
      subtitle: countLabel,
      category: 'Daily Ruqyah Guide',
      ayahs: ayahs,
    );
  }

  /// "12 verses • 2 duas", leaving out a part that is zero.
  static String countLabelFor(int verses, int duas) => [
    if (verses > 0) '$verses ${verses == 1 ? 'verse' : 'verses'}',
    if (duas > 0) '$duas ${duas == 1 ? 'dua' : 'duas'}',
  ].join(' • ');
}

/// The guide as shown: [builtIn] (placed at 10, 20, 30…) with the admin
/// site's [remote] topics laid over it. A remote topic with a built-in id
/// replaces it (keeping its place unless it sets an order), an unpublished one
/// hides it, and any other remote topic is added at its order, or last.
List<RuqyahGuideTopic> mergeGuideTopics(
  List<RuqyahGuideTopic> builtIn,
  List<RuqyahGuideTopic> remote,
) {
  // (place, arrival, topic): arrival breaks ties, as sort is not stable.
  final byId = <String, (int, int, RuqyahGuideTopic)>{
    for (final (i, t) in builtIn.indexed) t.id: ((i + 1) * 10, i, t),
  };
  var last = (builtIn.length + 1) * 10;
  var arrival = builtIn.length;
  for (final t in remote) {
    final place = t.order ?? byId[t.id]?.$1 ?? last++;
    byId[t.id] = (place, byId[t.id]?.$2 ?? arrival++, t);
  }
  final shown = [
    for (final e in byId.values)
      if (e.$3.published) e,
  ]..sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
  return [for (final e in shown) e.$3];
}

List<String> _ayahs(int surah, int from, int to) => [
  for (var n = from; n <= to; n++) '$surah:$n',
];

// Prophetic duas, by the hadith reference the catalogue files them under.
const _jibril = 'Sahih Muslim 2186';
const _healing = 'Sahih Al-Bukhari 5743';
const _pain = 'Sahih Muslim 2202';
const _evilEye = 'Sahih Al-Bukhari 3371';
const _noHarm = 'Sunan Abi Dawood 5088';
const _refuge = 'Sahih Muslim 2708';
const _sickSeven = 'Jami\' at-Tirmidhi 2083';
const _calamity = 'Sahih Al-Bukhari 6345';

final _fatihah = _ayahs(1, 1, 7);
final _quls = [
  ..._ayahs(112, 1, 4),
  ..._ayahs(113, 1, 5),
  ..._ayahs(114, 1, 6),
];
final _sihr = [..._ayahs(7, 117, 120), ..._ayahs(10, 81, 82), '20:69'];
final _jinn = [
  ..._ayahs(23, 115, 116),
  ..._ayahs(37, 1, 2),
  '37:7',
  '59:21',
  '72:1',
];

/// The guide, in the order it is shown.
final List<RuqyahGuideTopic> kDailyRuqyahGuide = [
  RuqyahGuideTopic(
    id: 'complete',
    title: 'Complete Ruqyah',
    arabicTitle: 'الرقية الشرعية',
    summary:
        'The full session: Al-Fatihah, Al-Baqarah, the verses against sihr '
        'and jinn, the evil-eye verses and the three Quls.',
    refs: [
      ..._fatihah,
      ..._ayahs(2, 1, 5),
      '2:102',
      ..._ayahs(2, 163, 164),
      '2:255',
      ..._ayahs(2, 284, 286),
      ..._sihr,
      ..._jinn,
      ..._ayahs(68, 51, 52),
      ..._quls,
      _jibril,
      _healing,
      _pain,
      _evilEye,
    ],
  ),
  RuqyahGuideTopic(
    id: 'protection',
    title: 'Daily Protection',
    arabicTitle: 'التحصين اليومي',
    summary: 'A short shield to recite every morning and evening.',
    refs: [
      ..._fatihah,
      '2:255',
      ..._ayahs(2, 285, 286),
      ..._quls,
      _noHarm,
      _refuge,
    ],
  ),
  RuqyahGuideTopic(
    id: 'evil_eye',
    title: 'Evil Eye & Envy',
    arabicTitle: 'العين والحسد',
    summary: 'Al-Qalam\'s verses on the eye, with the Mu\'awwidhat.',
    refs: [
      ..._fatihah,
      '2:255',
      ..._ayahs(68, 51, 52),
      ..._quls,
      _evilEye,
      _jibril,
    ],
  ),
  RuqyahGuideTopic(
    id: 'sihr',
    title: 'Sihr (Magic)',
    arabicTitle: 'السحر',
    summary: 'The verses of Musa and the magicians, on sihr undone.',
    refs: [
      ..._fatihah,
      '2:102',
      ..._sihr,
      ..._ayahs(113, 1, 5),
      ..._ayahs(114, 1, 6),
    ],
  ),
  RuqyahGuideTopic(
    id: 'jinn',
    title: 'Jinn & Waswas',
    arabicTitle: 'الجن والوسوسة',
    summary: 'For whispers and unease: As-Saffat, Al-Hashr and An-Nas.',
    refs: [..._fatihah, '2:255', ..._jinn, ..._ayahs(114, 1, 6), _noHarm],
  ),
  RuqyahGuideTopic(
    id: 'shifa',
    title: 'Healing Verses (Shifa)',
    arabicTitle: 'آيات الشفاء',
    summary:
        'The six verses of the Quran that speak of shifa, recited for healing.',
    refs: ['9:14', '10:57', '16:69', '17:82', '26:80', '41:44'],
  ),
  RuqyahGuideTopic(
    id: 'sakinah',
    title: 'Tranquility (Sakinah)',
    arabicTitle: 'آيات السكينة',
    summary:
        'The six verses on Allah sending down sakinah, for anxiety and unease.',
    refs: ['2:248', '9:26', '9:40', '48:4', '48:18', '48:26'],
  ),
  RuqyahGuideTopic(
    id: 'illness',
    title: 'Illness & Pain',
    arabicTitle: 'المرض والألم',
    summary: 'Al-Fatihah with the duas the Prophet ﷺ made for the sick.',
    refs: [..._fatihah, _jibril, _healing, _pain, _sickSeven],
  ),
  RuqyahGuideTopic(
    id: 'relief',
    title: 'Distress & Relief',
    arabicTitle: 'الكرب والهم',
    summary: 'For hard days: the dua of Yunus, tawakkul and relief.',
    refs: ['21:87', '9:129', '2:286', _calamity],
  ),
  RuqyahGuideTopic(
    id: 'provision',
    title: 'Provision & Ease',
    arabicTitle: 'الرزق والتيسير',
    summary:
        'Taqwa and tawakkul, ease after hardship, and istighfar that '
        'brings provision.',
    refs: [..._ayahs(65, 2, 3), ..._ayahs(94, 5, 6), ..._ayahs(71, 10, 12)],
  ),
  RuqyahGuideTopic(
    id: 'family',
    title: 'Family & Children',
    arabicTitle: 'الأسرة والذرية',
    summary:
        'The Quran\'s duas for a righteous spouse and children, from '
        'Al-Furqan and Zakariya.',
    refs: ['25:74', '3:38', '21:89'],
  ),
];
