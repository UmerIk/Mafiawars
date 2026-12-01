// Created by Hamza Ali on 2026-11-27.

/// The indexed value is written alongside the display name on profile saves.
String normalizeDisplayName(String name) => name.trim().toLowerCase();

/// Older profiles have only the original name, so try common casing variants.
Set<String> legacyDisplayNamePrefixes(String query) {
  final typed = query.trim();
  if (typed.isEmpty) return {};
  final normalized = normalizeDisplayName(typed);
  final titleCase = normalized.replaceAllMapped(
    RegExp(r'(^|[\s_-])([^\s_-])', unicode: true),
    (match) => '${match[1]}${match[2]!.toUpperCase()}',
  );
  return {typed, normalized, titleCase, normalized.toUpperCase()};
}

/// Firestore orders strings by UTF-8 bytes. The next Unicode prefix lets the
/// query use an exclusive upper bound without a sentinel inside the name range.
String? displayNamePrefixEnd(String prefix) {
  final codePoints = prefix.runes.toList();
  while (codePoints.isNotEmpty) {
    final last = codePoints.removeLast();
    if (last == 0x10FFFF) continue;
    codePoints.add(last == 0xD7FF ? 0xE000 : last + 1);
    return String.fromCharCodes(codePoints);
  }
  return null;
}
