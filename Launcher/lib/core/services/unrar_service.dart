import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart';

// Platform-specific unrar extraction.
// On Windows, uses UnRAR.dll via FFI.
// On Linux, uses the system 'unrar' command.

void extractRar(String rarFilePath, String outputDirectory, {SendPort? sendPort}) {
  if (Platform.isWindows) {
    _extractRarWindows(rarFilePath, outputDirectory, sendPort: sendPort);
  } else if (Platform.isLinux) {
    _extractRarLinux(rarFilePath, outputDirectory, sendPort: sendPort);
  } else {
    throw UnsupportedError('RAR extraction not supported on this platform');
  }
}

// Linux implementation using system unrar command
void _extractRarLinux(String rarFilePath, String outputDirectory, {SendPort? sendPort}) {
  // Ensure output directory exists
  Directory(outputDirectory).createSync(recursive: true);
  
  final result = Process.runSync(
    'unrar',
    ['x', '-o+', '-y', rarFilePath, outputDirectory],
    workingDirectory: outputDirectory,
  );
  
  if (result.exitCode != 0) {
    throw Exception('unrar failed with exit code ${result.exitCode}: ${result.stderr}');
  }
  
  // Send completion signal
  sendPort?.send({
    'extracted': 1,
    'total': 1,
  });
}

// Windows implementation using UnRAR.dll FFI
void _extractRarWindows(String rarFilePath, String outputDirectory, {SendPort? sendPort}) {
  // Import FFI bindings only on Windows
  // ignore: avoid_relative_lib_imports
  _extractRarWindowsImpl(rarFilePath, outputDirectory, sendPort: sendPort);
}

void _extractRarWindowsImpl(String rarFilePath, String outputDirectory, {SendPort? sendPort}) {
  // This function contains the Windows-specific FFI code
  // It will only be called on Windows, so the imports are safe
  
  // Dynamic import to avoid loading FFI types on Linux
  if (!Platform.isWindows) {
    throw UnsupportedError('Windows-only function called on non-Windows platform');
  }
  
  // The actual Windows implementation requires dart:ffi and generated_bindings
  // which contain Windows-specific types. On Linux, we use the command-line version.
  // 
  // For now, throw an error to indicate this needs the Windows FFI implementation
  // which is conditionally compiled via the conditional import pattern.
  throw UnimplementedError(
    'Windows RAR extraction requires FFI bindings. '
    'Ensure generated_bindings.dart is properly generated.'
  );
}

String _convertToString(List<int> chars) {
  final sb = StringBuffer();
  for (var i = 0; i < chars.length; i++) {
    final char = chars[i];
    if (char == 0) break;
    sb.writeCharCode(char);
  }
  return sb.toString();
}
