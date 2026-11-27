import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

/// Mêmes formats et même limite que le serveur (src/server/storage.ts).
const int maxDocumentBytes = 4 * 1024 * 1024;
const _mimeByExtension = {
  '.pdf': 'application/pdf',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.png': 'image/png',
  '.webp': 'image/webp',
};

class PickedDocument {
  final File file;
  final String contentType;
  const PickedDocument(this.file, this.contentType);
}

/// Erreur lisible (format ou taille) à montrer telle quelle.
class DocumentPickException implements Exception {
  final String message;
  DocumentPickException(this.message);
  @override
  String toString() => message;
}

/// Propose photo, galerie ou fichier, puis vérifie format et taille AVANT
/// l'envoi. Les photos sont réduites à 2000 px et compressées : une photo de
/// téléphone brute dépasse souvent 4 Mo. Renvoie null si l'utilisateur annule.
Future<PickedDocument?> pickDocumentFile(BuildContext context) async {
  final source = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.camera_alt_rounded),
            title: const Text('Prendre une photo'),
            onTap: () => Navigator.pop(ctx, 'camera'),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_rounded),
            title: const Text('Choisir dans la galerie'),
            onTap: () => Navigator.pop(ctx, 'gallery'),
          ),
          ListTile(
            leading: const Icon(Icons.attach_file_rounded),
            title: const Text('Choisir un fichier (PDF, image)'),
            onTap: () => Navigator.pop(ctx, 'file'),
          ),
        ],
      ),
    ),
  );
  if (source == null) return null;

  File? file;
  if (source == 'file') {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
    );
    final p = result?.files.single.path;
    file = p == null ? null : File(p);
  } else {
    final picked = await ImagePicker().pickImage(
      source: source == 'camera' ? ImageSource.camera : ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 2000,
      maxHeight: 2000,
    );
    file = picked == null ? null : File(picked.path);
  }
  if (file == null) return null;

  final name = file.path.split(RegExp(r'[/\\]')).last;
  final dot = name.lastIndexOf('.');
  final extension = dot < 0 ? '' : name.substring(dot).toLowerCase();
  final mime = _mimeByExtension[extension];
  if (mime == null) {
    throw DocumentPickException('Format non autorisé. Formats acceptés : JPG, PNG, WEBP, PDF.');
  }
  if (await file.length() > maxDocumentBytes) {
    throw DocumentPickException('Le fichier dépasse la taille maximale de 4 Mo.');
  }
  return PickedDocument(file, mime);
}
