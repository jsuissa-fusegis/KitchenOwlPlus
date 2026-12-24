import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/helpers/refresh_gate.dart';

void main() {
  test('a change made during a refresh is picked up afterwards', () async {
    final gate = RefreshGate();
    var server = 'old', shown = '';
    final slow = Completer<void>();
    var runs = 0;
    Future<void> refresh() async {
      final read = server;
      if (runs++ == 0) await slow.future;
      shown = read;
    }

    final first = gate.run(refresh);
    server = 'new';
    final second = gate.run(refresh);
    gate.run(refresh);
    slow.complete();
    await Future.wait([first, second]);
    expect(shown, 'new');
    expect(runs, 2, reason: 'waiting calls share one extra run');
  });

  test('a failed refresh does not block later ones', () async {
    final gate = RefreshGate();
    await expectLater(
      gate.run(() async => throw StateError('offline')),
      throwsStateError,
    );
    var ran = false;
    await gate.run(() async => ran = true);
    expect(ran, isTrue);
  });
}
