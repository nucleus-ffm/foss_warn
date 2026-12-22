import 'package:flutter_test/flutter_test.dart';
import 'package:foss_warn/extensions/string.dart';

void main() {
  group('splitAreaList', () {
    test('splits on commas', () {
      expect("Berlin, Potsdam".splitAreaList(), ["Berlin", "Potsdam"]);
    });

    test('splits on semicolons', () {
      expect("Berlin;Potsdam".splitAreaList(), ["Berlin", "Potsdam"]);
    });

    test('splits on a mix of commas and semicolons', () {
      expect("Berlin, Potsdam; Brandenburg an der Havel".splitAreaList(), [
        "Berlin",
        "Potsdam",
        "Brandenburg an der Havel",
      ]);
    });

    test('trims surrounding whitespace on every entry', () {
      expect("  Berlin  ;\tPotsdam\n".splitAreaList(), ["Berlin", "Potsdam"]);
    });

    test('keeps a single area without separators intact', () {
      expect("Berlin".splitAreaList(), ["Berlin"]);
    });

    test('drops empty entries from repeated or trailing separators', () {
      expect("Berlin,,Potsdam;".splitAreaList(), ["Berlin", "Potsdam"]);
    });

    test('returns an empty list for an empty or blank description', () {
      // The warning card shows a fallback label for an empty list, so no empty
      // string may survive here.
      expect("".splitAreaList(), isEmpty);
      expect("   ".splitAreaList(), isEmpty);
    });

    test('does not split on other punctuation', () {
      expect("Berlin (Mitte), Potsdam".splitAreaList(), [
        "Berlin (Mitte)",
        "Potsdam",
      ]);
    });
  });
}
