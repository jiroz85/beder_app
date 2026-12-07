/// Ethiopian Calendar Service
/// Converts between Gregorian Calendar (G.C.) and Ethiopian Calendar (E.C.)
/// The Ethiopian calendar has 13 months: 12 months of 30 days each, plus Pagume (13th month) of 5 or 6 days.
class EthiopianCalendar {
  static const int _ethiopianEpochOffset = 1723856;

  /// Ethiopian month names in Amharic
  static const List<String> amharicMonths = [
    'መስከረም',
    'ጥቅምት',
    'ኅዳር',
    'ታኅሣሥ',
    'ጥር',
    'የካቲት',
    'መጋቢት',
    'ሚያዝያ',
    'ግንቦት',
    'ሰኔ',
    'ሐምሌ',
    'ነሐሴ',
    'ጳጉሜ',
  ];

  /// Ethiopian month names in English
  static const List<String> englishMonths = [
    'Meskerem',
    'Tikimt',
    'Hidar',
    'Tahsas',
    'Tir',
    'Yekatit',
    'Megabit',
    'Miazia',
    'Genbot',
    'Sene',
    'Hamle',
    'Nehase',
    'Pagume',
  ];

  /// Ethiopian month names in Afaan Oromo
  static const List<String> oromoMonths = [
    'Fulbaana',
    'Onkololeessa',
    'Sadaasa',
    'Muddee',
    'Amajjii',
    'Guraandhala',
    'Bitootessa',
    'Ebla',
    'Caamsaa',
    'Waxabajjii',
    'Adoolessa',
    'Hagayya',
    'Qaammee',
  ];

  /// Gregorian month names by language (January .. December)
  static const List<String> gregorianAmharicMonths = [
    'ጃንዋሪ',
    'ፌብሩዋሪ',
    'ማርች',
    'ኤፕሪል',
    'ሜይ',
    'ጁን',
    'ጁላይ',
    'ኦገስት',
    'ሴፕቴምበር',
    'ኦክቶበር',
    'ኖቬምበር',
    'ዲሴምበር',
  ];

  static const List<String> gregorianOromoMonths = [
    'Amajjii',
    'Guraandhala',
    'Bitootessa',
    'Ebla',
    'Caamsaa',
    'Waxabajjii',
    'Adoolessa',
    'Hagayya',
    'Fulbaana',
    'Onkololeessa',
    'Sadaasa',
    'Muddee',
  ];

  static const List<String> gregorianEnglishMonths = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  /// Convert Gregorian date to Ethiopian date.
  /// Returns [month, day, year] in Ethiopian calendar.
  static List<int> toEthiopian(DateTime gregorianDate) {
    final jdn = _julianDay(gregorianDate);
    final r = (jdn - _ethiopianEpochOffset) % 1461;
    final n = (r % 365) + 365 * (r ~/ 1460);

    final year = 4 * ((jdn - _ethiopianEpochOffset) ~/ 1461) +
        (r ~/ 365) -
        (r ~/ 1460);
    final month = (n ~/ 30) + 1;
    final day = (n % 30) + 1;

    return [month, day, year];
  }

  /// Convert Ethiopian date to Gregorian date.
  static DateTime fromEthiopian(int month, int day, int year) {
    final jdn = _ethiopianEpochOffset +
        365 +
        365 * (year - 1) +
        (year ~/ 4) +
        30 * (month - 1) +
        day -
        1;
    return _julianDayToGregorian(jdn);
  }

  /// Format date in Ethiopian calendar
  static String formatEthiopian(DateTime gregorianDate, {String language = 'en'}) {
    final ethiopian = toEthiopian(gregorianDate);
    final month = ethiopian[0];
    final day = ethiopian[1];
    final year = ethiopian[2];

    final monthNames = language == 'am'
        ? amharicMonths
        : language == 'om'
            ? oromoMonths
            : englishMonths;

    final monthName = monthNames[month - 1];

    if (language == 'am') {
      return '$day $monthName $year ዓ.ም';
    } else if (language == 'om') {
      return '$day $monthName $year';
    } else {
      return '$monthName $day, $year E.C.';
    }
  }

  /// Format date in Gregorian calendar
  static String formatGregorian(DateTime date, {String language = 'en'}) {
    final monthNames = language == 'am'
        ? gregorianAmharicMonths
        : language == 'om'
            ? gregorianOromoMonths
            : gregorianEnglishMonths;

    final monthName = monthNames[date.month - 1];

    if (language == 'am') {
      return '${date.day} $monthName ${date.year}';
    } else {
      return '$monthName ${date.day}, ${date.year}';
    }
  }

  /// Calculate Julian Day Number from Gregorian date
  static int _julianDay(DateTime date) {
    final year = date.year;
    final month = date.month;
    final day = date.day;

    final a = (14 - month) ~/ 12;
    final y = year + 4800 - a;
    final m = month + 12 * a - 3;

    return day +
        (153 * m + 2) ~/ 5 +
        365 * y +
        y ~/ 4 -
        y ~/ 100 +
        y ~/ 400 -
        32045;
  }

  /// Convert Julian Day Number back to Gregorian DateTime
  static DateTime _julianDayToGregorian(int jdn) {
    int l = jdn + 68569;
    final int n = (4 * l) ~/ 146097;
    l = l - (146097 * n + 3) ~/ 4;
    final int i = (4000 * (l + 1)) ~/ 1461001;
    l = l - (1461 * i) ~/ 4 + 31;
    final int j = (80 * l) ~/ 2447;
    final int day = l - (2447 * j) ~/ 80;
    l = j ~/ 11;
    final int month = j + 2 - 12 * l;
    final int year = 100 * (n - 49) + i + l;

    return DateTime(year, month, day);
  }

  /// Check if Ethiopian year is a leap year
  static bool isEthiopianLeapYear(int year) {
    return year % 4 == 3;
  }

  /// Get number of days in Ethiopian month
  static int daysInEthiopianMonth(int month, int year) {
    if (month < 13) {
      return 30; // All first 12 months have 30 days
    }
    // Pagume (13th month)
    return isEthiopianLeapYear(year) ? 6 : 5;
  }
}
