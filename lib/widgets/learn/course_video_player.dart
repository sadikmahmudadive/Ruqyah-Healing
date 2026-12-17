import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../../localization/app_localizations.dart';
import '../../theme/app_theme.dart';
import '../animations/press.dart';
import 'preview_limiter.dart';
import 'unlock_card.dart';

/// Network video player for lessons and course previews, with the usual video
/// app controls: play, 10 second skips (buttons or double tap), a seek bar
/// showing what has buffered, mute, playback speed and full screen. The
/// controls hide while playing and come back on a tap.
///
/// * Unlocked: plays everything, with a seek bar, and calls [onEnded] once
///   when the video reaches its end.
/// * Locked: plays at most the preview limit, then pauses at the limit and
///   covers the video with an [UnlockCard]. Seeking is clamped to the limit
///   and pressing play past it cannot run on.
///
/// An empty [url] or a load failure shows an inline message with Retry. The
/// controller is released when the widget leaves the tree.
class CourseVideoPlayer extends StatefulWidget {
  const CourseVideoPlayer({
    super.key,
    required this.url,
    this.locked = false,
    this.priceLabel,
    this.onUnlock,
    this.onEnded,
    this.title,
    this.autoPlay = false,
  });

  final String url;
  final bool locked;

  /// Start playing as soon as the video has loaded. A locked player still
  /// stops at the preview limit and shows the Unlock card.
  final bool autoPlay;
  final String? priceLabel;
  final VoidCallback? onUnlock;
  final VoidCallback? onEnded;
  final String? title;

  // English text of the messages below; on screen they come from the
  // localization keys video_unavailable, video_load_failed and retry.
  static const String noVideoMessage =
      'No video is available for this lesson yet.';
  static const String loadFailedMessage =
      'This video could not be loaded. Check your connection and try again.';
  static const String retryLabel = 'Retry';

  @override
  State<CourseVideoPlayer> createState() => _CourseVideoPlayerState();
}

