/// A stretch of a recording, from [start] to [end].
class AudioPart {
  final Duration start;
  final Duration end;

  const AudioPart(this.start, this.end);

  Duration get length => end - start;
}

/// One ayah or prophetic dua with its subtitle text and the audio that recites it.
class Ayah {
  final int surah;
  final int number;
  final String surahName;
  final String arabic;
  final String transliteration;
  final String meaning;
  final String? customAudioUrl;
  final String? reference;

  /// Where the words shown begin in the recording, when it opens with
  /// something else (a title, the narrator). The player starts here.
  final Duration audioStart;

  /// The only stretches of the recording to play, in order, when other speech
  /// falls between the words shown. Empty plays it all from [audioStart].
  final List<AudioPart> audioParts;

  const Ayah({
    required this.surah,
    required this.number,
    required this.surahName,
    required this.arabic,
    required this.transliteration,
    required this.meaning,
    this.customAudioUrl,
    this.reference,
    this.audioStart = Duration.zero,
    this.audioParts = const [],
  });

  /// True if this item is a Prophetic Dua (from Sunnah) rather than a Quranic ayah.
  bool get isDua => surah <= 0;

  /// e.g. "2:255" or "Dua 1"
  String get ref => surah > 0 ? '$surah:$number' : (reference ?? 'Dua $number');

  /// e.g. "AL-BAQARAH (2:255)" or "PROPHETIC DUA"
  String get citation =>
      surah > 0 ? '${surahName.toUpperCase()} ($ref)' : surahName.toUpperCase();

  /// Sheikh Mishary Al-Afasy, one MP3 per ayah (everyayah.com file naming:
  /// 3-digit surah + 3-digit ayah), or custom hosted audio url for Duas.
  String get audioUrl =>
      customAudioUrl ??
      (surah > 0
          ? 'https://everyayah.com/data/Alafasy_128kbps/'
                '${surah.toString().padLeft(3, '0')}${number.toString().padLeft(3, '0')}.mp3'
          : '');

  /// Whether there is a recording to play. A dua without one is read along
  /// instead (see [readAlongTime]).
  bool get hasAudio => audioUrl.isNotEmpty;

  /// What the player loads: [audioUrl], or empty when there is no recording
  /// (never another recording in its place).
  String get playbackUrl => audioUrl;

  /// Whether the recording is already played with its repeats (a part is
  /// listed more than once), so "repeat each verse" leaves it alone.
  bool get hasOwnRepeats =>
      {for (final p in audioParts) p.start}.length < audioParts.length;

  /// How long the player pauses on an item with no recording, so it stays
  /// highlighted while it is recited: about 0.7s a word, 5 to 40 seconds.
  Duration get readAlongTime {
    final text = transliteration.trim().isNotEmpty ? transliteration : meaning;
    final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    final seconds = (words * 0.7).round().clamp(5, 40);
    return Duration(seconds: seconds);
  }

  factory Ayah.fromJson(Map<String, dynamic> json) {
    return Ayah(
      surah: json['surah'] as int? ?? 0,
      number: json['number'] as int? ?? 0,
      surahName: json['surahName'] as String? ?? '',
      arabic: json['arabic'] as String? ?? '',
      transliteration: json['transliteration'] as String? ?? '',
      meaning: json['meaning'] as String? ?? '',
      customAudioUrl: json['customAudioUrl'] as String?,
      reference: json['reference'] as String?,
      audioStart: Duration(milliseconds: json['audioStartMs'] as int? ?? 0),
      audioParts: [
        for (final p in json['audioPartsMs'] as List? ?? const [])
          AudioPart(
            Duration(milliseconds: (p as List)[0] as int),
            Duration(milliseconds: p[1] as int),
          ),
      ],
    );
  }

  Map<String, dynamic> toJson() => {
    'surah': surah,
    'number': number,
    'surahName': surahName,
    'arabic': arabic,
    'transliteration': transliteration,
    'meaning': meaning,
    if (customAudioUrl != null) 'customAudioUrl': customAudioUrl,
    if (reference != null) 'reference': reference,
    if (audioStart > Duration.zero) 'audioStartMs': audioStart.inMilliseconds,
    if (audioParts.isNotEmpty)
      'audioPartsMs': [
        for (final p in audioParts)
          [p.start.inMilliseconds, p.end.inMilliseconds],
      ],
  };
}

/// A playable recitation: an ordered list of ayahs and/or prophetic duas.
class RecitationContent {
  final String id;
  final String title;
  final String arabicTitle;
  final String subtitle;
  final String category;
  final String reciter;
  final List<Ayah> ayahs;

  const RecitationContent({
    required this.id,
    required this.title,
    this.arabicTitle = '',
    this.subtitle = '',
    this.category = 'Ruqyah',
    this.reciter = 'Sheikh Mishary Al-Afasy',
    required this.ayahs,
  });

  factory RecitationContent.fromJson(Map<String, dynamic> json) {
    return RecitationContent(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      arabicTitle: json['arabicTitle'] as String? ?? '',
      subtitle: json['subtitle'] as String? ?? '',
      category: json['category'] as String? ?? 'Ruqyah',
      reciter: json['reciter'] as String? ?? 'Sheikh Mishary Al-Afasy',
      ayahs: (json['ayahs'] as List<dynamic>? ?? [])
          .map((e) => Ayah.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'arabicTitle': arabicTitle,
    'subtitle': subtitle,
    'category': category,
    'reciter': reciter,
    'ayahs': ayahs.map((e) => e.toJson()).toList(),
  };
}
