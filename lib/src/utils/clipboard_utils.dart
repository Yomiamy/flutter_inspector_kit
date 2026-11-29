import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Copies [text] to the clipboard and reports the outcome in a SnackBar.
///
/// A clipboard that is unavailable (headless or restricted platforms) shows
/// a failure SnackBar instead of throwing. With no [ScaffoldMessenger] above
/// [context] the copy still happens, just without feedback.
Future<void> safeCopyToClipboard(BuildContext context, String text) async {
  // Looked up before the await: context may be unmounted once it returns.
  final messenger = ScaffoldMessenger.maybeOf(context);
  var message = 'Copied to clipboard';
  try {
    await Clipboard.setData(ClipboardData(text: text));
  } on Exception {
    message = 'Copy failed — clipboard unavailable';
  }
  // The messenger itself can be disposed while the clipboard call is pending.
  if (messenger != null && messenger.mounted) {
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }
}
