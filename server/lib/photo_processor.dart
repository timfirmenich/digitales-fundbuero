import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:fundbuero_shared/fund_item.dart';
import 'package:image/image.dart' as img;
import 'api_error.dart';

class PhotoProcessor {
  static const _maxEdge = 1600;
  static const _maxPixels = 20000000;
  static const _jpegQuality = 85;
  static const _maxConcurrent = 2;
  static const _jpegSignature = [0xFF, 0xD8, 0xFF];
  static const _pngSignature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

  var _running = 0;

  static bool _startsWith(Uint8List bytes, List<int> signature) {
    if (bytes.length < signature.length) return false;
    for (var i = 0; i < signature.length; i++) {
      if (bytes[i] != signature[i]) return false;
    }
    return true;
  }

  Future<Uint8List> normalize(Object? value) async {
    if (value is! String || value.isEmpty) {
      throw const ApiError(400, 'Bitte ein Foto des Fundstücks auswählen.');
    }
    if (value.length > ((maxPhotoBytes + 2) ~/ 3) * 4) {
      throw const ApiError(413, 'Das Foto darf höchstens 3 MB groß sein.');
    }
    if (_running >= _maxConcurrent) {
      throw const ApiError(
        429,
        'Es werden gerade Fotos verarbeitet. Bitte erneut versuchen.',
      );
    }
    _running++;
    try {
      return await Isolate.run(() => _normalize(value));
    } finally {
      _running--;
    }
  }

  static Uint8List _normalize(String encoded) {
    try {
      final bytes = base64Decode(encoded);
      if (bytes.isEmpty || bytes.length > maxPhotoBytes) {
        throw const ApiError(413, 'Das Foto darf höchstens 3 MB groß sein.');
      }
      final img.Decoder decoder;
      if (_startsWith(bytes, _jpegSignature)) {
        decoder = img.JpegDecoder();
      } else if (_startsWith(bytes, _pngSignature)) {
        decoder = img.PngDecoder(maxPixels: _maxPixels);
      } else {
        throw const ApiError(
          400,
          'Bitte ein gültiges JPEG- oder PNG-Foto hochladen.',
        );
      }
      final info = decoder.startDecode(bytes);
      if (info == null ||
          info.width < 1 ||
          info.height < 1 ||
          info.width * info.height > _maxPixels) {
        throw const ApiError(
          400,
          'Das Foto ist ungültig oder hat mehr als 20 Megapixel.',
        );
      }
      var image = decoder.decodeFrame(0);
      if (image == null) {
        throw const ApiError(400, 'Das Foto konnte nicht gelesen werden.');
      }
      image = img.bakeOrientation(image);
      if (image.width > _maxEdge || image.height > _maxEdge) {
        image = image.width >= image.height
            ? img.copyResize(
                image,
                width: _maxEdge,
                interpolation: img.Interpolation.linear,
              )
            : img.copyResize(
                image,
                height: _maxEdge,
                interpolation: img.Interpolation.linear,
              );
      }
      image.exif = img.ExifData();
      return img.encodeJpg(image, quality: _jpegQuality);
    } on ApiError {
      rethrow;
    } catch (_) {
      throw const ApiError(
        400,
        'Das Foto konnte nicht gelesen werden. Bitte JPEG oder PNG auswählen.',
      );
    }
  }
}
