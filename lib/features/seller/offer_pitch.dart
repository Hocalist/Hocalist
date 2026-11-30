final _currencyAmount = RegExp(r'\$\s*\d+(?:,\d{3})*(?:\.\d{1,2}\b)?\b');
final _phoneCandidate = RegExp(r'\+?(?:\(\d{2,4}\)|\d)[\d().\s-]*\d');
final _northAmericanPhone = RegExp(
  r'(?<!\d)(?:\+?1[.\s-]*)?(?:\(\d{3}\)|\d{3})[.\s-]*\d{3}[.\s-]*\d{4}(?!\d)',
);
final _localPhone = RegExp(r'(?<!\d)\d{3}-\d{4}(?!\d)');
final _digits = RegExp(r'\d');
final _phoneGroups = RegExp(r'\d+');

const offerPitchPhoneError =
    'Remove the phone number and keep the conversation in Hocalist.';

bool offerPitchContainsPhone(String pitch) {
  final text = pitch.replaceAll(_currencyAmount, ' ');
  if (_northAmericanPhone.hasMatch(text) || _localPhone.hasMatch(text)) {
    return true;
  }
  for (final candidate in _phoneCandidate.allMatches(text)) {
    final number = candidate.group(0)!;
    final digits = _digits.allMatches(number).length;
    final groups = _phoneGroups
        .allMatches(number)
        .map((match) => match.group(0)!.length)
        .toList();
    if (groups.any((length) => length >= 10) ||
        (digits >= 8 && number.startsWith('+')) ||
        (digits >= 10 && groups.length == 3 && groups.last == 4) ||
        (digits >= 10 &&
            (number.contains('(') || groups.length == 4) &&
            groups.last == 4)) {
      return true;
    }
  }
  return false;
}
