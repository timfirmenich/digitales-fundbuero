import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:fundbuero_shared/fund_item.dart';

import 'fundbuero_api.dart';

class PhotoSelection {
  const PhotoSelection({required this.bytes, required this.name});
  final Uint8List bytes;
  final String name;
}

typedef PhotoPicker = Future<PhotoSelection?> Function();

Future<PhotoSelection?> selectPhoto() async {
  final file = await openFile(
    acceptedTypeGroups: const [
      XTypeGroup(
        label: 'JPEG oder PNG',
        extensions: ['jpg', 'jpeg', 'png'],
        mimeTypes: ['image/jpeg', 'image/png'],
        uniformTypeIdentifiers: ['public.jpeg', 'public.png'],
      ),
    ],
  );
  if (file == null) return null;
  if (await file.length() > maxPhotoBytes) {
    throw const ApiException('Das Foto darf höchstens 3 MB groß sein.');
  }
  final bytes = await file.readAsBytes();
  if (bytes.isEmpty || bytes.length > maxPhotoBytes) {
    throw const ApiException('Bitte ein Foto mit höchstens 3 MB auswählen.');
  }
  return PhotoSelection(bytes: bytes, name: file.name);
}
