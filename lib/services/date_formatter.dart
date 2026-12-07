import 'package:shared_preferences/shared_preferences.dart';
import 'ethiopian_calendar.dart';

/// Date Formatter Service
/// Formats dates based on user's calendar preference (Ethiopian or Gregorian)
class DateFormatter {
  /// Format a date according to user's calendar preference
  static Future<String> formatDate(DateTime date, {String language = 'en'}) async {
    final prefs = await SharedPreferences.getInstance();
    final useEthiopian = prefs.getBool('use_ethiopian_calendar') ?? false;
    return formatDateSync(date, useEthiopian, language: language);
  }

  /// Format a date synchronously (use when you already know the preference)
  static String formatDateSync(
    DateTime date,
    bool useEthiopian, {
    String language = 'en',
  }) {
    if (useEthiopian) {
      return EthiopianCalendar.formatEthiopian(date, language: language);
    } else {
      return EthiopianCalendar.formatGregorian(date, language: language);
    }
  }

  /// Get short date format (for transaction lists)
  static Future<String> formatShortDate(DateTime date, {String language = 'en'}) async {
    final prefs = await SharedPreferences.getInstance();
    final useEthiopian = prefs.getBool('use_ethiopian_calendar') ?? false;
    return formatShortDateSync(date, useEthiopian, language: language);
  }

  /// Synchronous short date format
  static String formatShortDateSync(
    DateTime date,
    bool useEthiopian, {
    String language = 'en',
  }) {
    if (useEthiopian) {
      final ethiopian = EthiopianCalendar.toEthiopian(date);
      final month = ethiopian[0];
      final day = ethiopian[1];
      final year = ethiopian[2];

      final monthNames = language == 'am'
          ? EthiopianCalendar.amharicMonths
          : language == 'om'
              ? EthiopianCalendar.oromoMonths
              : EthiopianCalendar.englishMonths;

      final monthName = monthNames[month - 1];
      if (language == 'en') {
        final abbr = monthName.length > 3 ? monthName.substring(0, 3) : monthName;
        return '$abbr $day, $year';
      }
      return '$day $monthName $year';
    } else {
      final monthNames = language == 'am'
          ? EthiopianCalendar.gregorianAmharicMonths
          : language == 'om'
              ? EthiopianCalendar.gregorianOromoMonths
              : EthiopianCalendar.gregorianEnglishMonths;

      final monthName = monthNames[date.month - 1];
      if (language == 'en') {
        final abbr = monthName.length > 3 ? monthName.substring(0, 3) : monthName;
        return '$abbr ${date.day}, ${date.year}';
      }
      return '$monthName ${date.day}, ${date.year}';
    }
  }

  /// Format a date for display in transactions (ISO date string to formatted)
  static Future<String> formatIsoDate(String isoDate, {String language = 'en'}) async {
    final date = DateTime.parse(isoDate);
    return formatDate(date, language: language);
  }
}
