import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/services/transactions/household.dart';

void main() {
  test('a failed request does not mean the household is gone', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final cacheDir = await Directory.systemTemp.createTemp('kitchenowl_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => cacheDir.path,
        );
    const household = Household(id: 1, name: 'Home');
    expect(
      await TransactionHouseholdGet(household: household).runLocal(),
      household,
    );
  });
}
