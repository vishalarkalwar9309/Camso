import 'local_file_helper.dart';

class StubLocalDocumentStorage implements LocalDocumentStorage {
  const StubLocalDocumentStorage();

  @override
  bool get isSupported => false;

  @override
  Future<String> getDocumentsDirectoryPath() async {
    throw UnsupportedError('App-local file storage is unavailable on Web.');
  }

  @override
  Future<String> buildFilePath(String filename) async {
    throw UnsupportedError('App-local file storage is unavailable on Web.');
  }

  @override
  Future<bool> fileExistsAndNonEmpty(String path) async => false;

  @override
  Future<int> getFileSize(String path) async => 0;

  @override
  Future<int> writeStreamAtomic(
    String targetPath,
    Stream<List<int>> stream, {
    int? expectedTotalBytes,
    void Function(int receivedBytes, int? totalBytes)? onProgress,
  }) async {
    throw UnsupportedError('App-local file storage is unavailable on Web.');
  }

  @override
  Future<int> writeBytesAtomic(String targetPath, List<int> bytes) async {
    throw UnsupportedError('App-local file storage is unavailable on Web.');
  }

  @override
  Future<void> deleteFile(String path) async {}
}

LocalDocumentStorage createPlatformDocumentStorage({String? directoryOverride}) {
  return const StubLocalDocumentStorage();
}
