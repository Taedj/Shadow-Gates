import 'save_store_stub.dart'
    if (dart.library.io) 'save_store_io.dart' as impl;

abstract class SaveStore {
  static String? load() => impl.loadSave();
  static void save(String json) => impl.writeSave(json);
}
