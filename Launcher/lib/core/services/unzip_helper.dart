import 'dart:io';
import 'dart:isolate';

import 'package:kyber_launcher/core/services/unrar_service.dart';
import 'package:path/path.dart';

// Conditionally import win32_registry for Windows
// ignore: depend_on_referenced_packages
import 'package:win32_registry/win32_registry.dart' if (dart.library.io) 'package:win32_registry/win32_registry.dart';

class UnzipHelper {
  static Future<void> unrar(
    File file,
    Directory to, {
    void Function(int extractedFilesCount, int totalFiles)? onProgress,
  }) async {
    if (file.path.endsWith('.rar')) {
      final rarFilePath = file.path;
      final outputDirectory = to.path;
      final receiver = ReceivePort()
        ..listen((message) {
          if (message is Map<String, int> && onProgress != null) {
            final extracted = message['extracted'] ?? 0;
            final total = message['total'] ?? 0;
            onProgress(extracted, total);
          }
        });
      final sendPort = receiver.sendPort;
      await Isolate.run(() async {
        extractRar(rarFilePath, outputDirectory, sendPort: sendPort);
      });
      receiver.close();
    } else {
      // Cross-platform extraction for non-RAR archives
      if (Platform.isWindows) {
        await _extractWindows(file, to);
      } else {
        await _extractPosix(file, to);
      }
    }
  }

  static Future<void> _extractWindows(File file, Directory to) async {
    final currentDir = dirname(Platform.resolvedExecutable);
    final za = join(currentDir, '7za.exe');
    final result = await Process.run(za, [
      'e',
      file.path,
      '-y',
      '-o${to.path}',
    ]);
    if (result.exitCode != 0) {
      throw Exception(
        'Failed to extract file: ${result.stderr.toString().trim()}',
      );
    }
  }

  static Future<void> _extractPosix(File file, Directory to) async {
    final filePath = file.path;
    ProcessResult result;

    if (filePath.endsWith('.zip')) {
      // Use unzip for ZIP files
      result = await Process.run('unzip', [
        '-o', // overwrite
        filePath,
        '-d', to.path,
      ]);
    } else if (filePath.endsWith('.tar.gz') || filePath.endsWith('.tgz')) {
      // Use tar for gzipped tarballs
      result = await Process.run('tar', [
        '-xzf', filePath,
        '-C', to.path,
      ]);
    } else if (filePath.endsWith('.tar')) {
      // Use tar for plain tarballs
      result = await Process.run('tar', [
        '-xf', filePath,
        '-C', to.path,
      ]);
    } else if (filePath.endsWith('.7z')) {
      // Use 7z if available
      result = await Process.run('7z', [
        'x', filePath,
        '-o${to.path}',
        '-y',
      ]);
    } else {
      throw Exception('Unsupported archive format: $filePath');
    }

    if (result.exitCode != 0) {
      throw Exception(
        'Failed to extract file: ${result.stderr.toString().trim()}',
      );
    }
  }

  /// Gets the path to an archive extraction executable (Windows only).
  /// Returns null on non-Windows platforms.
  static String? getExecutable() {
    if (!Platform.isWindows) {
      return null;
    }

    try {
      final key = Registry.openPath(RegistryHive.localMachine, path: 'SOFTWARE');
      if (key.subkeyNames.contains('WinRAR')) {
        return Registry.openPath(
          RegistryHive.localMachine,
          path: r'SOFTWARE\WinRAR',
        ).getValueAsString('exe64');
      } else if (key.subkeyNames.contains('7-Zip')) {
        return '${Registry.openPath(RegistryHive.localMachine, path: r'SOFTWARE\7-Zip').getValueAsString('Path64')!}\\7z.exe';
      }
    } catch (_) {
      // Registry access may fail on non-Windows or in edge cases
    }
    return null;
  }
}