class _CourseVideoPlayerState extends State<CourseVideoPlayer>
    with AutomaticKeepAliveClientMixin {
  static const _skip = Duration(seconds: 10);
  static const _hideAfter = Duration(seconds: 3);
  static const _speeds = [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

  /// Puts the player over the whole screen while in full screen.
  final OverlayPortalController _portal = OverlayPortalController();
  bool _fullscreen = false;

  bool _controlsVisible = true;
  Timer? _hideTimer;
  bool _wasPlaying = false;

  /// -1 or 1 just after a double tap skipped back or forward.
  int _flash = 0;
  Timer? _flashTimer;
  double _tapX = 0;

  /// A scrolled away list must not dispose a player that fills the screen.
  @override
  bool get wantKeepAlive => _fullscreen;

  final PreviewLimiter _limiter = PreviewLimiter();

  VideoPlayerController? _controller;
  int _loadId = 0;
  bool _ready = false;
  bool _failed = false;
  bool _emptyUrl = false;
  bool _showCard = false;
  bool _endedFired = false;
  bool _holding = false;
  double? _dragMs;

  @override
  void initState() {
    super.initState();
    _begin();
  }

  @override
  void didUpdateWidget(CourseVideoPlayer old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) {
      _begin();
    } else if (old.locked != widget.locked) {
      // Unlocking lifts the limit; locking again re-arms it from the current
      // position on the next tick.
      _limiter.reset();
      _showCard = false;
      _endedFired = false;
    }
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _flashTimer?.cancel();
    if (_fullscreen) _restoreSystemUi();
    _loadId++;
    _release();
    super.dispose();
  }

  /// Drops the current controller (listener first) and disposes it.
  void _release() {
    final c = _controller;
    _controller = null;
    if (c == null) return;
    c.removeListener(_onTick);
    c.dispose().catchError((Object _) {});
  }

  /// Resets state and starts loading [CourseVideoPlayer.url]. Does not call
  /// setState; callers either are in initState/didUpdateWidget or wrap it.
  void _begin() {
    final id = ++_loadId;
    _release();
    _ready = false;
    _failed = false;
    _emptyUrl = false;
    _showCard = false;
    _endedFired = false;
    _holding = false;
    _dragMs = null;
    _controlsVisible = true;
    _wasPlaying = false;
    _flash = 0;
    _hideTimer?.cancel();
    _limiter.reset();

    final raw = widget.url.trim();
    final uri = raw.isEmpty ? null : Uri.tryParse(raw);
    if (uri == null) {
      _failed = true;
      _emptyUrl = raw.isEmpty;
      return;
    }
    final c = VideoPlayerController.networkUrl(uri);
    _controller = c;
    _connect(c, id);
  }

  Future<void> _connect(VideoPlayerController c, int id) async {
    try {
      await c.initialize();
    } catch (_) {
      if (id != _loadId || !mounted) return;
      _release();
      setState(() => _failed = true);
      return;
    }
    // Superseded or disposed while loading: the new owner already released c.
    if (id != _loadId || !mounted) return;
    c.addListener(_onTick);
    setState(() => _ready = true);
    // Same path as the play button, so a locked preview keeps its limit.
    if (widget.autoPlay) await _togglePlay();
  }

  void _retry() => setState(_begin);

  void _fail() {
    _setFullscreen(false);
    _release();
    if (mounted) setState(() => _failed = true);
  }

  void _onTick() {
    final c = _controller;
    if (c == null || !mounted) return;
    final v = c.value;
    if (v.hasError) {
      _fail();
      return;
    }
    if (v.isPlaying != _wasPlaying) {
      _wasPlaying = v.isPlaying;
      // Playing: hide the controls shortly. Stopped: keep them up.
      v.isPlaying ? _scheduleHide() : _showControls();
    }
    if (widget.locked) {
      _enforceLimit(c, v);
    } else {
      _watchForEnd(v);
    }
  }

  void _enforceLimit(VideoPlayerController c, VideoPlayerValue v) {
    if (_limiter.reached) {
      // Anything that restarts playback, or lets the position drift past the
      // limit, is pulled straight back.
      if (v.isPlaying || v.position > _limiter.limit) _holdAtLimit(c);
      return;
    }
    // A video shorter than the limit counts as fully previewed once it ends.
    final finishedShort = v.isCompleted && v.duration > Duration.zero;
    final position = finishedShort ? _limiter.limit : v.position;
    if (_limiter.onPosition(position)) {
      _holdAtLimit(c);
      setState(() => _showCard = true);
    }
  }

  Future<void> _holdAtLimit(VideoPlayerController c) async {
    if (_holding) return;
    _holding = true;
    try {
      await c.pause();
      await c.seekTo(_limiter.limit);
    } finally {
      _holding = false;
    }
  }

  void _watchForEnd(VideoPlayerValue v) {
    final ended = v.duration > Duration.zero && v.isCompleted;
    if (ended && !_endedFired) {
      _endedFired = true;
      widget.onEnded?.call();
    } else if (!ended) {
      _endedFired = false;
    }
  }

  Future<void> _togglePlay() async {
    final c = _controller;
    if (c == null || !_ready) return;
    if (c.value.isPlaying) {
      await c.pause();
    } else if (!(widget.locked && _limiter.reached)) {
      await c.play();
    }
  }

  Future<void> _seek(Duration target) async {
    final c = _controller;
    if (c == null || !_ready) return;
    final clamped = widget.locked ? _limiter.clampSeek(target) : target;
    await c.seekTo(clamped);
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(_hideAfter, () {
      if (mounted) setState(() => _controlsVisible = false);
    });
  }

  /// Shows the controls, restarting the countdown to hide them if playing.
  void _showControls() {
    _hideTimer?.cancel();
    if (!_controlsVisible) setState(() => _controlsVisible = true);
    if (_controller?.value.isPlaying ?? false) _scheduleHide();
  }

  void _toggleControls() {
    final playing = _controller?.value.isPlaying ?? false;
    if (_controlsVisible && playing) {
      _hideTimer?.cancel();
      setState(() => _controlsVisible = false);
    } else {
      _showControls();
    }
  }

  /// Jumps 10 seconds back (-1) or forward (1), within the video.
  Future<void> _skipBy(int direction) async {
    final c = _controller;
    if (c == null || !_ready) return;
    var target = c.value.position + _skip * direction;
    if (target < Duration.zero) target = Duration.zero;
    if (target > c.value.duration) target = c.value.duration;
    await _seek(target);
  }

  void _doubleTap(double width) {
    final direction = _tapX < width / 2 ? -1 : 1;
    HapticFeedback.selectionClick();
    _skipBy(direction);
    _flashTimer?.cancel();
    setState(() => _flash = direction);
    _flashTimer = Timer(const Duration(milliseconds: 600), () {
      if (mounted) setState(() => _flash = 0);
    });
  }

  Future<void> _toggleMute() async {
    final c = _controller;
    if (c == null) return;
    _showControls();
    await c.setVolume(c.value.volume > 0 ? 0 : 1);
  }

  Future<void> _pickSpeed() async {
    final c = _controller;
    if (c == null) return;
    _showControls();
    final picked = await showModalBottomSheet<double>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) =>
          _SpeedSheet(speeds: _speeds, current: c.value.playbackSpeed),
    );
    if (picked == null || !mounted || _controller != c) return;
    await c.setPlaybackSpeed(picked);
  }

  void _restoreSystemUi() {
    SystemChrome.setPreferredOrientations(const []);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  void _setFullscreen(bool on) {
    if (_fullscreen == on || !mounted) return;
    setState(() => _fullscreen = on);
    updateKeepAlive();
    if (on) {
      _portal.show();
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      // A landscape video turns the screen; a portrait one stays upright.
      if ((_controller?.value.aspectRatio ?? 1) >= 1) {
        SystemChrome.setPreferredOrientations(const [
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
      }
    } else {
      _portal.hide();
      _restoreSystemUi();
    }
  }

  /// Restarts the preview from the beginning.
  Future<void> _replay() async {
    final c = _controller;
    if (c == null || !_ready) return;
    // Seek first: resetting the limiter while still parked at the limit would
    // make it fire again on the next tick.
    await c.seekTo(Duration.zero);
    if (!mounted || _controller != c) return;
    _limiter.reset();
    setState(() => _showCard = false);
    await c.play();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return PopScope(
      // Back leaves full screen before it leaves the page.
      canPop: !_fullscreen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _setFullscreen(false);
      },
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (context) => SizedBox.expand(
          child: Material(
            color: Colors.black,
            child: SafeArea(child: _buildBody(context)),
          ),
        ),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: ColoredBox(
              color: Colors.black,
              // One view of the video at a time.
              child: _fullscreen ? null : _buildBody(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_failed) {
      return _InlineMessage(
        message: context.tr(
          _emptyUrl ? 'video_unavailable' : 'video_load_failed',
        ),
        onRetry: _retry,
      );
    }
    final c = _controller;
    if (!_ready || c == null) {
      return const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2.4,
            color: AppColors.accentGold,
          ),
        ),
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        Center(
          child: AspectRatio(
            aspectRatio: c.value.aspectRatio,
            child: VideoPlayer(c),
          ),
        ),
        // Under the controls, so their buttons answer without a tap delay.
        LayoutBuilder(
          builder: (context, constraints) => GestureDetector(
            key: const ValueKey('video_surface'),
            behavior: HitTestBehavior.opaque,
            onTap: _toggleControls,
            onDoubleTapDown: (d) => _tapX = d.localPosition.dx,
            onDoubleTap: () => _doubleTap(constraints.maxWidth),
          ),
        ),
        // Playback controls keep their left to right layout in every language.
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: ValueListenableBuilder<VideoPlayerValue>(
              valueListenable: c,
              builder: (context, value, _) {
                final visible =
                    _controlsVisible ||
                    !value.isPlaying ||
                    _dragMs != null ||
                    MediaQuery.accessibleNavigationOf(context);
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    if (value.isBuffering && value.isPlaying)
                      const IgnorePointer(
                        child: Center(
                          child: SizedBox(
                            width: 60,
                            height: 60,
                            child: CircularProgressIndicator(
                              strokeWidth: 3,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    IgnorePointer(
                      ignoring: !visible,
                      child: ExcludeSemantics(
                        excluding: !visible,
                        child: AnimatedOpacity(
                          opacity: visible ? 1 : 0,
                          duration: const Duration(milliseconds: 200),
                          child: _controls(context, value),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        if (_flash != 0)
          IgnorePointer(
            child: Align(
              alignment: Alignment(_flash * 0.65, 0),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _flash < 0
                      ? Icons.replay_10_rounded
                      : Icons.forward_10_rounded,
                  color: Colors.white,
                  size: 30,
                ),
              ),
            ),
          ),
        if (_showCard && widget.locked)
          ColoredBox(
            color: Colors.black.withValues(alpha: 0.72),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Center(
                child: UnlockCard(
                  priceLabel: widget.priceLabel ?? '',
                  onUnlock: () {
                    _setFullscreen(false);
                    widget.onUnlock?.call();
                  },
                  onReplay: _replay,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _controls(BuildContext context, VideoPlayerValue value) {
    return _Controls(
      value: value,
      title: widget.title,
      locked: widget.locked,
      limit: _limiter.limit,
      dragMs: _dragMs,
      fullscreen: _fullscreen,
      onToggle: () {
        _showControls();
        _togglePlay();
      },
      onSkip: (direction) {
        _showControls();
        _skipBy(direction);
      },
      onDrag: (ms) => setState(() => _dragMs = ms),
      onSeek: (ms) {
        setState(() => _dragMs = null);
        _showControls();
        _seek(Duration(milliseconds: ms.round()));
      },
      onMute: _toggleMute,
      onSpeed: _pickSpeed,
      onFullscreen: () => _setFullscreen(!_fullscreen),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.value,
    required this.title,
    required this.locked,
    required this.limit,
    required this.dragMs,
    required this.fullscreen,
    required this.onToggle,
    required this.onSkip,
    required this.onDrag,
    required this.onSeek,
    required this.onMute,
    required this.onSpeed,
    required this.onFullscreen,
  });

  final VideoPlayerValue value;
  final String? title;
  final bool locked;
  final Duration limit;
  final double? dragMs;
  final bool fullscreen;
  final VoidCallback onToggle;
  final ValueChanged<int> onSkip;
  final ValueChanged<double> onDrag;
  final ValueChanged<double> onSeek;
  final VoidCallback onMute;
  final VoidCallback onSpeed;
  final VoidCallback onFullscreen;

  static String _format(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final s = two(d.inSeconds.remainder(60));
    if (d.inHours == 0) return '${d.inMinutes}:$s';
    return '${d.inHours}:${two(d.inMinutes.remainder(60))}:$s';
  }

  @override
  Widget build(BuildContext context) {
    final total = locked && value.duration > limit ? limit : value.duration;
    final maxMs = total.inMilliseconds < 1 ? 1.0 : total.inMilliseconds * 1.0;
    final posMs = (dragMs ?? value.position.inMilliseconds * 1.0).clamp(
      0.0,
      maxMs,
    );
    var bufferedMs = 0.0;
    for (final range in value.buffered) {
      final end = range.end.inMilliseconds * 1.0;
      if (end > bufferedMs) bufferedMs = end;
    }
    final ended = value.isCompleted && !value.isPlaying;
    final caption = AppType.caption.copyWith(color: Colors.white);

    return Stack(
      fit: StackFit.expand,
      children: [
        // Darkens the video so white controls read on any frame.
        const IgnorePointer(child: ColoredBox(color: Colors.black38)),
        if (title != null && title!.isNotEmpty)
          Positioned(
            left: 12,
            right: 12,
            top: 10,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: caption.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                if (locked)
                  Text(
                    context.tr('preview_badge'),
                    style: caption.copyWith(letterSpacing: 0.4),
                  ),
              ],
            ),
          ),
        Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ControlButton(
                icon: Icons.replay_10_rounded,
                label: context.tr('video_back_10'),
                size: 30,
                onPressed: () => onSkip(-1),
              ),
              const SizedBox(width: 24),
              PressScale(
                onTap: onToggle,
                child: Semantics(
                  button: true,
                  label: context.tr(
                    ended
                        ? 'video_replay'
                        : (value.isPlaying ? 'pause' : 'play'),
                  ),
                  excludeSemantics: true,
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: const BoxDecoration(
                      color: Colors.black54,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      ended
                          ? Icons.replay_rounded
                          : value.isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 24),
              _ControlButton(
                icon: Icons.forward_10_rounded,
                label: context.tr('video_forward_10'),
                size: 30,
                onPressed: () => onSkip(1),
              ),
            ],
          ),
        ),
        Positioned(
          left: 12,
          right: 12,
          bottom: 2,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${_format(Duration(milliseconds: posMs.round()))}'
                      ' / ${_format(total)}',
                      maxLines: 1,
                      style: caption,
                    ),
                  ),
                  _ControlButton(
                    icon: value.volume > 0
                        ? Icons.volume_up_rounded
                        : Icons.volume_off_rounded,
                    label: context.tr(
                      value.volume > 0 ? 'video_mute' : 'video_unmute',
                    ),
                    onPressed: onMute,
                  ),
                  _ControlButton(
                    icon: Icons.settings_rounded,
                    label: context.tr('video_speed'),
                    onPressed: onSpeed,
                  ),
                  _ControlButton(
                    icon: fullscreen
                        ? Icons.fullscreen_exit_rounded
                        : Icons.fullscreen_rounded,
                    label: context.tr(
                      fullscreen
                          ? 'video_exit_fullscreen'
                          : 'video_fullscreen',
                    ),
                    size: 26,
                    onPressed: onFullscreen,
                  ),
                ],
              ),
              SizedBox(
                height: 24,
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    activeTrackColor: AppColors.accentGold,
                    inactiveTrackColor: Colors.white24,
                    secondaryActiveTrackColor: Colors.white54,
                    thumbColor: AppColors.accentGold,
                    overlayShape: SliderComponentShape.noOverlay,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 6,
                    ),
                  ),
                  child: Slider(
                    value: posMs,
                    secondaryTrackValue: bufferedMs.clamp(0.0, maxMs),
                    min: 0,
                    max: maxMs,
                    onChanged: onDrag,
                    onChangeEnd: onSeek,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ControlButton extends StatelessWidget {
  const _ControlButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.size = 22,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: label,
      icon: Icon(icon, size: size, color: Colors.white),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}

class _SpeedSheet extends StatelessWidget {
  const _SpeedSheet({required this.speeds, required this.current});

  final List<double> speeds;
  final double current;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 8),
            child: Text(
              context.tr('video_speed'),
              style: AppType.title.copyWith(
                fontSize: 16,
                color: context.textPrimary,
              ),
            ),
          ),
          for (final speed in speeds)
            ListTile(
              dense: true,
              selected: speed == current,
              title: Text(
                speed == 1
                    ? context.tr('video_speed_normal')
                    : '${'$speed'.replaceFirst(RegExp(r'\.0$'), '')}x',
              ),
              trailing: speed == current
                  ? const Icon(Icons.check_rounded)
                  : null,
              onTap: () => Navigator.of(context).pop(speed),
            ),
        ],
      ),
    );
  }
}

class _InlineMessage extends StatelessWidget {
  const _InlineMessage({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    // Same strategy as UnlockCard: text capped at 1.3x, and the content
    // scales down rather than overflowing a short 16:9 box.
    return ColoredBox(
      color: context.cardBg,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 320.0;
          return Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: width,
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.3,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 8,
                    ),
                    child: _content(context),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _content(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.videocam_off_outlined, size: 24, color: context.textMuted),
        const SizedBox(height: 6),
        Text(
          message,
          textAlign: TextAlign.center,
          style: AppType.caption.copyWith(color: context.textSecondary),
        ),
        const SizedBox(height: 8),
        PressScale(
          onTap: onRetry,
          child: Semantics(
            button: true,
            label: context.tr('retry'),
            excludeSemantics: true,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 96),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                border: Border.all(color: context.cardBorderStrong),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                context.tr('retry'),
                style: AppType.body.copyWith(
                  fontWeight: FontWeight.w600,
                  color: context.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
