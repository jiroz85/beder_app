/// Amharic Fidel Normalizer Service
/// Normalizes interchangeable Ge'ez characters for fuzzy search
/// This allows searching "አበበ" to find "ዐበበ" and vice versa
class AmharicNormalizer {
  /// Normalization map for interchangeable Ge'ez characters
  static const Map<String, String> normalizationMap = {
    // Group 1: Ha (ሀ, ሐ, ኀ) - All map to ሀ
    'ሀ': 'ሀ',
    'ሐ': 'ሀ',
    'ኀ': 'ሀ',
    
    // Group 2: Se (ሰ, ሠ) - All map to ሰ
    'ሰ': 'ሰ',
    'ሠ': 'ሰ',
    
    // Group 3: A (አ, ዐ) - All map to አ
    'አ': 'አ',
    'ዐ': 'አ',
    
    // Group 4: Tse (ጸ, ፀ) - All map to ጸ
    'ጸ': 'ጸ',
    'ፀ': 'ጸ',
  };

  /// Normalize a string by replacing interchangeable characters
  static String normalize(String input) {
    String normalized = '';
    for (int i = 0; i < input.length; i++) {
      final char = input[i];
      normalized += normalizationMap[char] ?? char;
    }
    return normalized;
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
  /// This handles more complex patterns like suffix variations
  static String extendedNormalize(String input) {
    // First apply basic character normalization
    String result = normalize(input);
    
    // Common suffix variations (optional: could be expanded)
    // For now, we'll keep it simple with character normalization only
    
    return result;
  }

  /// Normalize a customer name for search indexing
  /// This should be called when storing or searching customer names
  static String normalizeName(String name) {
    return normalize(name.toLowerCase());
  }
}
