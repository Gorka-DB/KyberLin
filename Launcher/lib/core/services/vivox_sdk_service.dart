import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:kyber/kyber.dart';
import 'package:kyber_collection/kyber_collection.dart';
import 'package:kyber_launcher/core/core.dart';
import 'package:kyber_launcher/core/services/voip_service.dart';
import 'package:kyber_launcher/injection_container.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';

/// Vivox VOIP service for proximity chat.
/// 
/// This service uses the Vivox SDK for voice communication.
/// Currently only supported on Windows and macOS.
/// On Linux, this service is a no-op stub.
class VivoxService with ChangeNotifier {
  final _logger = Logger('vivox_service');

  Isolate? _isolate;
  ReceivePort? _recv;
  SendPort? _isoSend;

  /// Check if Vivox is supported on the current platform
  static bool get isSupported => Platform.isWindows || Platform.isMacOS;

  Future<void> _downloadLibrary({String? path}) async {
    await Dio().download(
      'https://s3.kyber.gg/frontend-assets/mc/vivoxsdk.dll',
      path,
    );
  }

  Future<VivoxService> getInstance() async {
    // Vivox is not supported on Linux
    if (Platform.isLinux) {
      _logger.info('Vivox SDK not available on Linux - proximity chat disabled');
      return this;
    }

    final moduleDir = FileHelper.getModuleDirectory().path;

    if (!kDebugMode && Platform.isMacOS) {
      return this;
    }

    late String libPath;
    if (kDebugMode) {
      if (Platform.isMacOS) {
        libPath = join(moduleDir, 'libvivoxsdk.dylib');
      } else {
        final tempDir = await getTemporaryDirectory();
        final tempFile = join(tempDir.path, 'vivoxsdk.dll');
        if (!File(tempFile).existsSync()) {
          await _downloadLibrary(path: tempFile);
        }
        libPath = join(tempDir.path, 'vivoxsdk.dll');
      }
    } else {
      final exePath = Platform.resolvedExecutable;
      final exeDir = dirname(exePath);
      libPath = Platform.isMacOS
          ? join(exeDir, 'libvivoxsdk.dylib')
          : join(exeDir, 'vivoxsdk.dll');

      if (!File(libPath).existsSync()) {
        final tempDir = await getTemporaryDirectory();
        await _downloadLibrary(path: join(tempDir.path, 'vivoxsdk.dll'));
        libPath = join(tempDir.path, 'vivoxsdk.dll');
      }
    }

    _logger.fine('Using Vivox library at: $libPath');

    // Only start the Vivox isolate on supported platforms
    if (isSupported && !Platform.isLinux) {
      await _startVivoxIsolate(libPath);
    }

    return this;
  }

  Future<void> _startVivoxIsolate(String libPath) async {
    // The actual Vivox FFI implementation is Windows/macOS only
    // This requires the generated_bindings.dart which contains
    // Windows-specific FFI types
    
    if (!isSupported) {
      _logger.warning('Vivox isolate not started - platform not supported');
      return;
    }

    _recv = ReceivePort('vivox_main_recv');
    
    // On Windows/macOS, we would spawn the Vivox isolate here
    // For now, we log that it's not implemented on this platform configuration
    _logger.info('Vivox isolate setup - requires platform-specific library');
    
    _recv!.listen((msg) {
      if (msg is Map) {
        final type = msg['type'];
        switch (type) {
          case 'ready':
            _isoSend = msg['sendPort'] as SendPort;
          case 'input':
            {
              final list = (msg['devices'] as List<VoipDevice>).toList();
              sl.get<VoipService>().setInputDevices(list);
            }
          case 'output':
            {
              final list = (msg['devices'] as List<VoipDevice>).toList();
              sl.get<VoipService>().setOutputDevices(list);
            }
          case 'error':
            _logger.severe('Vivox isolate error: ${msg['message']}');
        }
      }
    });
  }

  @override
  void dispose() {
    try {
      _isoSend?.send({'cmd': 'shutdown'});
    } catch (_) {}
    _isoSend = null;

    _recv?.close();
    _recv = null;

    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;

    super.dispose();
  }
}

// The Vivox isolate entry point and FFI code has been moved to a 
// platform-specific implementation file to avoid loading FFI types on Linux.
// See vivox_sdk_service_windows.dart for the Windows implementation.

extension MoveElement<T> on List<T> {
  void move(int from, int to) {
    RangeError.checkValidIndex(from, this, 'from', length);
    RangeError.checkValidIndex(to, this, 'to', length);
    final element = this[from];
    if (from < to) {
      setRange(from, to, this, from + 1);
    } else {
      setRange(to + 1, from + 1, this, to);
    }
    this[to] = element;
  }
}
