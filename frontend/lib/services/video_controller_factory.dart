import 'package:video_player/video_player.dart';

import 'video_controller_factory_stub.dart'
    if (dart.library.io) 'video_controller_factory_io.dart' as impl;

/// Creates a platform-safe [VideoPlayerController] for either a network URL
/// or an app-local file path (on Android/iOS/Desktop).
VideoPlayerController createVideoPlayerController(
  String source, {
  required bool isLocalFile,
}) {
  return impl.createPlatformVideoController(source, isLocalFile: isLocalFile);
}
