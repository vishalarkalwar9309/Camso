import 'package:video_player/video_player.dart';

VideoPlayerController createPlatformVideoController(
  String source, {
  required bool isLocalFile,
}) {
  if (isLocalFile) {
    throw UnsupportedError('Local file video playback is unavailable on Web.');
  }
  return VideoPlayerController.networkUrl(Uri.parse(source));
}
