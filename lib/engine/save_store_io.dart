import 'dart:io';

File get _saveFile => File('shadow_gates_save.json');

String? loadSave() {
  try {
    if (_saveFile.existsSync()) {
      return _saveFile.readAsStringSync();
    }
  } catch (_) {}
  return null;
}

void writeSave(String json) {
  try {
    _saveFile.writeAsStringSync(json, flush: true);
  } catch (_) {}
}
