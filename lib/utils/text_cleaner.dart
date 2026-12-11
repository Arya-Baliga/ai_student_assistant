
String cleanAnswerText(String text) {
  var result = text.replaceAllMapped(
    RegExp(r'^([ \t]*)\*[ \t]+', multiLine: true),
        (m) => '${m[1]}• ',
  );
  result = result.replaceAllMapped(
    RegExp(r'\*\*(.+?)\*\*'),
        (m) => m[1]!,
  );
  result = result.replaceAllMapped(
    RegExp(r'(?<![\w*])\*(?=\S)(.+?)(?<=\S)\*(?![\w*])'),
        (m) => m[1]!,
  );
  return result.replaceAll('**', '');
}