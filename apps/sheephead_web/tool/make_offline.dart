import 'dart:convert';
import 'dart:io';

/// Adds the script that keeps an offline copy to a finished web build:
///   dart run tool/make_offline.dart build/web
void main(List<String> args) {
  final build = Directory(args.single);
  final script = offlineScript(File('offline/offline.js').readAsStringSync(), {
    for (final file in build.listSync(recursive: true).whereType<File>())
      file.path.substring(build.path.length + 1): file.readAsBytesSync(),
  });
  File('${build.path}/offline.js').writeAsStringSync(script);
}

/// [template] with the list of [files] to keep (their bytes by path) and a
/// name for this build that changes whenever any of them does.
String offlineScript(String template, Map<String, List<int>> files) {
  final kept = files.keys.where(_isLoaded).toList()..sort();
  // FNV-1a, 32 bits: only has to differ from one build to the next.
  var hash = 0x811c9dc5;
  void add(int byte) => hash = ((hash ^ byte) * 0x01000193) & 0xffffffff;
  for (final path in kept) {
    utf8.encode(path).forEach(add);
    files[path]!.forEach(add);
  }
  final addresses = [
    // Hosts redirect /index.html to /, and a page cannot open from a
    // redirect, so the page is kept under its own address.
    for (final path in kept) path == 'index.html' ? './' : path,
  ]..sort();
  return template
      .replaceFirst('{{build}}', hash.toRadixString(16))
      .replaceFirst('{{files}}', jsonEncode(addresses));
}

/// The two drawing engines the app uses: one for Chrome, one for the rest.
const _engines = {
  'canvaskit/canvaskit.js',
  'canvaskit/canvaskit.wasm',
  'canvaskit/chromium/canvaskit.js',
  'canvaskit/chromium/canvaskit.wasm',
};

bool _isLoaded(String path) {
  if (path.startsWith('canvaskit/')) return _engines.contains(path);
  return !path.startsWith('.') &&
      !const {
        'offline.js',
        'flutter.js',
        'flutter_service_worker.js',
      }.contains(path);
}
