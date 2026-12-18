import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:xml/xml.dart';

void main() {
  test('Android exposes MainActivity as a system assistant', () async {
    final manifest = XmlDocument.parse(
      await File('android/app/src/main/AndroidManifest.xml').readAsString(),
    );
    final activity = manifest.findAllElements('activity').singleWhere(
      (element) => element.getAttribute('android:name') == '.MainActivity',
    );
    expect(activity.getAttribute('android:exported'), 'true');

    final filters = activity.findElements('intent-filter').where((filter) {
      return filter.findElements('action').any(
            (action) =>
                action.getAttribute('android:name') ==
                'android.intent.action.ASSIST',
          ) &&
          filter.findElements('category').any(
            (category) =>
                category.getAttribute('android:name') ==
                'android.intent.category.DEFAULT',
          );
    }).toList();
    expect(filters, hasLength(1));
    expect(filters.single.findElements('data'), isEmpty);
  });
}
