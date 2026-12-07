/// Amharic Fidel Normalizer Service
/// Normalizes interchangeable Ge'ez characters across all 7 vowel orders
/// for fuzzy search (e.g. searching "አበበ" finds "ዐበበ" and "ሁሉ" finds "ሑሉ").
class AmharicNormalizer {
  /// Normalization map for interchangeable Ge'ez characters
  static const Map<String, String> normalizationMap = {
    // Group 1: Ha (ሀ, ሐ, ኀ) - 1st and 4th orders collapse phonetically in Amharic
    'ሃ': 'ሀ',
    'ሐ': 'ሀ',
    'ሑ': 'ሁ',
    'ሒ': 'ሂ',
    'ሓ': 'ሀ',
    'ሔ': 'ሄ',
    'ሕ': 'ህ',
    'ሖ': 'ሆ',
    'ሗ': 'ኋ',
    'ኀ': 'ሀ',
    'ኁ': 'ሁ',
    'ኂ': 'ሂ',
    'ኃ': 'ሀ',
    'ኄ': 'ሄ',
    'ኅ': 'ህ',
    'ኆ': 'ሆ',

    // Group 2: Se (ሰ, ሠ) - All map to ሰ series
    'ሠ': 'ሰ',
    'ሡ': 'ሱ',
    'ሢ': 'ሲ',
    'ሣ': 'ሳ',
    'ሤ': 'ሴ',
    'ሥ': 'ስ',
    'ሦ': 'ሶ',
    'ሧ': 'ሷ',

    // Group 3: A (አ, ዐ) - 1st and 4th orders collapse phonetically in Amharic
    'ኣ': 'አ',
    'ዐ': 'አ',
    'ዑ': 'ኡ',
    'ዒ': 'ኢ',
    'ዓ': 'አ',
    'ዔ': 'ኤ',
    'ዕ': 'እ',
    'ዖ': 'ኦ',

    // Group 4: Tse (ጸ, ፀ) - All map to ጸ series
    'ፀ': 'ጸ',
    'ፁ': 'ጹ',
    'ፂ': 'ጺ',
    'ፃ': 'ጻ',
    'ፄ': 'ጼ',
    'ፅ': 'ጽ',
    'ፆ': 'ጾ',
  };

  /// Normalize a string by replacing interchangeable characters
  static String normalize(String input) {
    final buffer = StringBuffer();
    for (int i = 0; i < input.length; i++) {
      final char = input[i];
      buffer.write(normalizationMap[char] ?? char);
    }
    return buffer.toString();
  }

  /// Check if a string contains Amharic characters
  static bool containsAmharic(String input) {
    // Amharic Unicode range: U+1200 to U+137F
    for (int i = 0; i < input.length; i++) {
      final codeUnit = input.codeUnitAt(i);
      if (codeUnit >= 0x1200 && codeUnit <= 0x137F) {
        return true;
      }
    }
    return false;
  }

  /// Perform fuzzy search - returns true if normalized query matches normalized target
  static bool fuzzyMatch(String query, String target) {
    final normalizedQuery = normalize(query.toLowerCase());
    final normalizedTarget = normalize(target.toLowerCase());
    return normalizedTarget.contains(normalizedQuery);
  }

  /// Extended normalization for common phonetic variations
  static String extendedNormalize(String input) {
    return normalize(input);
  }

  /// Normalize a customer name for search indexing
  static String normalizeName(String name) {
    return normalize(name.toLowerCase());
  }
}
