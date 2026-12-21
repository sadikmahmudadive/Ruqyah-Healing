import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MissingPluginException;
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../models/recitation.dart';

/// Plays a [RecitationContent] one ayah at a time and exposes which ayah is
/// being recited, so subtitles are always in sync with the audio.
///
/// Discrete state (current ayah, playing, loading, error) notifies listeners.
/// The playhead lives in [position] instead, so the whole screen is not
/// rebuilt on every audio tick.
class RecitationPlayerController extends ChangeNotifier {
  /// With no [player] the controller makes, and later disposes, its own.
  /// A supplied player is shared (just_audio_background allows only one) and
  /// stays with its owner.
  ///
  /// [localPath] maps an audio address to a saved copy on the phone (or null),
  /// so downloaded recitations play offline.
  RecitationPlayerController(
    this.content, {
    AudioPlayer? player,
    this.localPath,
  }) : _player = player ?? AudioPlayer(),
       _ownsPlayer = player == null,
       _durations = List<Duration?>.filled(content.ayahs.length, null) {
    for (var i = 0; i < content.ayahs.length; i++) {
      final parts = content.ayahs[i].audioParts;
      _firstSource.add(_sources.length);
      if (parts.isEmpty) {
        _sources.add((ayah: i, offset: Duration.zero));
        continue;
      }
      var offset = Duration.zero;
      for (final p in parts) {
        _sources.add((ayah: i, offset: offset));
        offset += p.length;
      }
      _durations[i] = offset;
    }
  }

  final RecitationContent content;
  final Future<String?> Function(String url)? localPath;

  /// 45 s of silence; read-along pauses are clipped from it (all under 45 s,
  /// see Ayah.readAlongTime).
  static const _silenceAsset = 'assets/audio/silence_45s.mp3';
  final AudioPlayer _player;
  final bool _ownsPlayer;

  /// What the engine plays, in order: one source per ayah, or one per part
  /// for an ayah cut into [Ayah.audioParts]. [offset] is where the source
  /// begins inside its ayah. Everything public counts ayahs, not sources.
  final List<({int ayah, Duration offset})> _sources = [];

  /// The first source of each ayah.
  final List<int> _firstSource = [];

  /// The source the engine is on.
  int _source = 0;

  /// The source a seek of ours is moving to (see [_skippedFromOutside]).
  int? _seekSource;

  /// The engine's latest event, to work out how far into a source it was.
  PlaybackEvent? _lastEvent;

  /// Length of each ayah, filled in as the player learns them.
  final List<Duration?> _durations;

  /// Playhead inside the current ayah.
  final ValueNotifier<Duration> position = ValueNotifier(Duration.zero);

  final List<StreamSubscription<dynamic>> _subs = [];
  Timer? _listenTimer;

  int _index = 0;
  bool _playing = false;
  bool _loading = true;
  bool _loaded = false;
  bool _looping = false;
  bool _completing = false;
  bool _disposed = false;
  double _speed = 1.0;
  int _listenedSeconds = 0;
  String? _error;

  /// How many times each ayah is recited before moving on (see
  /// [repeatChoices]), and how many times the current one has finished.
  int _repeatEach = 1;
  int _repeatsDone = 0;

  /// The ayah a seek of ours is moving to, so the index change it causes is
  /// not taken for the engine moving on by itself.
  int? _jumpTarget;

  /// True from a repeat's seek back until it lands; events still showing the
  /// next ayah in the meantime are stale.
  bool _returning = false;

  /// Off, ×3 and ×7: the counts ruqyah is commonly recited in.
  static const List<int> repeatChoices = [1, 3, 7];

  int get repeatEach => _repeatEach;
  int get repeatsDone => _repeatsDone;

  /// Whether the current ayah is to be recited again before moving on.
  bool get _repeatsLeft =>
      !currentAyah.hasOwnRepeats && _repeatsDone + 1 < _repeatEach;

  void setRepeatEach(int times) {
    _repeatEach = times < 1 ? 1 : times;
    _repeatsDone = 0;
    _notify();
  }

  int get index => _index;
  Ayah get currentAyah => content.ayahs[_index];
  bool get playing => _playing;
  bool get loading => _loading;
  bool get looping => _looping;
  double get speed => _speed;
  String? get error => _error;

  /// Seconds actually played (real time), for the listening log.
  int get listenedSeconds => _listenedSeconds;

