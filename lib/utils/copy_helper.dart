import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

Future<void> copyText(BuildContext context, String text) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await Clipboard.setData(ClipboardData(text: text));
    messenger
      ..clearSnackBars()
      ..showSnackBar(const SnackBar(content: Text('Response copied to clipboard')));
  } catch (_) {
    messenger
      ..clearSnackBars()
      ..showSnackBar(const SnackBar(content: Text('Could not copy the response.')));
  }
}