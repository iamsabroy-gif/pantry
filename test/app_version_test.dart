import 'package:flutter_test/flutter_test.dart';
import 'package:testapp/app_version.dart';

void main() {
  test('version label', () {
    const v = String.fromEnvironment('EXPECT_LABEL');
    expect(AppVersion.label, v.isEmpty ? 'Development build' : v);
  });
}
