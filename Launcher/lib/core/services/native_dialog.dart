import 'dart:io';

/// Cross-platform native dialogs for critical errors before Flutter is initialized.
/// 
/// On Windows, uses PowerShell MessageBox.
/// On Linux, falls back to stderr output (zenity could be added if available).
/// On macOS, falls back to stderr output.

void showWebViewDialog() {
  const title = 'WebView Error';
  // Use runtime check instead of const for platform-specific message
  final message = Platform.isWindows
      ? 'WebView2 is required to run this application. Please install it from https://go.microsoft.com/fwlink/?linkid=2135547'
      : 'WebView is not available. Please ensure WebKitGTK is installed.';

  if (Platform.isWindows) {
    _showWindowsMessageBox(title, message);
  } else {
    _showStderrMessage(title, message);
  }
}

void showRustLibMissingDialog() {
  const title = 'Native Library Missing';
  const message =
      'The required native library is missing. This can be caused by antivirus software removing the file. Please exclude the application from your antivirus and reinstall.';

  if (Platform.isWindows) {
    _showWindowsMessageBox(title, message);
  } else {
    _showStderrMessage(title, message);
  }
}

void _showStderrMessage(String title, String message) {
  stderr.writeln('[$title] $message');
}

// Windows-specific implementation using PowerShell
void _showWindowsMessageBox(String title, String message) {
  if (!Platform.isWindows) return;

  try {
    Process.runSync('powershell', [
      '-Command',
      '[System.Windows.Forms.MessageBox]::Show("$message", "$title", "OK", "Error")',
    ]);
  } catch (_) {
    // Fallback to stderr if PowerShell fails
    _showStderrMessage(title, message);
  }
}