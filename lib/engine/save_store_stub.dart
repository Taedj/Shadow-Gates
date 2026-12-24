String? _memoryBackup;

String? loadSave() => _memoryBackup;

void writeSave(String json) {
  _memoryBackup = json;
}
