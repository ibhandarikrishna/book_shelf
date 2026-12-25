final _hindi = RegExp(r'[\u0900-\u097F]');

/// Whether [text] needs a voice that can read Hindi. Such a voice also reads
/// the English words that are common in Hindi sentences.
bool isHindi(String text) => _hindi.hasMatch(text);

/// Rewrites Hindi text the way a person would read it out loud.
String spokenHindi(String text) {
  var result = text.replaceAllMapped(
    RegExp('[०-९]'),
    (digit) => '${digit[0]!.codeUnitAt(0) - 0x966}',
  );
  for (final (pattern, spoken) in _shorthand) {
    result = result.replaceAllMapped(pattern, spoken);
  }
  return result
      .replaceAllMapped(_number, _sayNumber)
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAllMapped(RegExp(r' ([।,;?!])'), (match) => match[1]!)
      .trim();
}

final _shorthand = <(RegExp, String Function(Match))>[
  // verse numbers such as "॥ 12 ॥" are for the eye
  (RegExp(r'[।॥]\s*\d{1,4}\s*॥'), (_) => '। '),
  (RegExp('॥'), (_) => '। '),
  (RegExp(r'(^|[\s(“"])(डॉ|डा)\.'), (m) => '${m[1]}डॉक्टर '),
  (RegExp(r'(^|[\s(“"])पं\.'), (m) => '${m[1]}पंडित '),
  (RegExp(r'(^|[\s(“"])प्रो\.'), (m) => '${m[1]}प्रोफ़ेसर '),
  (RegExp(r'(^|[\s(“"])श्री\.'), (m) => '${m[1]}श्री '),
  (RegExp(r'(^|[\s(“"])पृ\.'), (m) => '${m[1]}पृष्ठ '),
  (RegExp(r'(^|[\s(“"])क्र\.'), (m) => '${m[1]}क्रमांक '),
  (RegExp(r'(^|[\s(“"])ई\.\s*पू\.'), (m) => '${m[1]}ईसा पूर्व '),
  (RegExp(r'(?:₹|रु\.|Rs\.?)\s*(\d[\d,.]*\d|\d)'), (m) => '${m[1]} रुपये'),
  (RegExp(r'(\d)\s*(?:रु\.|₹)'), (m) => '${m[1]} रुपये'),
  (RegExp(r'(\d)\s*%'), (m) => '${m[1]} प्रतिशत'),
  (RegExp(r'\s*&\s*'), (_) => ' और '),
  (RegExp('दुःख'), (_) => 'दुख'),
  (RegExp(r'\b(\d{1,2}):00\b(?:\s*बजे)?'), (m) => '${m[1]} बजे'),
  (
    RegExp(r'\b(\d{1,2}):(\d{2})\b(?:\s*बजे)?'),
    (m) => '${m[1]} बजकर ${m[2]} मिनट',
  ),
  // a line between words is a pause, inside a word pair it is silent
  (RegExp(r'\s+[-–—]+\s+|—'), (_) => ', '),
  (RegExp(r'(\d)\s*[-–]\s*(\d)'), (m) => '${m[1]} से ${m[2]}'),
  (
    RegExp(r'([\u0900-\u097F])[-–]\s*([\u0900-\u097F])'),
    (m) => '${m[1]} ${m[2]}',
  ),
  (RegExp(r'[•▪◦●■*†‡§]|\[\d{1,3}\]'), (_) => ' '),
];

/// A number, with commas or a decimal part, that is not part of a word such
/// as "MP3". An ending such as "वीं" may follow directly.
final _number = RegExp(r'(?<![A-Za-z\d])(\d[\d,]*)(?:\.(\d+))?(?![A-Za-z\d])');

String _sayNumber(Match match) {
  final digits = match[1]!.replaceAll(',', '');
  final comma = match[1]!.endsWith(',') ? ',' : '';
  final after = match[2];
  final value = int.tryParse(digits);
  // telephone numbers and codes are read digit by digit
  final whole =
      value == null ||
          digits.length > 11 ||
          digits.length > 1 && digits.startsWith('0')
      ? digits.split('').map((d) => _small[int.parse(d)]).join(' ')
      : hindiNumber(value, year: !match[1]!.contains(',') && after == null);
  if (after == null) return '$whole$comma';
  return '$whole दशमलव '
      '${after.split('').map((d) => _small[int.parse(d)]).join(' ')}';
}

/// [value] in Hindi words. As a [year], 1947 is nineteen hundred forty-seven.
String hindiNumber(int value, {bool year = false}) {
  if (value < 100) return _small[value];
  String withRest(int unit, String name) {
    final rest = value % unit;
    final head = '${hindiNumber(value ~/ unit)} $name';
    return rest == 0 ? head : '$head ${hindiNumber(rest)}';
  }

  if (value < 1000 || year && value >= 1100 && value < 2000) {
    return withRest(100, 'सौ');
  }
  if (value < 100000) return withRest(1000, 'हज़ार');
  if (value < 10000000) return withRest(100000, 'लाख');
  if (value < 1000000000) return withRest(10000000, 'करोड़');
  return withRest(1000000000, 'अरब');
}

/// Hindi has its own word for every number below a hundred.
final _small =
    'शून्य एक दो तीन चार पाँच छह सात आठ नौ '
            'दस ग्यारह बारह तेरह चौदह पंद्रह सोलह सत्रह अठारह उन्नीस '
            'बीस इक्कीस बाईस तेईस चौबीस पच्चीस छब्बीस सत्ताईस अट्ठाईस उनतीस '
            'तीस इकतीस बत्तीस तैंतीस चौंतीस पैंतीस छत्तीस सैंतीस अड़तीस उनतालीस '
            'चालीस इकतालीस बयालीस तैंतालीस चौवालीस पैंतालीस छियालीस सैंतालीस '
            'अड़तालीस उनचास '
            'पचास इक्यावन बावन तिरपन चौवन पचपन छप्पन सत्तावन अट्ठावन उनसठ '
            'साठ इकसठ बासठ तिरसठ चौंसठ पैंसठ छियासठ सड़सठ अड़सठ उनहत्तर '
            'सत्तर इकहत्तर बहत्तर तिहत्तर चौहत्तर पचहत्तर छिहत्तर सतहत्तर '
            'अठहत्तर उन्यासी '
            'अस्सी इक्यासी बयासी तिरासी चौरासी पचासी छियासी सत्तासी अट्ठासी '
            'नवासी '
            'नब्बे इक्यानवे बानवे तिरानवे चौरानवे पचानवे छियानवे सत्तानवे '
            'अट्ठानवे निन्यानवे'
        .split(' ');
