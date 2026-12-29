import 'dart:typed_data';

/// The six existing Builder slots, with a bounded PCM format for SoundPool.
class DevBundleAudio {
  static const clips = {'arise', 'crit', 'dash', 'domain', 'level_up', 'slash'};
  static const maxBytes = 2000000;
  // SoundPool stores 16-bit PCM and can truncate larger samples on load.
  static const _maxDecodedBytes = 1024 * 1024;

  static bool isAudio(String slotId, String path) =>
      slotId.startsWith('sfx.') || path.endsWith('.wav');

  static String clipFor(String slotId, String path, int bytes) {
    if (slotId.startsWith('sfx.') &&
        clips.contains(slotId.substring(4)) &&
        path.endsWith('.wav') &&
        bytes >= 44 &&
        bytes <= maxBytes) {
      return slotId.substring(4);
    }
    throw FormatException('Invalid development audio slot: $slotId.');
  }

  static void validate(Uint8List bytes) {
    const invalid = FormatException('Invalid or oversized PCM WAV.');
    if (bytes.length < 44 || bytes.length > maxBytes) throw invalid;
    final wav = ByteData.sublistView(bytes);
    int word(int at) => wav.getUint16(at, Endian.little);
    int number(int at) => wav.getUint32(at, Endian.little);
    int tag(int at) => wav.getUint32(at);
    if (tag(0) != 0x52494646 ||
        tag(8) != 0x57415645 ||
        number(4) + 8 != bytes.length) {
      throw invalid;
    }
    int? frameSize;
    int? channels;
    int? dataSize;
    var offset = 12;
    while (offset + 8 <= bytes.length) {
      final length = number(offset + 4);
      final body = offset + 8;
      final next = body + length + (length & 1);
      if (next > bytes.length) throw invalid;
      switch (tag(offset)) {
        case 0x666d7420: // fmt
          if (frameSize != null || length < 16 || word(body) != 1) {
            throw invalid;
          }
          channels = word(body + 2);
          final rate = number(body + 4);
          final bits = word(body + 14);
          frameSize = channels * (bits ~/ 8);
          if ((channels != 1 && channels != 2) ||
              (bits != 8 && bits != 16) ||
              rate < 8000 ||
              rate > 48000 ||
              word(body + 12) != frameSize ||
              number(body + 8) != rate * frameSize) {
            throw invalid;
          }
        case 0x64617461: // data
          if (frameSize == null || dataSize != null) throw invalid;
          dataSize = length;
      }
      offset = next;
    }
    if (offset != bytes.length ||
        frameSize == null ||
        channels == null ||
        dataSize == null ||
        dataSize == 0 ||
        dataSize % frameSize != 0 ||
        dataSize ~/ frameSize * channels * 2 > _maxDecodedBytes) {
      throw invalid;
    }
  }
}
