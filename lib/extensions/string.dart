extension StringAreaDescription on String {
  static final RegExp _separator = RegExp(r"[,;]");

  /// CAP authors separate the names in `areaDesc` with either "," or ";",
  /// sometimes followed by whitespace. Blank entries are dropped so callers can
  /// rely on every element being a non-empty area name.
  List<String> splitAreaList() {
    return split(_separator)
        .map((String area) => area.trim())
        .where((String area) => area.isNotEmpty)
        .toList();
  }
}
