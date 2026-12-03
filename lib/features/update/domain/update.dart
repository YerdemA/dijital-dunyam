import 'package:flutter/foundation.dart';

/// A release version `major.minor.patch`; a `v` prefix and a `+build`
/// suffix are ignored ("v0.1.2", "0.1.2+5").
@immutable
class AppVersion implements Comparable<AppVersion> {
  const new(this.major, this.minor, this.patch);

  final int major;
  final int minor;
  final int patch;

  static final RegExp _pattern = RegExp(r'^v?(\d+)\.(\d+)\.(\d+)');

  /// `null` when [text] does not start with a version.
  static AppVersion? tryParse(String text) {
    final m = _pattern.firstMatch(text.trim());
    if (m == null) return null;
    return AppVersion(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  }

  @override
  int compareTo(AppVersion other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    return patch.compareTo(other.patch);
  }

  bool operator >(AppVersion other) => compareTo(other) > 0;

  @override
  bool operator ==(Object other) =>
      other is AppVersion && compareTo(other) == 0;

  @override
  int get hashCode => Object.hash(major, minor, patch);

  @override
  String toString() => '$major.$minor.$patch';
}

/// A published release of the app.
@immutable
class AppRelease {
  const new({required this.version, required this.pageUrl});

  final AppVersion version;

  /// Where the user downloads it.
  final Uri pageUrl;
}

/// Where new versions are published (GitHub Releases for Windows).
abstract interface class UpdateSource {
  /// The newest release, or `null` when it cannot be read (offline, rate
  /// limited, ...). Never throws.
  Future<AppRelease?> latest();
}
