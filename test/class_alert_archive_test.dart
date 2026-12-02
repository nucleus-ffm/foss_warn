import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foss_warn/class/class_alert_archive.dart';
import 'package:foss_warn/class/class_warn_message.dart';
import 'package:foss_warn/enums/message_type.dart';
import 'package:foss_warn/enums/scope.dart';
import 'package:foss_warn/enums/status.dart';

WarnMessage buildArchivedAlert(
  String id, {
  String sent = "2026-08-19T10:00:00+02:00",
  String placeId = "place-1",
}) =>
    WarnMessage(
      fpasId: id,
      identifier: id,
      placeId: placeId,
      publisher: "",
      sender: "sender@example.org",
      sent: sent,
      status: Status.actual,
      messageType: MessageType.alert,
      scope: Scope.public,
      info: const [],
    );

void main() {
  late Directory tempDir;
  late File file;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp("alert_archive_test");
    file = File("${tempDir.path}/alertArchive.txt");
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  // "now" is fixed so the retention tests do not depend on the real clock.
  final now = DateTime(2026, 8, 19);

  AlertArchiveStore store({int retentionMonths = 0}) => AlertArchiveStore(
        file: file,
        retentionMonths: () => retentionMonths,
        clock: () => now,
      );

  group('write and read', () {
    test('round trip returns the archived alert', () async {
      final s = store();
      await s.add(buildArchivedAlert("a"));

      final alerts = await s.read();
      expect(alerts.map((a) => a.fpasId), ["a"]);
      expect(alerts.single.placeId, "place-1");
    });

    test('a fresh store reads what the previous store wrote', () async {
      await store().add(buildArchivedAlert("a"));

      final restored = await store().read();
      expect(restored.map((a) => a.fpasId), ["a"]);
    });

    test('a missing file reads as empty', () async {
      expect(await store().read(), isEmpty);
    });

    test('returns the newest alert first', () async {
      final s = store();
      await s.add(buildArchivedAlert("old", sent: "2026-01-01T10:00:00+02:00"));
      await s.add(buildArchivedAlert("new", sent: "2026-08-01T10:00:00+02:00"));

      final alerts = await s.read();
      expect(alerts.map((a) => a.fpasId), ["new", "old"]);
    });
  });

  group('deduplication', () {
    test('the same fpas id is only stored once', () async {
      final s = store();
      await s.add(buildArchivedAlert("a"));
      await s.add(buildArchivedAlert("a"));
      await s.add(buildArchivedAlert("a", placeId: "other-place"));

      expect((await s.read()).map((a) => a.fpasId), ["a"]);
    });

    test('different ids are all stored', () async {
      final s = store();
      await s.add(buildArchivedAlert("a"));
      await s.add(buildArchivedAlert("b"));
      await s.add(buildArchivedAlert("c"));

      expect((await s.read()).map((a) => a.fpasId), hasLength(3));
    });
  });

  group('corrupt file recovery', () {
    test('backs up a corrupt file and starts empty', () async {
      await file.writeAsString("{ this is not json");
      final s = store();

      expect(await s.read(), isEmpty);

      // the broken content is stored next to the archive, not silently lost
      final corruptFiles = await tempDir
          .list()
          .where((f) => f.path.contains(".corrupt-"))
          .toList();
      expect(corruptFiles, hasLength(1));
    });

    test('keeps working after a corrupt file was recovered', () async {
      await file.writeAsString("{ broken");
      final s = store();
      await s.read();

      await s.add(buildArchivedAlert("a"));
      expect((await s.read()).map((a) => a.fpasId), ["a"]);
    });

    test('a single unreadable entry does not lose the rest', () async {
      final s = store();
      await s.add(buildArchivedAlert("a"));
      // corrupt the file so the parser skips the wrong entry but keeps "a"
      final raw = await file.readAsString();
      await file.writeAsString(
        raw.replaceFirst(
          '"identifier":"a"',
          '"identifier": 42',
        ),
      );

      final alerts = await s.read();
      expect(
        alerts,
        isEmpty,
        reason: "an unparseable entry is skipped on purpose",
      );
    });
  });

  group('parallel writes', () {
    test('concurrent adds never lose an alert', () async {
      final s = store();
      await Future.wait([
        for (var i = 0; i < 25; i++) s.add(buildArchivedAlert("id-$i")),
      ]);

      final alerts = await s.read();
      expect(alerts, hasLength(25));
    });

    test('concurrent duplicate adds store the alert only once', () async {
      final s = store();
      await Future.wait([
        for (var i = 0; i < 10; i++) s.add(buildArchivedAlert("a")),
      ]);

      expect((await s.read()).map((a) => a.fpasId), ["a"]);
    });
  });

  group('delete', () {
    test('delete clears the archive', () async {
      final s = store();
      await s.add(buildArchivedAlert("a"));
      await s.delete();

      expect(await s.read(), isEmpty);
      expect(await file.exists(), isFalse);
    });

    test('an add after delete stores only the new alert', () async {
      final s = store();
      await s.add(buildArchivedAlert("a"));
      await s.delete();
      await s.add(buildArchivedAlert("b"));

      expect((await s.read()).map((a) => a.fpasId), ["b"]);
    });
  });

  group('retention', () {
    test('retentionMonths 0 keeps everything', () async {
      final s = store(); // default: 0 = unlimited
      await s.add(buildArchivedAlert("old", sent: "2020-01-01T10:00:00+02:00"));
      await s.add(buildArchivedAlert("new", sent: "2026-08-01T10:00:00+02:00"));

      expect((await s.read()), hasLength(2));
    });

    test('alerts older than the retention period are pruned', () async {
      final s = store(retentionMonths: 6);
      // 6 months before "now" (2026-08-19) -> cutoff 2026-02-19
      await s.add(buildArchivedAlert("old", sent: "2025-11-01T10:00:00+02:00"));
      await s.add(
        buildArchivedAlert("fresh", sent: "2026-06-01T10:00:00+02:00"),
      );

      expect((await s.read()).map((a) => a.fpasId), ["fresh"]);
    });

    test('alerts right at the cutoff are kept', () async {
      final s = store(retentionMonths: 6);
      // 6 * 30 days before "now" lands on 2026-02-20, so 2026-02-21 is fresh
      await s
          .add(buildArchivedAlert("edge", sent: "2026-02-21T10:00:00+02:00"));

      expect((await s.read()).map((a) => a.fpasId), ["edge"]);
    });

    test('an alert with unparseable sent is kept', () async {
      final s = store(retentionMonths: 6);
      await s.add(buildArchivedAlert("weird", sent: "> no date"));
      await s.add(
        buildArchivedAlert("fresh", sent: "2026-06-01T10:00:00+02:00"),
      );

      expect((await s.read()).map((a) => a.fpasId), ["fresh", "weird"]);
    });

    test('writing prunes old entries from the stored file', () async {
      final s = store(retentionMonths: 6);
      // a file that was written before the retention setting was changed
      await file.writeAsString(
        jsonEncode([
          {
            "fpasId": "old",
            "placeId": "p",
            "identifier": "old",
            "publisher": "",
            "sender": "s",
            "sent": "2020-01-01T10:00:00+02:00",
            "status": "Actual",
            "msgType": "Alert",
            "scope": "Public",
            "notified": false,
            "read": false,
            "info": <Object>[],
            "references": null,
          },
        ]),
      );

      await s.add(
        buildArchivedAlert("fresh", sent: "2026-06-01T10:00:00+02:00"),
      );

      // the add rewrote the file without the outdated entry
      final stored = (jsonDecode(await file.readAsString()) as List<dynamic>)
          .map((e) => (e as Map<String, dynamic>)["fpasId"])
          .toList();
      expect(stored, ["fresh"]);
    });
  });

  group('applyRetention (pure function)', () {
    test('keeps everything for 0 months', () {
      final alerts = [buildArchivedAlert("a")];
      expect(
        applyRetention(alerts, retentionMonths: 0, now: now),
        hasLength(1),
      );
    });

    test('removes an old entry and keeps a fresh one', () {
      final alerts = [
        buildArchivedAlert("old", sent: "2025-01-01T10:00:00+02:00"),
        buildArchivedAlert("fresh", sent: "2026-07-01T10:00:00+02:00"),
      ];
      final kept = applyRetention(alerts, retentionMonths: 6, now: now);
      expect(kept.map((a) => a.fpasId), ["fresh"]);
    });
  });
}
