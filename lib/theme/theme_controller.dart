import 'package:material_ui/material_ui.dart';

final ValueNotifier<ThemeMode> themeMode = ValueNotifier(ThemeMode.dark);

const double minMessageFontSize = 12;
const double maxMessageFontSize = 28;

final ValueNotifier<double> messageFontSize = ValueNotifier(16);

void changeMessageFontSize(double delta) {
  messageFontSize.value = (messageFontSize.value + delta)
      .clamp(minMessageFontSize, maxMessageFontSize)
      .toDouble();
}

class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: isDark ? 'Switch to light theme' : 'Switch to dark theme',
      icon: Icon(
        isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
      ),
      onPressed: () =>
      themeMode.value = isDark ? ThemeMode.light : ThemeMode.dark,
    );
  }
}