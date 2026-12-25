import 'spoken_hindi.dart';

/// Rewrites text the way a person would read it out loud. Printed shorthand
/// and capitals confuse a voice that reads exactly what it sees.
String spokenText(String text) {
  if (isHindi(text)) return spokenHindi(text);
  var result = text;
  for (final (pattern, spoken) in _shorthand) {
    result = result.replaceAllMapped(pattern, spoken);
  }
  result = result.replaceAll(RegExp(r'\s+'), ' ').trim();
  final letters = result.replaceAll(RegExp(r'[^\p{L}]', unicode: true), '');
  final allCapitals = letters.length > 4 && letters == letters.toUpperCase();
  return result.replaceAllMapped(_capitals, (match) {
    final word = match[0]!;
    // NASA and XIV stay as they are, unless the whole line is in capitals
    if (_roman.hasMatch(word) || !allCapitals && word.length < 6) return word;
    return word[0] + word.substring(1).toLowerCase();
  });
}

final _capitals = RegExp(r'\p{Lu}[\p{Lu}’]+(?!\p{Ll})', unicode: true);
final _roman = RegExp(r'^(XC|XL|L?X{0,3})(IX|IV|V?I{0,3})$');

final _shorthand = <(RegExp, String Function(Match))>[
  (RegExp(r'\bvs\.?(?=\s)'), (_) => 'versus'),
  (RegExp(r'\be\.g\.,?'), (_) => 'for example,'),
  (RegExp(r'\bi\.e\.,?'), (_) => 'that is,'),
  (RegExp(r'\bFigs?\.\s*(?=\d)'), (_) => 'Figure '),
  (RegExp(r'\bCh\.\s*(?=\d)'), (_) => 'Chapter '),
  (RegExp(r'\bVol\.\s*(?=[\dIVX])'), (_) => 'Volume '),
  (RegExp(r'\bNo\.\s*(?=\d)'), (_) => 'Number '),
  (RegExp(r'\bpp\.\s*(?=\d)'), (_) => 'pages '),
  (RegExp(r'\bp\.\s*(?=\d)'), (_) => 'page '),
  (RegExp(r'(\d)\s*%'), (match) => '${match[1]} percent'),
  (RegExp(r'\s&\s'), (_) => ' and '),
  // footnote marks and bullets are not words
  (RegExp(r'[•▪◦●■*†‡§]|\[\d{1,3}\]'), (_) => ' '),
];
