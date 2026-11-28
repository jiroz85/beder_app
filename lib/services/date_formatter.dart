import 'package:shared_preferences/shared_preferences.dart';
import 'ethiopian_calendar.dart';

/// Date Formatter Service
/// Formats dates based on user's calendar preference (Ethiopian or Gregorian)
class DateFormatter {
  /// Format a date according to user's calendar preference
  static Future<String> formatDate(DateTime date, {String language = 'en'}) async {
    final prefs = await SharedPreferences.getInstance();
    final useEthiopian = prefs.getBool('use_ethiopian_calendar') ?? false;
    
    if (useEthiopian) {
      return EthiopianCalendar.formatEthiopian(date, language: language);
    } else {
      return EthiopianCalendar.formatGregorian(date, language: language);
    }
  }

  /// Format a date synchronously (use when you already know the preference)
  static String formatDateSync(DateTime date, bool useEthiopian, {String language = 'en'}) {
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
    
    if (useEthiopian) {
      final ethiopian = EthiopianCalendar.toEthiopian(date);
      final month = ethiopian[0];
      final day = ethiopian[1];
      final year = ethiopian[2];
      
      final monthNames = language == 'am' ? EthiopianCalendar.amharicMonths : 
                         language == 'om' ? EthiopianCalendar.oromoMonths : 
                         EthiopianCalendar.englishMonths;
      
      return '${monthNames[month - 1].substring(0, 3)} $day, $year';
    } else {
      final monthNames = language == 'am' ? 
        ['ጥር', 'የካቲት', 'መጋቢት', 'ሚያዝያ', 'ግንቦት', 'ሰኔ', 'ሐምሌ', 'ነሐሴ', 'መስከረም', 'ጥቅምት', 'ኅዳር', 'ታኅሣሥ'] :
        language == 'om' ?
        ['Amajjii', 'Guraandhala', 'Bitooteessa', 'Elba', 'Waxabajjii', 'Caamsaa', 'Waxabajjii', 'Bitootessa', 'Fulbaana', 'Onkololeessa', 'Sadaasa', 'Muddee'] :
        ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      
      return '${monthNames[date.month - 1]} ${date.day}, ${date.year}';
    }
  }

  /// Format a date for display in transactions (ISO date string to formatted)
  static Future<String> formatIsoDate(String isoDate, {String language = 'en'}) async {
    final date = DateTime.parse(isoDate);
    return formatDate(date, language: language);
  }
}
