import 'dart:convert';
import 'dart:typed_data';

/// Batas ukuran mentah gambar sebelum di-encode ke base64 agar dokumen Firestore
/// tetap jauh di bawah batas 1 MiB dan kompatibel dengan paket Spark gratis.
const int kMaxEncodedImageBytes = 450 * 1024;

const int _maxCacheEntries = 40;
final Map<String, Uint8List> _decodedImageCache = <String, Uint8List>{};

/// Memeriksa apakah [value] berupa Data URI gambar base64 (`data:image/...;base64,...`).
bool isDataImageUri(String value) {
  final text = value.trim();
  if (!text.startsWith('data:image/')) return false;
  final markerIndex = text.indexOf(';base64,');
  return markerIndex > 'data:image/'.length;
}

/// Menebak MIME type gambar dari ekstensi nama file.
String guessImageMimeType(String? fileName) {
  final lower = (fileName ?? '').trim().toLowerCase();
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.webp')) return 'image/webp';
  if (lower.endsWith('.gif')) return 'image/gif';
  return 'image/jpeg';
}

/// Mengubah bytes gambar menjadi Data URI base64.
String encodeImageDataUri(
  Uint8List bytes, {
  String mimeType = 'image/jpeg',
}) {
  return 'data:$mimeType;base64,${base64Encode(bytes)}';
}

/// Mendekode Data URI gambar base64 dengan cache memori terbatas.
/// Mengembalikan `null` jika format tidak valid atau base64 rusak.
Uint8List? decodeImageDataUri(String uri) {
  final text = uri.trim();
  if (!isDataImageUri(text)) return null;

  final cached = _decodedImageCache[text];
  if (cached != null) return cached;

  final markerIndex = text.indexOf(';base64,');
  if (markerIndex < 0) return null;
  final payload = text.substring(markerIndex + ';base64,'.length).trim();
  if (payload.isEmpty) return null;

  try {
    final bytes = base64Decode(payload);
    if (bytes.isEmpty) return null;
    if (_decodedImageCache.length >= _maxCacheEntries) {
      _decodedImageCache.remove(_decodedImageCache.keys.first);
    }
    _decodedImageCache[text] = bytes;
    return bytes;
  } catch (_) {
    return null;
  }
}