  /// Where we are across the whole recitation, 0..1.
  double get overallProgress {
    final n = content.ayahs.length;
    if (n == 0) return 0;
    final d = _durations[_index];
    final frac = (d == null || d == Duration.zero)
        ? 0.0
        : (position.value.inMilliseconds / d.inMilliseconds).clamp(0.0, 1.0);
    return (_index + frac) / n;
  }

  /// Time played so far across all ayahs before this one plus the playhead.
  Duration get elapsed {
    var total = position.value;
    for (var i = 0; i < _index; i++) {
      total += _durations[i] ?? Duration.zero;
    }
    return total;
  }

  /// Known ayah lengths plus an average-based guess for the ones not yet
  /// loaded.
  Duration get estimatedTotal {
    final known = _durations.whereType<Duration>().toList();
    if (known.isEmpty) return Duration.zero;
    final sum = known.fold(Duration.zero, (a, b) => a + b);
    final avg = sum.inMilliseconds / known.length;
    final unknown = _durations.length - known.length;
    return sum + Duration(milliseconds: (avg * unknown).round());
  }

  /// Loads the audio. [autoplay] false leaves it paused at the start.
  ///
  /// [after] delays loading until a previous player has finished shutting
  /// down (the background audio plugin supports only one at a time).
  Future<void> init({bool autoplay = true, Future<void>? after}) async {
    if (_disposed) return;
    if (after != null) await after;
    if (_disposed) return;
    _bindOnce();
    _error = null;
    _loading = true;
    _notify();

    try {
      // Look for saved copies of every ayah at once, so a long recitation
      // does not wait on them one by one.
      final saved = await Future.wait(
        content.ayahs.map((a) async {
          if (!a.hasAudio) return null;
          try {
            return await localPath?.call(a.playbackUrl);
          } catch (_) {
            return null;
          }
        }),
      );
      final sources = <AudioSource>[];
      for (var i = 0; i < content.ayahs.length; i++) {
        final a = content.ayahs[i];
        // Shown in the playback notification and on the lock screen.
        final tag = MediaItem(
          id: a.audioUrl.isNotEmpty ? a.audioUrl : '${content.id}_${a.ref}',
          title: a.isDua ? a.surahName : '${a.surahName} ${a.ref}',
          album: content.title,
          artist: a.isDua ? 'Prophetic Dua' : content.reciter,
        );
        // A dua with no recording gets a quiet pause long enough to read
        // it, so the playlist (and repeat, skip, autoplay) still moves on.
        // It is clipped from a bundled silent file rather than made with
        // SilenceAudioSource, whose message to the player drops the tag
        // that just_audio_background requires on every item.
        if (!a.hasAudio) {
          sources.add(
            ClippingAudioSource(
              child: AudioSource.asset(_silenceAsset),
              end: a.readAlongTime,
              tag: tag,
            ),
          );
          continue;
        }
        // A saved copy plays with no connection.
        final path = saved[i];
        final source = path != null
            ? AudioSource.file(path, tag: tag)
            : AudioSource.uri(Uri.parse(a.playbackUrl), tag: tag);
        if (a.audioParts.isNotEmpty) {
          for (final (n, part) in a.audioParts.indexed) {
            final partTag = n == 0 ? tag : tag.copyWith(id: '${tag.id}#$n');
            sources.add(
              ClippingAudioSource(
                child: path != null
                    ? AudioSource.file(path, tag: partTag)
                    : AudioSource.uri(Uri.parse(a.playbackUrl), tag: partTag),
                start: part.start,
                end: part.end,
                tag: partTag,
              ),
            );
          }
          continue;
        }
        sources.add(
          a.audioStart > Duration.zero
              ? ClippingAudioSource(
                  child: source,
                  start: a.audioStart,
                  tag: tag,
                )
              : source,
        );
      }
      await _player.setAudioSources(sources);
      _loaded = true;
      // play() completes only when playback stops, so don't await it.
      if (autoplay) unawaited(_player.play());
    } on PlayerInterruptedException {
      // A newer load superseded this one; nothing to report.
    } on MissingPluginException catch (e) {
      // Only happens in dev: the native plugin isn't in the installed build
      // (e.g. hot reload after adding the package).
      debugPrint('Recitation audio plugin missing: $e');
      _loading = false;
      _error =
          'The audio engine is not part of this build. Stop the app and run '
          'it again (hot reload cannot add it).';
      _notify();
    } catch (e) {
      debugPrint('Recitation audio failed to load: $e');
      _loading = false;
      _error = "Couldn't load the recitation audio. Check your connection.";
      _notify();
    }
  }

