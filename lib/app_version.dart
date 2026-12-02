/// Version info baked in at build time by the release workflow
/// (`--dart-define=APP_VERSION=... APP_BUILD=... APP_COMMIT=... APP_BRANCH=...`).
/// Local builds have none of these and show as a development build.
class AppVersion {
  AppVersion._();

  static const name = String.fromEnvironment('APP_VERSION');
  static const build = String.fromEnvironment('APP_BUILD');
  static const commit = String.fromEnvironment('APP_COMMIT');
  static const branch = String.fromEnvironment('APP_BRANCH');

  static bool get isRelease => name.isNotEmpty && build.isNotEmpty;

  /// e.g. `1.0.0 (build 12)`, or `Development build`.
  static String get label =>
      isRelease ? '$name (build $build)' : 'Development build';

  /// e.g. `main • a1b2c3d`.
  static String get details =>
      [branch, commit].where((s) => s.isNotEmpty).join(' • ');
}
