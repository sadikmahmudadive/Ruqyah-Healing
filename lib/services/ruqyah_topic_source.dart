import 'package:flutter/foundation.dart';

import '../data/daily_ruqyah_guide.dart';
import 'firebase_service.dart';

/// Where the Daily Ruqyah Guide gets its topics: the built-in guide, with the
/// admin site's topics (Firestore `ruqyah_topics`) merged over it.
///
/// Always starts with the built-in guide, so the screen is never empty or
/// waiting. If Firestore cannot be reached, errors or is not set up (widget
/// tests), the last guide shown stays.
class RuqyahTopicSource {
  RuqyahTopicSource({Stream<List<RuqyahGuideTopic>> Function()? remote})
    : _remote = remote ?? FirebaseService.getRuqyahTopicsStream;

  static RuqyahTopicSource instance = RuqyahTopicSource();

  final Stream<List<RuqyahGuideTopic>> Function() _remote;

  Stream<List<RuqyahGuideTopic>> topics() async* {
    yield kDailyRuqyahGuide;
    try {
      await for (final remote in _remote()) {
        yield mergeGuideTopics(kDailyRuqyahGuide, remote);
      }
    } catch (e) {
      debugPrint('RuqyahTopicSource: keeping the guide shown: $e');
    }
  }
}
