import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

/// Cross-platform disk space information helper.
class DiskHelper {
  DiskHelper._();

  static DiskInfo getDiskInfo(String path) {
    if (Platform.isWindows) {
      return _getWindowsDiskInfo(path);
    } else if (Platform.isLinux || Platform.isMacOS) {
      return _getPosixDiskInfo(path);
    }
    throw UnsupportedError('Unsupported platform: ${Platform.operatingSystem}');
  }

  // ===========================================================================
  // Windows Implementation
  // ===========================================================================

  static DiskInfo _getWindowsDiskInfo(String path) {
    final drive = path.substring(0, 3);
    final driveInfo = _getWindowsDiskSpaceInfo(drive);
    return DiskInfo(drive, driveInfo.$1, driveInfo.$2);
  }

  static DynamicLibrary? _kernel32;
  static DynamicLibrary get _getKernel32 {
    _kernel32 ??= DynamicLibrary.open('kernel32.dll');
    return _kernel32!;
  }

  static (int, int) _getWindowsDiskSpaceInfo(String drive) {
    // GetDiskFreeSpaceExW signature
    final getDiskFreeSpaceEx = _getKernel32.lookupFunction<
        Int32 Function(
          Pointer<Utf16>,
          Pointer<Uint64>,
          Pointer<Uint64>,
          Pointer<Uint64>,
        ),
        int Function(
          Pointer<Utf16>,
          Pointer<Uint64>,
          Pointer<Uint64>,
          Pointer<Uint64>,
        )>('GetDiskFreeSpaceExW');

    final drivePtr = drive.toNativeUtf16();
    final freeBytesAvailable = calloc<Uint64>();
    final totalNumberOfBytes = calloc<Uint64>();
    final totalNumberOfFreeBytes = calloc<Uint64>();

    final result = getDiskFreeSpaceEx(
      drivePtr,
      freeBytesAvailable,
      totalNumberOfBytes,
      totalNumberOfFreeBytes,
    );

    var freeSpace = 0;
    var totalSpace = 0;
    if (result != 0) {
      freeSpace = freeBytesAvailable.value;
      totalSpace = totalNumberOfBytes.value;
    }

    calloc.free(drivePtr);
    calloc.free(freeBytesAvailable);
    calloc.free(totalNumberOfBytes);
    calloc.free(totalNumberOfFreeBytes);

    return (totalSpace, freeSpace);
  }

  // ===========================================================================
  // POSIX (Linux/macOS) Implementation using statvfs
  // ===========================================================================

  static DiskInfo _getPosixDiskInfo(String path) {
    final lib = DynamicLibrary.open(
      Platform.isLinux ? 'libc.so.6' : 'libSystem.dylib',
    );

    // statvfs struct layout (Linux x86_64):
    // - f_bsize: unsigned long (8 bytes)
    // - f_frsize: unsigned long (8 bytes)  
    // - f_blocks: fsblkcnt_t (8 bytes)
    // - f_bfree: fsblkcnt_t (8 bytes)
    // - f_bavail: fsblkcnt_t (8 bytes)
    // ... (rest not needed)
    // Total struct size is typically 112 bytes on Linux x86_64
    const statvfsStructSize = 112;

    final statvfs = lib.lookupFunction<
        Int32 Function(Pointer<Utf8>, Pointer<Void>),
        int Function(Pointer<Utf8>, Pointer<Void>)>('statvfs');

    final pathPtr = path.toNativeUtf8();
    final statBuf = calloc.allocate<Uint8>(statvfsStructSize);

    final result = statvfs(pathPtr, statBuf.cast());

    var totalSpace = 0;
    var freeSpace = 0;

    if (result == 0) {
      // Read struct fields (8-byte unsigned longs on x86_64)
      final data = statBuf.cast<Uint64>();
      final blockSize = data[0]; // f_bsize
      final fragmentSize = data[1]; // f_frsize (use this for calculations)
      final totalBlocks = data[2]; // f_blocks
      final freeBlocks = data[3]; // f_bfree
      final availableBlocks = data[4]; // f_bavail

      // Use fragment size (f_frsize) as recommended for space calculations
      final effectiveBlockSize = fragmentSize > 0 ? fragmentSize : blockSize;
      totalSpace = totalBlocks * effectiveBlockSize;
      freeSpace = availableBlocks * effectiveBlockSize; // Available to non-root
    }

    calloc.free(pathPtr);
    calloc.free(statBuf);

    return DiskInfo(path, totalSpace, freeSpace);
  }
}

class DiskInfo {
  DiskInfo(this.path, this.totalSpace, this.freeSpace);

  final String path;
  final int totalSpace;
  final int freeSpace;
}
