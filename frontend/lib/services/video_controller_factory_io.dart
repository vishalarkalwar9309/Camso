import 'dart:io';
import 'package:video_player/video_player.dart';

VideoPlayerController createPlatformVideoController(
  String source, {
  required bool isLocalFile,
}) {
  if (isLocalFile) {
    return VideoPlayerController.file(File(source));
  }
  return VideoPlayerController.networkUrl(Uri.parse(source));
}
