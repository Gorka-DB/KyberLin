import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

/// Cross-platform environment variable management.
/// 
/// Libraries are lazily loaded to prevent crashes when running on
/// different platforms.
class ProcessEnv {
  ProcessEnv._();

  static void set(String name, String value) {
    if (Platform.isWindows) {
      WindowsEnv.set(name, value);
    } else if (Platform.isLinux) {
      LinuxEnv.set(name, value);
    } else if (Platform.isMacOS) {
      MacOSEnv.set(name, value);
    } else {
      throw Exception('Unsupported platform');
    }
  }

  static void delete(String name) {
    if (Platform.isWindows) {
      WindowsEnv.delete(name);
    } else if (Platform.isLinux) {
      LinuxEnv.delete(name);
    } else if (Platform.isMacOS) {
      MacOSEnv.delete(name);
    } else {
      throw Exception('Unsupported platform');
    }
  }
}

// =============================================================================
// Windows Environment
// =============================================================================

DynamicLibrary? _kernel32;
DynamicLibrary get _getKernel32 {
  _kernel32 ??= DynamicLibrary.open('kernel32.dll');
  return _kernel32!;
}

typedef _SetEnvNativeWin = Int32 Function(Pointer, Pointer);
typedef _SetEnvDartWin = int Function(Pointer, Pointer);

class WindowsEnv {
  WindowsEnv._();

  static int Function(Pointer, Pointer)? _setEnvFn;
  static int Function(Pointer, Pointer) get _setEnv {
    _setEnvFn ??= _getKernel32.lookupFunction<_SetEnvNativeWin, _SetEnvDartWin>(
      'SetEnvironmentVariableW',
    );
    return _setEnvFn!;
  }

  static void set(String name, String value) {
    final namePtr = name.toNativeUtf16();
    final valuePtr = value.toNativeUtf16();

    final result = _setEnv(namePtr, valuePtr);

    calloc.free(namePtr);
    calloc.free(valuePtr);

    if (result == 0) {
      throw Exception('Failed to set environment variable');
    }
  }

  static void delete(String name) {
    final namePtr = name.toNativeUtf16();

    final result = _setEnv(namePtr, nullptr);

    calloc.free(namePtr);

    if (result == 0) {
      throw Exception('Failed to delete environment variable');
    }
  }
}

// =============================================================================
// Linux Environment
// =============================================================================

DynamicLibrary? _libc;
DynamicLibrary get _getLibc {
  _libc ??= DynamicLibrary.open('libc.so.6');
  return _libc!;
}

typedef _SetEnvNativePosix = Int32 Function(Pointer<Utf8>, Pointer<Utf8>, Int32);
typedef _SetEnvDartPosix = int Function(Pointer<Utf8>, Pointer<Utf8>, int);
typedef _UnsetEnvNativePosix = Int32 Function(Pointer<Utf8>);
typedef _UnsetEnvDartPosix = int Function(Pointer<Utf8>);

class LinuxEnv {
  LinuxEnv._();

  static int Function(Pointer<Utf8>, Pointer<Utf8>, int)? _setEnvFn;
  static int Function(Pointer<Utf8>, Pointer<Utf8>, int) get _setEnv {
    _setEnvFn ??= _getLibc.lookupFunction<_SetEnvNativePosix, _SetEnvDartPosix>(
      'setenv',
    );
    return _setEnvFn!;
  }

  static int Function(Pointer<Utf8>)? _unsetEnvFn;
  static int Function(Pointer<Utf8>) get _unsetEnv {
    _unsetEnvFn ??= _getLibc.lookupFunction<_UnsetEnvNativePosix, _UnsetEnvDartPosix>(
      'unsetenv',
    );
    return _unsetEnvFn!;
  }

  static void set(String name, String value, {bool overwrite = true}) {
    final namePtr = name.toNativeUtf8();
    final valuePtr = value.toNativeUtf8();

    final result = _setEnv(namePtr, valuePtr, overwrite ? 1 : 0);

    calloc
      ..free(namePtr)
      ..free(valuePtr);

    if (result != 0) {
      throw Exception('Failed to set environment variable');
    }
  }

  static void delete(String name) {
    final namePtr = name.toNativeUtf8();

    final result = _unsetEnv(namePtr);

    calloc.free(namePtr);

    if (result != 0) {
      throw Exception('Failed to delete environment variable');
    }
  }
}

// =============================================================================
// macOS Environment
// =============================================================================

DynamicLibrary? _libSystem;
DynamicLibrary get _getLibSystem {
  _libSystem ??= DynamicLibrary.open('libSystem.dylib');
  return _libSystem!;
}

class MacOSEnv {
  MacOSEnv._();

  static int Function(Pointer<Utf8>, Pointer<Utf8>, int)? _setEnvFn;
  static int Function(Pointer<Utf8>, Pointer<Utf8>, int) get _setEnv {
    _setEnvFn ??= _getLibSystem.lookupFunction<_SetEnvNativePosix, _SetEnvDartPosix>(
      'setenv',
    );
    return _setEnvFn!;
  }

  static int Function(Pointer<Utf8>)? _unsetEnvFn;
  static int Function(Pointer<Utf8>) get _unsetEnv {
    _unsetEnvFn ??= _getLibSystem.lookupFunction<_UnsetEnvNativePosix, _UnsetEnvDartPosix>(
      'unsetenv',
    );
    return _unsetEnvFn!;
  }

  static void set(String name, String value, {bool overwrite = true}) {
    final namePtr = name.toNativeUtf8();
    final valuePtr = value.toNativeUtf8();

    final result = _setEnv(namePtr, valuePtr, overwrite ? 1 : 0);

    calloc
      ..free(namePtr)
      ..free(valuePtr);

    if (result != 0) {
      throw Exception('Failed to set environment variable');
    }
  }

  static void delete(String name) {
    final namePtr = name.toNativeUtf8();

    final result = _unsetEnv(namePtr);

    calloc.free(namePtr);

    if (result != 0) {
      throw Exception('Failed to delete environment variable');
    }
  }
}
