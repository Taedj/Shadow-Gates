import 'dart:convert';
import 'dart:io';

import 'package:shadow_gates/core/models/capability_registry.dart';

/// Generates the registry and the offline Inspector control from the same data.
void main(List<String> args) {
  final checkOnly = args.contains('--check');
  const outPath = 'tool/world_editor/capabilities.generated.json';
  final expected =
      '${const JsonEncoder.withIndent('  ').convert(CapabilityRegistry.toJson())}\n';
  final file = File(outPath);
  final page = File('tool/world_editor/index.html');
  final html = page.readAsStringSync();
  final speedControl = RegExp(r'<input id="speed"[^>]*>');
  if (speedControl.allMatches(html).length != 1) {
    throw StateError('Expected one map speed input in ${page.path}');
  }
  const speed = CapabilityRegistry.mapRulesSpeed;
  const escape = HtmlEscape(HtmlEscapeMode.attribute);
  final expectedHtml = html.replaceFirst(
    speedControl,
    '<input id="speed" type="${speed.type}" min="${speed.min}" max="${speed.max}" '
    'step="any" placeholder="${speed.defaultValue}" '
    'data-help-en="${escape.convert(speed.helpEn)}" '
    'data-help-ar="${escape.convert(speed.helpAr)}">',
  );

  if (checkOnly) {
    if (!file.existsSync()) {
      stderr.writeln('Missing generated file: $outPath');
      exitCode = 1;
      return;
    }
    final actual = file.readAsStringSync().replaceAll('\r\n', '\n');
    if (actual != expected || html != expectedHtml) {
      stderr.writeln('Stale Builder metadata or Inspector. Run dart tool/generate_capabilities.dart');
      exitCode = 1;
      return;
    }
    stdout.writeln('OK $outPath and map speed Inspector are up to date');
    return;
  }

  file.parent.createSync(recursive: true);
  file.writeAsStringSync(expected);
  if (html != expectedHtml) page.writeAsStringSync(expectedHtml);
  stdout.writeln('Generated $outPath and map speed Inspector');
}
