import 'package:chewie/chewie.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../services/video_controller_factory.dart';
import '../theme/colors.dart';
import '../theme/typography.dart';

/// Adapter abstraction allowing widget tests to verify play, pause, seek,
/// loading, and playback error states without native platform codecs.
abstract class VideoPlayerSession {
  Duration get duration;
  Duration get position;
  bool get isPlaying;
  bool get hasError;
  String? get errorDescription;
  double get aspectRatio;

  Future<void> initialize();
  Future<void> play();
  Future<void> pause();
  Future<void> seekTo(Duration position);
  void addListener(VoidCallback listener);
  void removeListener(VoidCallback listener);
  Widget buildPlayerWidget(BuildContext context);
  void dispose();
}

class ChewieVideoPlayerSession implements VideoPlayerSession {
  final String source;
  final bool isLocalFile;
  VideoPlayerController? _videoController;
  ChewieController? _chewieController;

  ChewieVideoPlayerSession({
    required this.source,
    required this.isLocalFile,
  });

  @override
  Duration get duration => _videoController?.value.duration ?? Duration.zero;

  @override
  Duration get position => _videoController?.value.position ?? Duration.zero;

  @override
  bool get isPlaying => _videoController?.value.isPlaying ?? false;

  @override
  bool get hasError => _videoController?.value.hasError ?? false;

  @override
  String? get errorDescription => _videoController?.value.errorDescription;

  @override
  double get aspectRatio {
    final ratio = _videoController?.value.aspectRatio ?? (16 / 9);
    return ratio > 0 ? ratio : (16 / 9);
  }

  @override
  Future<void> initialize() async {
    _videoController = createVideoPlayerController(
      source,
      isLocalFile: isLocalFile,
    );
    await _videoController!.initialize();
    _chewieController = ChewieController(
      videoPlayerController: _videoController!,
      autoPlay: true,
      looping: false,
      allowFullScreen: true,
      allowMuting: true,
      showControls: true,
      materialProgressColors: ChewieProgressColors(
        playedColor: AppColors.orange,
        handleColor: AppColors.orange,
        backgroundColor: Colors.white24,
        bufferedColor: AppColors.lightBlue,
      ),
      errorBuilder: (context, errorMessage) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              errorMessage,
              textAlign: TextAlign.center,
              style: AppTypography.body(13, color: Colors.white),
            ),
          ),
        );
      },
    );
  }

  @override
  Future<void> play() async {
    await _videoController?.play();
  }

  @override
  Future<void> pause() async {
    await _videoController?.pause();
  }

  @override
  Future<void> seekTo(Duration target) async {
    await _videoController?.seekTo(target);
  }

  @override
  void addListener(VoidCallback listener) {
    _videoController?.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    _videoController?.removeListener(listener);
  }

  @override
  Widget buildPlayerWidget(BuildContext context) {
    if (_chewieController == null) {
      return const SizedBox.shrink();
    }
    return Chewie(controller: _chewieController!);
  }

  @override
  void dispose() {
    _chewieController?.dispose();
    _videoController?.dispose();
  }
}

typedef VideoSessionFactory = VideoPlayerSession Function(
  String source, {
  required bool isLocalFile,
});

class VideoPlayerScreen extends StatefulWidget {
  final String title;
  final String? videoSource;
  final bool isOffline;
  final String? description;
  final VideoSessionFactory? sessionFactory;