  void _bindOnce() {
    if (_subs.isNotEmpty) return;

    _subs.add(
      _player.playerStateStream.listen((s) {
        _playing = s.playing;
        _loading =
            s.processingState == ProcessingState.loading ||
            s.processingState == ProcessingState.buffering;
        if (s.processingState == ProcessingState.completed) _onCompleted();
        _notify();
      }),
    );

    // One event carries both the index and its duration, so a duration is
    // never filed under the wrong ayah when the index changes.
    _subs.add(
      _player.playbackEventStream.listen(
        (e) {
          final source = e.currentIndex;
          if (source == null || source < 0 || source >= _sources.length) {
            return;
          }
          final i = _sources[source].ayah;
          final skipTo = _skippedFromOutside(source);
          _lastEvent = e;
          if (skipTo != null) {
            _source = source;
            // Not from inside the player's own event (as for repeats below).
            scheduleMicrotask(
              () => unawaited(
                _jump(Duration.zero, skipTo).catchError((Object _) {}),
              ),
            );
            return;
          }
          var changed = false;
          if (i != _index && _returning) return;
          if (i != _index) {
            final jumped = i == _jumpTarget;
            _jumpTarget = null;
            // The engine moved on by itself, but this ayah still has
            // repeats to go: send it back to the ayah's start.
            if (!jumped && i == _index + 1 && _repeatsLeft) {
              _repeatsDone++;
              final back = _index;
              _returning = true;
              // Not from inside the player's own event: it would fire
              // another event while this one is still being delivered.
              scheduleMicrotask(
                () => unawaited(
                  _seek(Duration.zero, back)
                      .catchError((Object _) {})
                      .whenComplete(() => _returning = false),
                ),
              );
              _notify();
              return;
            }
            _repeatsDone = 0;
            _index = i;
            position.value = Duration.zero;
            changed = true;
          }
          if (source != _source) {
            _source = source;
            // The position stream stays quiet when both parts read zero.
            position.value = _sources[source].offset + e.updatePosition;
          }
          final d = e.duration;
          // The parts of a cut ayah have set lengths, already added up.
          if (d != null &&
              content.ayahs[i].audioParts.isEmpty &&
              _durations[i] != d) {
            _durations[i] = d;
            changed = true;
          }
          if (changed) _notify();
        },
        onError: (Object _, StackTrace _) {
          _loading = false;
          _error = 'Audio interrupted. Check your connection and try again.';
          _notify();
        },
      ),
    );

    _subs.add(
      _player.positionStream.listen(
        (p) => position.value = _sources[_source].offset + p,
      ),
    );

    _listenTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_player.playing && _player.processingState == ProcessingState.ready) {
        _listenedSeconds++;
      }
    });
  }

  Future<void> _onCompleted() async {
    if (_completing) return;
    _completing = true;
    try {
      if (_repeatsLeft) {
        _repeatsDone++;
        await _seek(Duration.zero, _index);
        unawaited(_player.play());
        _notify();
        return;
      }
      await _jump(Duration.zero, 0);
      if (_looping) {
        unawaited(_player.play());
      } else {
        await _player.pause();
      }
    } finally {
      _completing = false;
    }
  }

  Future<void> togglePlayPause() async {
    if (!_loaded) {
      await init(); // retry after a failed load
      return;
    }
    if (_player.playing) {
      await _player.pause();
    } else {
      unawaited(_player.play());
    }
  }

  /// A seek the user asked for: the target ayah starts its repeat count
  /// afresh, and the index change is not mistaken for the engine moving on.
  Future<void> _jump(Duration position, int i) async {
    _repeatsDone = 0;
    if (i != _index) _jumpTarget = i;
    await _seek(position, i);
  }

  /// The lock screen's next and previous move the engine one source at a
  /// time, which would step through the parts of a cut ayah. Returns the ayah
  /// to go to instead, or null when [source] is where the engine should be.
  int? _skippedFromOutside(int source) {
    if (source == _source) return null;
    final ours = source == _seekSource;
    _seekSource = null;
    if (ours) return null;
    final to = _sources[source].ayah;
    // The engine never goes back by itself: this is "previous".
    if (source < _source) return source == _firstSource[to] ? null : to;
    final from = _sources[_source];
    final last = _lastEvent;
    if (to != from.ayah || to + 1 >= content.ayahs.length || last == null) {
      return null;
    }
    // On to the next part: by itself at the end of this one, or "next" when
    // well short of it.
    final ran = _player.playing
        ? DateTime.now().difference(last.updateTime) * _speed
        : Duration.zero;
    final part =
        content.ayahs[to].audioParts[_source - _firstSource[to]];
    final left = part.length - last.updatePosition - ran;
    return left > const Duration(milliseconds: 1500) ? to + 1 : null;
  }

  /// Seeks to [position] inside ayah [i], in whichever of its parts holds it.
  Future<void> _seek(Duration position, int i) {
    var s = _firstSource[i];
    while (s + 1 < _sources.length &&
        _sources[s + 1].ayah == i &&
        _sources[s + 1].offset <= position) {
      s++;
    }
    if (s != _source) _seekSource = s;
    return _player.seek(position - _sources[s].offset, index: s);
  }

  Future<void> playAyah(int i) async {
    if (!_loaded || i < 0 || i >= content.ayahs.length) return;
    await _jump(Duration.zero, i);
    if (!_player.playing) unawaited(_player.play());
  }

  /// Jumps to [fraction] (0..1) of the whole recitation. Lands inside the
  /// ayah when its length is known, otherwise at the start of that ayah.
  Future<void> seekToOverall(double fraction) async {
    if (!_loaded) return;
    final n = content.ayahs.length;
    final scaled = fraction.clamp(0.0, 1.0) * n;
    final i = scaled.floor().clamp(0, n - 1);
    final within = scaled - i; // 0..1 inside ayah i
    final d = _durations[i];
    final target = (d == null || within <= 0)
        ? Duration.zero
        : Duration(milliseconds: (d.inMilliseconds * within).round());
    await _jump(target, i);
  }

  Future<void> nextAyah() => playAyah(_index + 1);

  /// Restarts the current ayah if it has played for a few seconds, otherwise
  /// goes back one ayah.
  Future<void> previousAyah() {
    if (position.value > const Duration(seconds: 3) || _index == 0) {
      return _loaded ? _jump(Duration.zero, _index) : Future.value();
    }
    return playAyah(_index - 1);
  }

  /// Moves the playhead by [by] across the whole recitation, so a 10 second
  /// skip carries over into the next (or previous) ayah instead of stopping at
  /// this ayah's edge, which is only a few seconds away in short ayahs.
  Future<void> skip(Duration by) async {
    if (!_loaded) return;
    final n = content.ayahs.length;
    final known = _durations.whereType<Duration>().toList();

    // No lengths yet: all we can do is move inside this ayah.
    if (known.isEmpty) {
      final t = _player.position + by;
      await _player.seek(t < Duration.zero ? Duration.zero : t);
      return;
    }

    final avg = Duration(
      milliseconds:
          (known.fold(0, (a, d) => a + d.inMilliseconds) / known.length)
              .round(),
    );
    final target = elapsed + by;
    if (target <= Duration.zero) {
      await _jump(Duration.zero, 0);
      return;
    }

    var start = Duration.zero;
    for (var i = 0; i < n; i++) {
      final len = _durations[i] ?? avg;
      final isLast = i == n - 1;
      if (target < start + len || isLast) {
        var within = target - start;
        final cap = _durations[i];
        // Never land past the end of the last ayah, or the recitation would
        // wrap round to the start.
        if (cap != null && within >= cap) {
          within = cap - const Duration(milliseconds: 300);
        }
        if (within < Duration.zero || (cap == null && i != _index)) {
          within = Duration.zero;
        }
        await _jump(within, i);
        return;
      }
      start += len;
    }
  }

  Future<void> setSpeed(double value) async {
    _speed = value;
    _notify();
    if (_loaded) await _player.setSpeed(value);
  }

  void toggleLooping() {
    _looping = !_looping;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _listenTimer?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    if (_ownsPlayer) {
      // Not awaited (dispose() can't be async); a failure while tearing down
      // the native player must not surface as an unhandled error.
      unawaited(_player.dispose().catchError((Object _) {}));
    }
    position.dispose();
    super.dispose();
  }
}
