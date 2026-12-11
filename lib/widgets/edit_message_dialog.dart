import 'package:material_ui/material_ui.dart';

Future<String?> showEditMessageDialog(
    BuildContext context, {
      required String initialText,
      required bool willRemoveLater,
    }) {
  return showDialog<String>(
    context: context,
    builder: (_) => _EditMessageDialog(
      initialText: initialText,
      willRemoveLater: willRemoveLater,
    ),
  );
}

class _EditMessageDialog extends StatefulWidget {
  const _EditMessageDialog({
    required this.initialText,
    required this.willRemoveLater,
  });

  final String initialText;
  final bool willRemoveLater;

  @override
  State<_EditMessageDialog> createState() => _EditMessageDialogState();
}

class _EditMessageDialogState extends State<_EditMessageDialog> {
  late final TextEditingController _controller =
  TextEditingController(text: widget.initialText);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit question'),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _controller,
              autofocus: true,
              minLines: 1,
              maxLines: 6,
            ),
            if (widget.willRemoveLater) ...[
              const SizedBox(height: 12),
              const Text(
                'Messages after this question will be replaced by a new answer.',
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Send')),
      ],
    );
  }
}