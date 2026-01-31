import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

/// Cross-platform helper for checking process privileges.
class ProcessHelper {
  ProcessHelper._();

  /// Returns true if the current process is running with elevated privileges
  /// (Administrator on Windows, root on Linux/macOS).
  static bool isRunningAsAdmin() {
    if (Platform.isWindows) {
      return _isWindowsAdmin();
    } else if (Platform.isLinux || Platform.isMacOS) {
      return _isPosixRoot();
    }
    return false;
  }

  // ===========================================================================
  // Windows Implementation
  // ===========================================================================

  static const _tokenElevation = 20;

  static bool _isWindowsAdmin() {
    final kernel32 = DynamicLibrary.open('kernel32.dll');
    final advapi32 = DynamicLibrary.open('advapi32.dll');

    // GetCurrentProcess
    final getCurrentProcess = kernel32.lookupFunction<
        IntPtr Function(),
        int Function()>('GetCurrentProcess');

    // OpenProcessToken
    final openProcessToken = advapi32.lookupFunction<
        Int32 Function(IntPtr, Uint32, Pointer<IntPtr>),
        int Function(int, int, Pointer<IntPtr>)>('OpenProcessToken');

    // GetTokenInformation
    final getTokenInformation = advapi32.lookupFunction<
        Int32 Function(IntPtr, Int32, Pointer<Void>, Uint32, Pointer<Uint32>),
        int Function(int, int, Pointer<Void>, int, Pointer<Uint32>)>(
      'GetTokenInformation',
    );

    // CloseHandle
    final closeHandle = kernel32.lookupFunction<
        Int32 Function(IntPtr),
        int Function(int)>('CloseHandle');

    const tokenQuery = 0x0008;

    final tokenHandle = calloc<IntPtr>();
    final elevation = calloc<Uint32>();
    final returnLength = calloc<Uint32>();

    try {
      if (openProcessToken(getCurrentProcess(), tokenQuery, tokenHandle) == 0) {
        return false;
      }

      if (getTokenInformation(
            tokenHandle.value,
            _tokenElevation,
            elevation.cast(),
            sizeOf<Uint32>(),
            returnLength,
          ) == 0) {
        return false;
      }

      return elevation.value != 0;
    } finally {
      if (tokenHandle.value != 0) {
        closeHandle(tokenHandle.value);
      }
      calloc
        ..free(tokenHandle)
        ..free(elevation)
        ..free(returnLength);
    }
  }

  // ===========================================================================
  // POSIX (Linux/macOS) Implementation
  // ===========================================================================

  static bool _isPosixRoot() {
    final lib = DynamicLibrary.open(
      Platform.isLinux ? 'libc.so.6' : 'libSystem.dylib',
    );

    // geteuid() returns effective user ID
    final geteuid = lib.lookupFunction<
        Uint32 Function(),
        int Function()>('geteuid');

    return geteuid() == 0;
  }
}
