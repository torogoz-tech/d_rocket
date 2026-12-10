/// Parsed value of an HTTP `Retry-After` response header.
class RestRetryAfter {
  const RestRetryAfter({this.delay, this.date});

  final Duration? delay;
  final DateTime? date;

  static RestRetryAfter? parse(String? value) {
    if (value == null) return null;
    final String normalized = value.trim();
    if (normalized.isEmpty) return null;

    final int? seconds = int.tryParse(normalized);
    if (seconds != null && seconds >= 0) {
      return RestRetryAfter(delay: Duration(seconds: seconds));
    }

    final DateTime? date = _parseHttpDate(normalized);
    return date == null ? null : RestRetryAfter(date: date);
  }

  static DateTime? _parseHttpDate(String value) {
    final RegExpMatch? imfMatch = RegExp(
      r'^[A-Za-z]{3}, (\d{2}) ([A-Za-z]{3}) (\d{4}) '
      r'(\d{2}):(\d{2}):(\d{2}) GMT$',
    ).firstMatch(value);
    if (imfMatch != null) {
      return _buildDate(
        day: imfMatch.group(1)!,
        month: imfMatch.group(2)!,
        year: imfMatch.group(3)!,
        hour: imfMatch.group(4)!,
        minute: imfMatch.group(5)!,
        second: imfMatch.group(6)!,
      );
    }

    final RegExpMatch? rfc850Match = RegExp(
      r'^[A-Za-z]+, (\d{2})-([A-Za-z]{3})-(\d{2}) '
      r'(\d{2}):(\d{2}):(\d{2}) GMT$',
    ).firstMatch(value);
    if (rfc850Match != null) {
      final int? shortYear = int.tryParse(rfc850Match.group(3)!);
      if (shortYear == null) return null;
      final int year = shortYear >= 50 ? 1900 + shortYear : 2000 + shortYear;
      return _buildDate(
        day: rfc850Match.group(1)!,
        month: rfc850Match.group(2)!,
        year: '$year',
        hour: rfc850Match.group(4)!,
        minute: rfc850Match.group(5)!,
        second: rfc850Match.group(6)!,
      );
    }

    final RegExpMatch? asctimeMatch = RegExp(
      r'^[A-Za-z]{3} ([A-Za-z]{3})\s+(\d{1,2}) '
      r'(\d{2}):(\d{2}):(\d{2}) (\d{4})$',
    ).firstMatch(value);
    if (asctimeMatch == null) return null;
    return _buildDate(
      day: asctimeMatch.group(2)!,
      month: asctimeMatch.group(1)!,
      year: asctimeMatch.group(6)!,
      hour: asctimeMatch.group(3)!,
      minute: asctimeMatch.group(4)!,
      second: asctimeMatch.group(5)!,
    );
  }

  static DateTime? _buildDate({
    required String day,
    required String month,
    required String year,
    required String hour,
    required String minute,
    required String second,
  }) {
    final int? monthNumber = _months[month.toLowerCase()];
    final int? dayNumber = int.tryParse(day);
    final int? yearNumber = int.tryParse(year);
    final int? hourNumber = int.tryParse(hour);
    final int? minuteNumber = int.tryParse(minute);
    final int? secondNumber = int.tryParse(second);
    if (monthNumber == null ||
        dayNumber == null ||
        yearNumber == null ||
        hourNumber == null ||
        minuteNumber == null ||
        secondNumber == null ||
        hourNumber > 23 ||
        minuteNumber > 59 ||
        secondNumber > 59) {
      return null;
    }

    final DateTime date = DateTime.utc(
      yearNumber,
      monthNumber,
      dayNumber,
      hourNumber,
      minuteNumber,
      secondNumber,
    );
    return date.year == yearNumber &&
            date.month == monthNumber &&
            date.day == dayNumber &&
            date.hour == hourNumber &&
            date.minute == minuteNumber &&
            date.second == secondNumber
        ? date
        : null;
  }

  static const Map<String, int> _months = <String, int>{
    'jan': 1,
    'feb': 2,
    'mar': 3,
    'apr': 4,
    'may': 5,
    'jun': 6,
    'jul': 7,
    'aug': 8,
    'sep': 9,
    'oct': 10,
    'nov': 11,
    'dec': 12,
  };
}
