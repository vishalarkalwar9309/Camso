import 'local_file_helper_stub.dart'
    if (dart.library.io) 'local_file_helper_io.dart' as impl;

/// Cross-platform abstraction over app-private local document storage.
///
/// Uses `path_provider` + `dart:io` on Android, iOS, and Desktop,
/// and degrades safely on Web without throwing missing-library errors.
abstract class LocalDocumentStorage {
  /// Whether app-local filesystem persistence is available on this platform.
  bool get isSupported;

  /// Resolves the app-private CAMSO documents directory path (creating it if needed).
  Future<String> getDocumentsDirectoryPath();

  /// Builds a deterministic local file path inside the documents directory.
  Future<String> buildFilePath(String filename);

  /// Returns `true` if a file exists at [path] and has at least 1 byte.
  Future<bool> fileExistsAndNonEmpty(String path);

  /// Returns the file size in bytes, or `0` if absent/inaccessible.
  Future<int> getFileSize(String path);

  /// Writes [stream] atomically via a `.tmp` file to [targetPath],
  /// reporting progress via [onProgress].
  Future<int> writeStreamAtomic(
    String targetPath,
    Stream<List<int>> stream, {
    int? expectedTotalBytes,
    void Function(int receivedBytes, int? totalBytes)? onProgress,
  });

  /// Writes raw [bytes] atomically to [targetPath].
  Future<int> writeBytesAtomic(String targetPath, List<int> bytes);

  /// Deletes the file at [path] if it exists.
  Future<void> deleteFile(String path);
}

/// Creates the default platform-appropriate [LocalDocumentStorage].
LocalDocumentStorage createLocalDocumentStorage({String? directoryOverride}) {
  return impl.createPlatformDocumentStorage(
    directoryOverride: directoryOverride,
  );
}
