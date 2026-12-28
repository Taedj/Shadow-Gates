import 'dart:io';

import 'package:shadow_gates/core/models/world_map_patch.dart';

void main(List<String> args) {
  final file = File(args.single);
  final patch = WorldMapPatch.parsePublished(file.readAsStringSync());
  stdout.writeln(
    'World revision ${patch.revision} · ${patch.maps.keys.join(', ')}',
  );
}
