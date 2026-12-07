import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:share_plus/share_plus.dart';

import 'backup_service.dart';

/// Reads and writes backup files through Android's own share sheet and file
/// picker, so the app needs no storage permission.
class BackupFileService {
  /// Replaceable in tests.
  @visibleForTesting
  static Future<void> Function(Uint8List bytes, String fileName) sharer =
      _share;

  /// Replaceable in tests. Returns the picked file's bytes, or null if the
  /// user cancelled.
  @visibleForTesting
  static Future<Uint8List?> Function() picker = _pick;

  static String fileNameFor(DateTime now) {
    String two(int n) => n.toString().padLeft(2, '0');
    return 'canopy-backup-${now.year}-${two(now.month)}-${two(now.day)}.json';
  }

  /// Opens the share sheet with the backup as a .json file.
  static Future<void> shareBackup(String json, {DateTime? now}) {
    return sharer(
      Uint8List.fromList(utf8.encode(json)),
      fileNameFor(now ?? DateTime.now()),
    );
  }

  /// Lets the user choose a backup file. Returns its text, or null if the
  /// user cancelled. Throws [FormatException] for a file that is too large
  /// or not text.
  static Future<String?> pickBackupText() async {
    final bytes = await picker();
    if (bytes == null) return null;
    if (bytes.length > BackupService.maxBackupCharacters) {
      throw const FormatException('That file is too large to be a backup.');
    }
    return utf8.decode(bytes);
  }

  static Future<void> _share(Uint8List bytes, String fileName) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: 'application/json')],
        fileNameOverrides: [fileName],
        subject: 'CANOPY backup',
      ),
    );
  }

  static Future<Uint8List?> _pick() async {
    final file = await FilePicker.pickFile(type: FileType.any);
    if (file == null) return null;
    final size = await file.length();
    if (size != null && size > BackupService.maxBackupCharacters) {
      throw const FormatException('That file is too large to be a backup.');
    }
    return file.readAsBytes();
  }
}
