/// Turns recipe instruction text into numbered steps, one per paragraph:
///
///   1. Heat the oil in a pan.
///
///   2. Add the onion and cook for 5 minutes.
///
/// TheMealDB sends instructions as one blob, often with "STEP 1" lines or its
/// own numbering. This removes those headings and numbers, then numbers each
/// step. If the text is only one or two long paragraphs it is split into
/// sentences first. Running it on already formatted text gives the same result.
/// One step is returned as plain text, without a number.
String formatInstructions(String raw) {
  final text = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n').trim();
  if (text.isEmpty) return '';

  final heading = RegExp(r'^(step\s*)?\d+\s*[.:)\-]?$', caseSensitive: false);
  final prefix = RegExp(r'^(step\s*\d+\s*[.:)\-]?\s*|\d+\s*[.)]\s+)',
      caseSensitive: false);

  var steps = <String>[];
  for (final line in text.split('\n')) {
    final t = line.trim();
    if (t.isEmpty || heading.hasMatch(t)) continue; // "STEP 1", "2.", blank
    final cleaned = t.replaceFirst(prefix, '').trim();
    if (cleaned.isNotEmpty) steps.add(cleaned);
  }

  // A blob of one to three paragraphs reads better as sentence-sized steps.
  if (steps.length <= 3) {
    steps = [for (final s in steps) ..._sentences(s)];
  }

  if (steps.isEmpty) return '';
  if (steps.length == 1) return steps.first;
  return [
    for (var i = 0; i < steps.length; i++) '${i + 1}. ${steps[i]}',
  ].join('\n\n');
}

/// Splits one paragraph into sentences. A very short sentence ("Serve.") is
/// joined to the one before it. Decimals like 1.5 are not split.
List<String> _sentences(String paragraph) {
  final parts = paragraph.split(RegExp(r'(?<=[.!?])\s+(?=[A-Z0-9])'));
  final out = <String>[];
  for (final p in parts) {
    final t = p.trim();
    if (t.isEmpty) continue;
    if (out.isNotEmpty && t.length < 15) {
      out[out.length - 1] = '${out.last} $t';
    } else {
      out.add(t);
    }
  }
  return out;
}
