import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:mime/mime.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// An image ready for the Coolapk OSS upload: the file to send, its declared
/// type and the metadata the upload-prepare request needs.
class PreparedUploadImage {
  const PreparedUploadImage({
    required this.path,
    required this.mime,
    required this.width,
    required this.height,
    required this.md5,
  });

  final String path;
  final String mime;
  final int width, height;
  final String md5;

  String get extension => mime.replaceFirst('image/', '');
  String get resolution => '${width}x$height';
}

const _heifBrands = {
  'heic', 'heix', 'hevc', 'hevx', 'heim', 'heis', 'hevm', 'hevs', //
  'mif1', 'msf1', 'avif', 'avis',
};

/// ISO-BMFF images (HEIC/HEIF/AVIF) start with an `ftyp` box whose major or
/// compatible brands name the format. File names are not trusted.
bool isHeifImage(Uint8List bytes) {
  if (bytes.length < 16 ||
      String.fromCharCodes(bytes.sublist(4, 8)) != 'ftyp') {
    return false;
  }
  final boxSize =
      (bytes[0] << 24) | (bytes[1] << 16) | (bytes[2] << 8) | bytes[3];
  final end = boxSize >= 16 && boxSize <= bytes.length ? boxSize : 16;
  for (var offset = 8; offset + 4 <= end; offset += 4) {
    if (offset == 12) continue; // minor version
    final brand = String.fromCharCodes(bytes.sublist(offset, offset + 4));
    if (_heifBrands.contains(brand)) return true;
  }
  return false;
}

/// The longest side kept when a HEIF photo is re-encoded, so a 48MP capture
/// does not need several hundred MB of RGBA in memory.
const maxConvertedImageSide = 4096;

/// Coolapk drops HEIC/HEIF attachments after posting, so those are decoded
/// with the platform codec and re-encoded as JPEG in a temporary file. Other
/// formats are uploaded unchanged, as before.
Future<PreparedUploadImage> prepareUploadImage(XFile file) async {
  final bytes = await file.readAsBytes();
  if (!isHeifImage(bytes)) {
    final image = await decodeImageSize(bytes);
    return PreparedUploadImage(
      path: file.path,
      mime: lookupMimeType(file.path, headerBytes: bytes) ?? 'image/png',
      width: image.$1,
      height: image.$2,
      md5: md5.convert(bytes).toString(),
    );
  }
  final jpeg = await convertHeifToJpeg(bytes);
  final dir = Directory(
      '${(await getTemporaryDirectory()).path}${Platform.pathSeparator}upload_convert');
  await dir.create(recursive: true);
  _deleteStale(dir);
  final out =
      File('${dir.path}${Platform.pathSeparator}${const Uuid().v4()}.jpg');
  await out.writeAsBytes(jpeg.bytes, flush: true);
  return PreparedUploadImage(
    path: out.path,
    mime: 'image/jpeg',
    width: jpeg.width,
    height: jpeg.height,
    md5: md5.convert(jpeg.bytes).toString(),
  );
}

Future<(int, int)> decodeImageSize(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  try {
    final frame = await codec.getNextFrame();
    final size = (frame.image.width, frame.image.height);
    frame.image.dispose();
    return size;
  } finally {
    codec.dispose();
  }
}

Future<({Uint8List bytes, int width, int height})> convertHeifToJpeg(
    Uint8List bytes) async {
  final (width, height) = await decodeImageSize(bytes);
  final longest = width > height ? width : height;
  final scale =
      longest > maxConvertedImageSide ? maxConvertedImageSide / longest : 1.0;
  final codec = await ui.instantiateImageCodec(bytes,
      targetWidth: scale < 1 ? (width * scale).round() : null,
      targetHeight: scale < 1 ? (height * scale).round() : null);
  final ui.Image image;
  try {
    image = (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
  final w = image.width, h = image.height;
  final ByteData? rgba;
  try {
    rgba = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
  } finally {
    image.dispose();
  }
  if (rgba == null) throw StateError('HEIF decode produced no pixels');
  final pixels = TransferableTypedData.fromList([rgba.buffer.asUint8List()]);
  final jpeg = await Isolate.run(() => Uint8List.fromList(img.encodeJpg(
      img.Image.fromBytes(
          width: w, height: h, bytes: pixels.materialize(), numChannels: 4),
      quality: 92)));
  return (bytes: jpeg, width: w, height: h);
}

void _deleteStale(Directory dir) {
  final cutoff = DateTime.now().subtract(const Duration(days: 1));
  try {
    for (final entity in dir.listSync()) {
      if (entity is File && entity.statSync().modified.isBefore(cutoff)) {
        entity.deleteSync();
      }
    }
  } catch (_) {}
}
