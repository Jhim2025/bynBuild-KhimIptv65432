import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../actions.dart';
import '../playlist.dart';
import '../settings.dart';
import '../store.dart';
import '../theme.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key, required this.channels, required this.index});

  final List<Channel> channels;
  final int index;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  VideoPlayerController? _c;
  late int _index = widget.index;
  int _session = 0;
  bool _loading = true;
  String? _error;
  bool _controls = true;
  bool _muted = false;
  late bool _fill = AppSettings.instance.zoomToFill;
  Timer? _hideTimer;
  Orientation? _lastOrientation;

  Channel get _channel => widget.channels[_index];

  @override
  void initState() {
    super.initState();
    if (AppSettings.instance.keepScreenOn) WakelockPlus.enable();
    _start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final o = MediaQuery.orientationOf(context);
    if (o != _lastOrientation) {
      _lastOrientation = o;
      SystemChrome.setEnabledSystemUIMode(
        o == Orientation.landscape ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
      );
    }
  }

  @override
  void dispose() {
    _session++;
    _hideTimer?.cancel();
    _c?.removeListener(_onTick);
    _c?.dispose();
    WakelockPlus.disable();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    super.dispose();
  }

  VideoFormat? _hintFor(String url) {
    final u = url.toLowerCase();
    if (u.contains('.m3u8')) return VideoFormat.hls;
    if (u.contains('.mpd')) return VideoFormat.dash;
    return null;
  }

  Future<void> _start() async {
    final session = ++_session;
    final old = _c;
    old?.removeListener(_onTick);
    setState(() {
      _c = null;
      _loading = true;
      _error = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());

    final ch = _channel;
    Uri uri;
    try {
      uri = Uri.parse(ch.url);
    } catch (_) {
      setState(() {
        _loading = false;
        _error = 'الرابط غير صالح.';
      });
      return;
    }

    final headers = <String, String>{
      'User-Agent': ch.userAgent.isNotEmpty ? ch.userAgent : AppSettings.instance.userAgent,
      if (ch.referer.isNotEmpty) 'Referer': ch.referer,
    };

    // الروابط بدون امتداد واضح: نجرّب التعرّف التلقائي ثم HLS
    final hint = _hintFor(ch.url);
    final attempts = <VideoFormat?>[hint, if (hint == null) VideoFormat.hls];

    for (final format in attempts) {
      final c = VideoPlayerController.networkUrl(uri, formatHint: format, httpHeaders: headers);
      try {
        await c.initialize().timeout(const Duration(seconds: 25));
        if (!mounted || session != _session) {
          await c.dispose();
          return;
        }
        await c.setVolume(_muted ? 0 : 1);
        c.addListener(_onTick);
        await c.play();
        if (!mounted || session != _session) {
          c.removeListener(_onTick);
          await c.dispose();
          return;
        }
        setState(() {
          _c = c;
          _loading = false;
        });
        Library.instance.addRecent(ch);
        _scheduleHide();
        return;
      } catch (_) {
        await c.dispose();
        if (!mounted || session != _session) return;
      }
    }
    setState(() {
      _loading = false;
      _error = 'تعذّر تشغيل هذا البث. تأكد أنه يعمل الآن، أو جرّب مشغّلًا خارجيًا.';
    });
  }

  void _onTick() {
    final c = _c;
    if (!mounted || c == null) return;
    if (c.value.hasError && _error == null) {
      setState(() => _error = 'انقطع البث أو حدث خطأ أثناء التشغيل.');
      return;
    }
    setState(() {});
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && (_c?.value.isPlaying ?? false)) setState(() => _controls = false);
    });
  }

  void _toggleControls() {
    setState(() => _controls = !_controls);
    if (_controls) _scheduleHide();
  }

  void _togglePlay() {
    final c = _c;
    if (c == null) return;
    c.value.isPlaying ? c.pause() : c.play();
    _scheduleHide();
  }

  void _toggleMute() {
    setState(() => _muted = !_muted);
    _c?.setVolume(_muted ? 0 : 1);
    _scheduleHide();
  }

  Future<void> _toggleFullscreen() async {
    final landscape = MediaQuery.orientationOf(context) == Orientation.landscape;
    await SystemChrome.setPreferredOrientations(
      landscape ? [DeviceOrientation.portraitUp] : [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight],
    );
    await Future<void>.delayed(const Duration(seconds: 2));
    await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
  }

  void _go(int delta) {
    final n = widget.channels.length;
    if (n < 2) return;
    setState(() => _index = (_index + delta + n) % n);
    _start();
  }

  Future<void> _openExternal() async {
    _c?.pause();
    final mode = AppSettings.instance.playerMode;
    await playExternal(context, _channel, list: widget.channels, index: _index, mode: mode == PlayerMode.builtIn ? PlayerMode.chooser : mode);
  }

  String _fmt(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final h = d.inHours;
    return h > 0 ? '$h:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}' : '${two(d.inMinutes)}:${two(d.inSeconds % 60)}';
  }

  Widget _video(VideoPlayerController c) {
    final size = c.value.size;
    if (_fill && size.width > 0 && size.height > 0) {
      return SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          clipBehavior: Clip.hardEdge,
          child: SizedBox(width: size.width, height: size.height, child: VideoPlayer(c)),
        ),
      );
    }
    return Center(
      child: AspectRatio(
        aspectRatio: c.value.aspectRatio == 0 ? 16 / 9 : c.value.aspectRatio,
        child: VideoPlayer(c),
      ),
    );
  }

  Widget _roundButton(IconData icon, VoidCallback? onTap, {String? tooltip, double size = 26}) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      iconSize: size,
      color: Colors.white,
      disabledColor: Colors.white24,
      icon: Icon(icon),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final playing = c?.value.isPlaying ?? false;
    final duration = c?.value.duration ?? Duration.zero;
    final isLive = duration.inSeconds <= 0;
    final multi = widget.channels.length > 1;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (c != null) _video(c),
            if (_loading || (c?.value.isBuffering ?? false))
              const Center(child: CircularProgressIndicator(color: Colors.white)),
            if (_error != null) _errorView(),
            if (_error == null)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _toggleControls,
                  child: AnimatedOpacity(
                    opacity: _controls || _loading ? 1 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: IgnorePointer(
                      ignoring: !(_controls || _loading),
                      child: _controlsOverlay(c, playing, isLive, multi, duration),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _controlsOverlay(VideoPlayerController? c, bool playing, bool isLive, bool multi, Duration duration) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xCC000000), Color(0x00000000), Color(0x00000000), Color(0xDD000000)],
          stops: [0, 0.28, 0.65, 1],
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  _roundButton(Icons.arrow_back_rounded, () => Navigator.of(context).maybePop(), tooltip: 'رجوع'),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_channel.name,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
                        if (_channel.group.isNotEmpty && _channel.group != noGroup)
                          Text(_channel.group, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                      ],
                    ),
                  ),
                  ListenableBuilder(
                    listenable: Library.instance,
                    builder: (context, _) {
                      final fav = Library.instance.isFav(_channel.url);
                      return IconButton(
                        tooltip: 'المفضلة',
                        onPressed: () => Library.instance.toggleFav(_channel),
                        icon: Icon(fav ? Icons.star_rounded : Icons.star_border_rounded, color: fav ? Colors.amber : Colors.white),
                      );
                    },
                  ),
                ],
              ),
            ),
            const Spacer(),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (multi) _roundButton(Icons.skip_previous_rounded, () => _go(-1), tooltip: 'السابق', size: 38),
                const SizedBox(width: 12),
                Container(
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x33FFFFFF)),
                  child: IconButton(
                    iconSize: 54,
                    color: Colors.white,
                    onPressed: c == null ? null : _togglePlay,
                    icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                  ),
                ),
                const SizedBox(width: 12),
                if (multi) _roundButton(Icons.skip_next_rounded, () => _go(1), tooltip: 'التالي', size: 38),
              ],
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 4, 6),
              child: Column(
                children: [
                  if (!isLive && c != null)
                    Row(
                      children: [
                        Text(_fmt(c.value.position), style: const TextStyle(color: Colors.white, fontSize: 12)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: VideoProgressIndicator(
                            c,
                            allowScrubbing: true,
                            colors: const VideoProgressColors(
                              playedColor: Brand.primary,
                              bufferedColor: Colors.white30,
                              backgroundColor: Colors.white12,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(_fmt(duration), style: const TextStyle(color: Colors.white, fontSize: 12)),
                        const SizedBox(width: 8),
                      ],
                    ),
                  Row(
                    children: [
                      if (isLive)
                        Container(
                          margin: const EdgeInsets.only(left: 6, right: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: Brand.primary, borderRadius: BorderRadius.circular(20)),
                          child: const Text('مباشر', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
                        ),
                      const Spacer(),
                      _roundButton(_muted ? Icons.volume_off_rounded : Icons.volume_up_rounded, _toggleMute, tooltip: 'كتم الصوت'),
                      _roundButton(
                        _fill ? Icons.fit_screen_rounded : Icons.aspect_ratio_rounded,
                        () {
                          setState(() => _fill = !_fill);
                          _scheduleHide();
                        },
                        tooltip: 'ملء الشاشة / احتواء',
                      ),
                      _roundButton(Icons.open_in_new_rounded, _openExternal, tooltip: 'تشغيل في مشغّل خارجي'),
                      _roundButton(Icons.screen_rotation_rounded, _toggleFullscreen, tooltip: 'تدوير الشاشة'),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorView() {
    return SafeArea(
      child: Stack(
        children: [
          Align(
            alignment: AlignmentDirectional.topStart,
            child: _roundButton(Icons.arrow_back_rounded, () => Navigator.of(context).maybePop(), tooltip: 'رجوع'),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline_rounded, color: Colors.white54, size: 64),
                  const SizedBox(height: 14),
                  Text(_channel.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 17), textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, height: 1.5)),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: [
                      FilledButton.icon(onPressed: _start, icon: const Icon(Icons.refresh_rounded), label: const Text('إعادة المحاولة')),
                      OutlinedButton.icon(
                        onPressed: _openExternal,
                        style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white38)),
                        icon: const Icon(Icons.open_in_new_rounded),
                        label: const Text('مشغّل خارجي'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