  const VideoPlayerScreen({
    super.key,
    required this.title,
    required this.videoSource,
    this.isOffline = false,
    this.description,
    this.sessionFactory,
  });

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  VideoPlayerSession? _session;
  bool _loading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _initPlayer();
  }

  @override
  void dispose() {
    _session?.removeListener(_onPlayerUpdate);
    _session?.dispose();
    super.dispose();
  }

  void _onPlayerUpdate() {
    if (!mounted) return;
    final s = _session;
    if (s != null && s.hasError && _errorMessage == null) {
      setState(() {
        _errorMessage = s.errorDescription ?? 'Playback error occurred.';
      });
    } else {
      setState(() {});
    }
  }

  bool _isSourceValid(String? raw) {
    if (raw == null || raw.trim().isEmpty) return false;
    if (widget.isOffline) return true;
    final uri = Uri.tryParse(raw.trim());
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  Future<void> _initPlayer() async {
    _session?.removeListener(_onPlayerUpdate);
    _session?.dispose();
    _session = null;

    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    final src = widget.videoSource?.trim();
    if (!_isSourceValid(src)) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = widget.isOffline
            ? 'Offline video file is unavailable or missing.'
            : 'Video source URL is invalid or unavailable.';
      });
      return;
    }

    final factory = widget.sessionFactory ??
        (String source, {required bool isLocalFile}) =>
            ChewieVideoPlayerSession(source: source, isLocalFile: isLocalFile);

    final session = factory(src!, isLocalFile: widget.isOffline);
    _session = session;

    try {
      await session.initialize();
      if (!mounted) {
        session.dispose();
        return;
      }
      if (session.hasError) {
        setState(() {
          _loading = false;
          _errorMessage =
              session.errorDescription ?? 'Unable to play this video source.';
        });
        return;
      }
      session.addListener(_onPlayerUpdate);
      setState(() {
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = 'Failed to load video: $e';
      });
    }
  }

  String _formatDuration(Duration d) {
    final totalSecs = d.inSeconds.clamp(0, 86400);
    final mins = (totalSecs ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSecs % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        title: Text(
          'VIDEO PLAYER',
          style: AppTypography.heading(22, color: Colors.white),
        ),
      ),
      body: Column(
        children: [
          Container(height: 2, color: AppColors.orange),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Player viewport card
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: AspectRatio(
                    aspectRatio: session?.aspectRatio ?? (16 / 9),
                    child: _buildPlayerBody(session),
                  ),
                ),

                const SizedBox(height: 14),

                // Control bar (play/pause & seek for accessibility & consistent controls)
                if (!_loading && _errorMessage == null && session != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            IconButton(
                              tooltip: session.isPlaying ? 'Pause' : 'Play',
                              onPressed: () {
                                if (session.isPlaying) {
                                  session.pause();
                                } else {
                                  session.play();
                                }
                              },
                              icon: Icon(
                                session.isPlaying
                                    ? Icons.pause_circle_filled
                                    : Icons.play_circle_filled,
                                color: AppColors.blue,
                                size: 32,
                              ),
                            ),
                            Expanded(
                              child: Slider(
                                value: session.duration.inMilliseconds > 0
                                    ? session.position.inMilliseconds
                                        .clamp(0, session.duration.inMilliseconds)
                                        .toDouble()
                                    : 0.0,
                                min: 0.0,
                                max: session.duration.inMilliseconds > 0
                                    ? session.duration.inMilliseconds.toDouble()
                                    : 1.0,
                                activeColor: AppColors.orange,
                                inactiveColor: AppColors.lightBlue,
                                onChanged: session.duration.inMilliseconds > 0
                                    ? (v) => session.seekTo(
                                          Duration(milliseconds: v.round()),
                                        )
                                    : null,
                              ),
                            ),
                            Text(
                              '${_formatDuration(session.position)} / ${_formatDuration(session.duration)}',
                              style: AppTypography.body(
                                11,
                                color: AppColors.muted,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                const SizedBox(height: 14),

                // Video metadata card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: widget.isOffline
                                  ? const Color(0xFFECFDF5)
                                  : AppColors.lightBlue,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  widget.isOffline
                                      ? Icons.offline_pin
                                      : Icons.ondemand_video,
                                  size: 13,
                                  color: widget.isOffline
                                      ? const Color(0xFF059669)
                                      : AppColors.blue,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  widget.isOffline
                                      ? 'Offline Playback'
                                      : 'Streaming Video',
                                  style: AppTypography.body(
                                    11,
                                    color: widget.isOffline
                                        ? const Color(0xFF059669)
                                        : AppColors.blue,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        widget.title,
                        style: AppTypography.heading(20, color: AppColors.blue),
                      ),
                      if (widget.description != null &&
                          widget.description!.trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          widget.description!,
                          style: AppTypography.body(
                            12,
                            color: const Color(0xFF555555),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayerBody(VideoPlayerSession? session) {
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(AppColors.orange),
            ),
            const SizedBox(height: 12),
            Text(
              'Loading video...',
              style: AppTypography.body(12, color: Colors.white),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                size: 36,
                color: Color(0xFFFCA5A5),
              ),
              const SizedBox(height: 10),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: AppTypography.body(12, color: Colors.white),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: _initPlayer,
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('Retry'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.orange,
                  foregroundColor: Colors.white,
                  elevation: 0,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (session == null) {
      return const SizedBox.shrink();
    }
    return session.buildPlayerWidget(context);
  }
}
