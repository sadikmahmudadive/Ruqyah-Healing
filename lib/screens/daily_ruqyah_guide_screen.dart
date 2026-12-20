import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../data/daily_ruqyah_guide.dart';
import '../models/recitation.dart';
import '../services/ruqyah_api_service.dart';
import '../services/ruqyah_topic_source.dart';
import '../services/verse_bookmarks.dart';
import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/app_toast.dart';
import 'full_audio_player_screen.dart';

/// The Daily Ruqyah Guide: ruqyah verses and duas grouped by topic. A topic
/// opens in the recitation reader (Arabic, transliteration, meaning, audio).
/// Topics whose verses the app doesn't hold are fetched on first open.
class DailyRuqyahGuideScreen extends StatefulWidget {
  /// For fetching verses; the default makes its own.
  final http.Client? client;

  const DailyRuqyahGuideScreen({super.key, this.client});

  @override
  State<DailyRuqyahGuideScreen> createState() => _DailyRuqyahGuideScreenState();
}

class _DailyRuqyahGuideScreenState extends State<DailyRuqyahGuideScreen> {
  /// The topic whose verses are being fetched, if any.
  String? _loadingId;

  /// Verses bookmarked in the reader, shown as their own topic when any.
  List<String> _bookmarks = const [];

  /// The guide's topics: built in, merged with the admin site's.
  List<RuqyahGuideTopic> _topics = kDailyRuqyahGuide;
  StreamSubscription<List<RuqyahGuideTopic>>? _topicsSub;

  @override
  void initState() {
    super.initState();
    _loadBookmarks();
    _topicsSub = RuqyahTopicSource.instance.topics().listen(
      (topics) => setState(() => _topics = topics),
    );
  }

  @override
  void dispose() {
    _topicsSub?.cancel();
    super.dispose();
  }

  Future<void> _loadBookmarks() async {
    final refs = await VerseBookmarks.load();
    if (mounted) setState(() => _bookmarks = refs);
  }

  /// The bookmarks as a topic. Its id follows the refs, so the player never
  /// reuses an older list it still has loaded.
  RuqyahGuideTopic get _bookmarksTopic => RuqyahGuideTopic(
    id: 'bookmarks_${Object.hashAll(_bookmarks)}',
    title: 'Bookmarked verses',
    arabicTitle: 'المحفوظة',
    summary: 'The verses you bookmarked in the reader.',
    refs: _bookmarks,
  );

  Future<void> _open(RuqyahGuideTopic topic) async {
    if (_loadingId != null) return;
    HapticFeedback.selectionClick();
    setState(() => _loadingId = topic.id);
    final RecitationContent content;
    try {
      content = await topic.load(client: widget.client);
    } on MissingVersesException {
      if (!mounted) return;
      setState(() => _loadingId = null);
      AppToast.show(
        context,
        title: 'Verses not downloaded yet',
        message:
            'Please connect to the internet once to load ${topic.title}. '
            'After that it works offline.',
        type: ToastType.error,
      );
      return;
    }
    if (!mounted) return;
    setState(() => _loadingId = null);
    await Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (_, _, _) => FullAudioPlayerScreen(
          title: content.title.toUpperCase(),
          verses: content.subtitle,
          trackId: content.id,
          customContent: content,
          // A reader first: the user starts the audio when they are ready.
          autoplay: false,
        ),
        transitionsBuilder: (context, animation, _, child) => FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeInOut),
          child: child,
        ),
        transitionDuration: const Duration(milliseconds: 350),
      ),
    );
    // Bookmarks may have changed in the reader.
    await _loadBookmarks();
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      appBar: AppBar(elevation: 0, title: const Text('Daily Ruqyah Guide')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          const _HowToCard(),
          if (_bookmarks.isNotEmpty) ...[
            const SizedBox(height: 12),
            _TopicCard(
              icon: Icons.bookmark_rounded,
              topic: _bookmarksTopic,
              loading: _loadingId == _bookmarksTopic.id,
              onTap: () => _open(_bookmarksTopic),
            ),
          ],
          const SizedBox(height: 18),
          Text(
            'Topics',
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          for (final (i, topic) in _topics.indexed) ...[
            _TopicCard(
              label: '${i + 1}',
              topic: topic,
              loading: _loadingId == topic.id,
              onTap: () => _open(topic),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _HowToCard extends StatelessWidget {
  const _HowToCard();

  static const _steps = [
    'Sit somewhere calm, with wudu if you can.',
    'Pick a topic and read along, or play the recitation.',
    'Read with presence of heart and trust in Allah, who alone heals.',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'How to use',
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          for (final (i, step) in _steps.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${i + 1}.',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: context.greenInk,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      step,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        height: 1.4,
                        color: context.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _TopicCard extends StatelessWidget {
  /// What the badge shows: [icon] if given, else [label].
  final String? label;
  final IconData? icon;
  final RuqyahGuideTopic topic;
  final bool loading;
  final VoidCallback onTap;

  const _TopicCard({
    this.label,
    this.icon,
    required this.topic,
    required this.loading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final count = topic.countLabel;
    return Material(
      color: context.cardBg,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: context.cardBorder),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: context.containerBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: icon != null
                    ? Icon(icon, color: context.greenInk, size: 22)
                    : Text(
                        label ?? '',
                        style: TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: context.greenInk,
                        ),
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 2,
                      children: [
                        Text(
                          topic.title,
                          style: TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: context.textPrimary,
                          ),
                        ),
                        Text(
                          topic.arabicTitle,
                          textDirection: TextDirection.rtl,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: context.greenInk,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      topic.summary,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12.5,
                        height: 1.35,
                        color: context.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      count,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: context.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 24,
                height: 24,
                child: loading
                    ? Padding(
                        padding: const EdgeInsets.all(3),
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: context.greenInk,
                          semanticsLabel: 'Loading verses',
                        ),
                      )
                    : Icon(
                        Icons.chevron_right_rounded,
                        color: context.textMuted,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
