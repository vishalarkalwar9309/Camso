import 'dart:io';
import 'package:path_provider/path_provider.dart';

import 'local_file_helper.dart';

class IoLocalDocumentStorage implements LocalDocumentStorage {
  final String? directoryOverride;

  IoLocalDocumentStorage({this.directoryOverride});

  @override
  bool get isSupported => true;

  @override
  Future<String> getDocumentsDirectoryPath() async {
    final baseDir = directoryOverride != null
        ? Directory(directoryOverride!)
        : await getApplicationDocumentsDirectory();

    final sep = Platform.pathSeparator;
    final docsDir = Directory('${baseDir.path}${sep}camso_documents');
    if (!await docsDir.exists()) {
      await docsDir.create(recursive: true);
    }
    return docsDir.path;
  }

  @override
  Future<String> buildFilePath(String filename) async {
    final dirPath = await getDocumentsDirectoryPath();
    final sep = Platform.pathSeparator;
    return '$dirPath$sep$filename';
  }

  @override
  Future<bool> fileExistsAndNonEmpty(String path) async {
    if (path.trim().isEmpty) return false;
    try {
      final file = File(path);
      if (!await file.exists()) return false;
      final length = await file.length();
      return length > 0;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<int> getFileSize(String path) async {
    if (path.trim().isEmpty) return 0;
    try {
      final file = File(path);
      if (!await file.exists()) return 0;
      return await file.length();
    } catch (_) {
      return 0;
    }
  }

  @override
  Future<int> writeStreamAtomic(
    String targetPath,
    Stream<List<int>> stream, {
    int? expectedTotalBytes,
    void Function(int receivedBytes, int? totalBytes)? onProgress,
  }) async {
    final targetFile = File(targetPath);
    if (!await targetFile.parent.exists()) {
      await targetFile.parent.create(recursive: true);
    }

    final tmpFile = File('$targetPath.tmp');
    if (await tmpFile.exists()) {
      await tmpFile.delete();
    }

    final sink = tmpFile.openWrite();
    int received = 0;
    try {
      await for (final chunk in stream) {
        if (chunk.isEmpty) continue;
        sink.add(chunk);
        received += chunk.length;
        onProgress?.call(received, expectedTotalBytes);
      }
      await sink.flush();
      await sink.close();

      if (received <= 0) {
        if (await tmpFile.exists()) {
          await tmpFile.delete();
        }
        throw const FileSystemException('Downloaded file is empty (0 bytes).');
      }

      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      await tmpFile.rename(targetPath);
      return received;
    } catch (e) {
      try {
        await sink.close();
      } catch (_) {}
      try {
        if (await tmpFile.exists()) {
          await tmpFile.delete();
        }
      } catch (_) {}
      rethrow;
    }
  }

  @override
  Future<int> writeBytesAtomic(String targetPath, List<int> bytes) async {
    return writeStreamAtomic(
      targetPath,
      Stream<List<int>>.value(bytes),
      expectedTotalBytes: bytes.length,
    );
  }

  @override
  Future<void> deleteFile(String path) async {
    if (path.trim().isEmpty) return;
    try {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Ignore deletion errors for already-absent files
    }
  }
}

LocalDocumentStorage createPlatformDocumentStorage({String? directoryOverride}) {
  return IoLocalDocumentStorage(directoryOverride: directoryOverride);
}
