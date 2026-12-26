import 'dart:convert';
import 'dart:io';

final RegExp _illegal = RegExp(r'[<>:"|?*\x00-\x1F\x7F]');
final RegExp _reserved =
    RegExp(r'^(con|prn|aux|nul|com\d|lpt\d)(\..*)?$', caseSensitive: false);

String _safeSegment(String raw) {
  var s = raw.replaceAll(_illegal, '_').trim();
  // Windows rejects trailing dots and spaces; this also removes "." and "..".
  s = s.replaceAll(RegExp(r'[. ]+$'), '');
  if (s.isEmpty) return '';
  if (_reserved.hasMatch(s)) s = '_$s';
  if (utf8.encode(s).length > 200) {
    final dot = s.lastIndexOf('.');
    final ext = dot > 0 && s.length - dot <= 16 ? s.substring(dot) : '';
    var stem = s.substring(0, s.length - ext.length);
    while (utf8.encode('$stem$ext').length > 200 && stem.isNotEmpty) {
      stem = String.fromCharCodes(stem.runes.take(stem.runes.length - 1));
    }
    s = '$stem$ext';
  }
  return s;
}

/// Turns an untrusted name from the network into safe relative path segments.
/// The result can never escape the folder it is joined to.
List<String> safeSegments(String name) {
  final parts = name
      .split(RegExp(r'[/\\]'))
      .map(_safeSegment)
      .where((s) => s.isNotEmpty)
      .toList();
  if (parts.isEmpty) return ['file'];
  return parts.length > 16 ? parts.sublist(parts.length - 16) : parts;
}

/// First name that does not exist yet: `a.txt`, `a (1).txt`, `a (2).txt`.
Future<String> uniqueName(Directory dir, String name) async {
  final dot = name.lastIndexOf('.');
  final stem = dot > 0 ? name.substring(0, dot) : name;
  final ext = dot > 0 ? name.substring(dot) : '';
  var candidate = name;
  for (var i = 1;; i++) {
    final path = '${dir.path}${Platform.pathSeparator}$candidate';
    final type = await FileSystemEntity.type(path);
    if (type == FileSystemEntityType.notFound) return candidate;
    candidate = '$stem ($i)$ext';
  }
}

String formatBytes(num bytes) {
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  final digits = unit == 0 || value >= 100 ? 0 : 1;
  return '${value.toStringAsFixed(digits)} ${units[unit]}';
}

String formatSpeed(double bytesPerSecond) =>
    '${(bytesPerSecond / (1024 * 1024)).toStringAsFixed(1)} MB/s';

String formatEta(Duration? eta) {
  if (eta == null) return '--';
  if (eta.inHours > 0) return '${eta.inHours}h ${eta.inMinutes % 60}m left';
  if (eta.inMinutes > 0) return '${eta.inMinutes}m ${eta.inSeconds % 60}s left';
  return '${eta.inSeconds}s left';
}

/// Every file below [folder], named relative to the folder's parent.
Future<List<({String path, String name, int size})>> listFolder(
  String folder,
) async {
  final root = Directory(folder).absolute;
  var rootPath = root.path.replaceAll('\\', '/');
  while (rootPath.endsWith('/')) {
    rootPath = rootPath.substring(0, rootPath.length - 1);
  }
  final top = rootPath.split('/').last;
  final result = <({String path, String name, int size})>[];
  await for (final entity in root.list(recursive: true, followLinks: false)) {
    if (entity is! File) continue;
    final path = entity.path.replaceAll('\\', '/');
    result.add((
      path: entity.path,
      name: '$top/${path.substring(rootPath.length + 1)}',
      size: await entity.length(),
    ));
  }
  return result;
}
