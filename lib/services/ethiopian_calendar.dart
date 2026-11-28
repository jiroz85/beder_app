/// Ethiopian Calendar Service
/// Converts between Gregorian Calendar (G.C.) and Ethiopian Calendar (E.C.)
/// The Ethiopian calendar has 13 months: 12 months of 30 days each, plus Pagume (13th month) of 5 or 6 days
class EthiopianCalendar {
  /// Ethiopian month names in Amharic
  static const List<String> amharicMonths = [
    'Meskerem', // መስከረም
    'Tikimt',   // ጥቅምት
    'Hidar',    // ኅዳር
    'Tahsas',   // ታኅሣሥ
    'Tir',      // ጥር
    'Yekatit',  // የካቲት
    'Megabit',  // መጋቢት
    'Miazia',   // ሚያዝያ
    'Genbot',   // ግንቦት
    'Sene',     // ሰኔ
    'Hamle',    // ሐምሌ
    'Nehase',   // ነሐሴ
    'Pagume',   // ጳጉሜ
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
    'Bitooteessa',
    'Elba',
    'Waxabajjii',
    'Caamsaa',
    'Waxabajjii',
    'Bitootessa',
    'Pagume',
  ];

  /// Convert Gregorian date to Ethiopian date
  /// Returns [month, day, year] in Ethiopian calendar
  static List<int> toEthiopian(DateTime gregorianDate) {
    // Ethiopian New Year is September 11 (or 12 in leap years)
    // We'll use a simplified conversion algorithm
    
    // Calculate days since Ethiopian epoch (August 29, 8 CE in Julian calendar)
    final jd = _julianDay(gregorianDate);
    final ethiopianEpoch = _julianDay(DateTime(8, 8, 29));
    final daysSinceEpoch = jd - ethiopianEpoch;
    
    // Ethiopian calendar has 365 days normally, 366 in leap years
    // 4-year cycle: 365, 365, 365, 366
    final fourYearCycle = 1461; // 4 * 365 + 1
    final cycles = daysSinceEpoch ~/ fourYearCycle;
    final remainingDays = daysSinceEpoch % fourYearCycle;
    
    // Calculate year
    final year = cycles * 4 + 1;
    
    // Calculate month and day
    final monthLengths = [31, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 5];
    int ethiopianYear = year;
    int dayOfYear = remainingDays;
    
    // Adjust for leap year in Ethiopian calendar
    if (dayOfYear >= 366) {
      ethiopianYear++;
      dayOfYear -= 366;
    }
    
    // Determine if this is a leap year (Ethiopian leap year is every 4 years without exception)
    final isLeapYear = ethiopianYear % 4 == 3;
    
    // Find month and day
    int month = 0;
    int day = dayOfYear;
    
    for (int i = 0; i < 12; i++) {
      if (day < monthLengths[i]) {
        month = i + 1;
        break;
      }
      day -= monthLengths[i];
    }
    
    // Handle Pagume (13th month)
    if (month == 0) {
      month = 13;
      day = dayOfYear;
      if (isLeapYear && day > 6) {
        day = 6;
      }
    }
    
    return [month, day, ethiopianYear];
  }

  /// Convert Ethiopian date to Gregorian date
  static DateTime fromEthiopian(int month, int day, int year) {
    // Simplified conversion (inverse of toEthiopian)
    // Ethiopian epoch: August 29, 8 CE
    final ethiopianEpoch = DateTime(8, 8, 29);
    
    // Calculate days from Ethiopian epoch
    final cycles = (year - 1) ~/ 4;
    final yearsInCycle = (year - 1) % 4;
    final daysFromEpoch = cycles * 1461 + yearsInCycle * 365;
    
    // Add days for months
    final monthLengths = [31, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 5];
    final isLeapYear = year % 4 == 3;
    
    int dayOfYear = 0;
    for (int i = 0; i < month - 1; i++) {
      dayOfYear += monthLengths[i];
    }
    dayOfYear += day - 1;
    
    // Add leap day if needed
    if (yearsInCycle == 3 && dayOfYear > 365) {
      dayOfYear--;
    }
    
    final totalDays = daysFromEpoch + dayOfYear;
    
    // Convert back to Gregorian
    return ethiopianEpoch.add(Duration(days: totalDays));
  }

  /// Format date in Ethiopian calendar
  static String formatEthiopian(DateTime gregorianDate, {String language = 'en'}) {
    final ethiopian = toEthiopian(gregorianDate);
    final month = ethiopian[0];
    final day = ethiopian[1];
    final year = ethiopian[2];
    
    final monthNames = language == 'am' ? amharicMonths : 
                       language == 'om' ? oromoMonths : englishMonths;
    
    final monthName = monthNames[month - 1];
    
    if (language == 'am') {
      return '$day $monthName $year';
    } else if (language == 'om') {
      return '$day $monthName $year';
    } else {
      return '$monthName $day, $year E.C.';
    }
  }

  /// Format date in Gregorian calendar
  static String formatGregorian(DateTime date, {String language = 'en'}) {
    final monthNames = language == 'am' ? 
      ['ጥር', 'የካቲት', 'መጋቢት', 'ሚያዝያ', 'ግንቦት', 'ሰኔ', 'ሐምሌ', 'ነሐሴ', 'መስከረም', 'ጥቅምት', 'ኅዳር', 'ታኅሣሥ'] :
      language == 'om' ?
      ['Amajjii', 'Guraandhala', 'Bitooteessa', 'Elba', 'Waxabajjii', 'Caamsaa', 'Waxabajjii', 'Bitootessa', 'Fulbaana', 'Onkololeessa', 'Sadaasa', 'Muddee'] :
      ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
    
    final monthName = monthNames[date.month - 1];
    
    if (language == 'am') {
      return '${date.day} $monthName ${date.year}';
    } else if (language == 'om') {
      return '$monthName ${date.day}, ${date.year}';
    } else {
      return '$monthName ${date.day}, ${date.year}';
    }
  }

  /// Calculate Julian Day Number
  static int _julianDay(DateTime date) {
    final year = date.year;
    final month = date.month;
    final day = date.day;
    
    final a = (14 - month) ~/ 12;
    final y = year + 4800 - a;
    final m = month + 12 * a - 3;
    
    return day + (153 * m + 2) ~/ 5 + 365 * y + y ~/ 4 - y ~/ 100 + y ~/ 400 - 32045;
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
