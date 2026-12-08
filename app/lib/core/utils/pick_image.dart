import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';

import 'package:ticklo/core/widgets/permission_primer.dart';

/// Asks "photos or camera" and returns the picked image (or null).
/// [maxWidth] keeps uploads small; the server checks the real bytes again.
Future<XFile?> pickImage(BuildContext context, {double maxWidth = 2000, bool camera = true}) async {
  final source = camera
      ? await showModalBottomSheet<ImageSource>(
          context: context,
          builder: (c) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined),
                  title: const Text('Choose from photos'),
                  onTap: () => Navigator.pop(c, ImageSource.gallery),
                ),
                ListTile(
                  leading: const Icon(Icons.photo_camera_outlined),
                  title: const Text('Take a photo'),
                  onTap: () => Navigator.pop(c, ImageSource.camera),
                ),
              ],
            ),
          ),
        )
      : ImageSource.gallery;
  if (source == null || !context.mounted) return null;
  // D-142: the first time, say why before the phone asks.
  if (!await askPrimer(context, source == ImageSource.camera ? PrimerKind.camera : PrimerKind.photos)) return null;
  return ImagePicker().pickImage(source: source, maxWidth: maxWidth, imageQuality: 88);
}

/// Up to 5 MB, like the website (D-133 uploads go through the website's checks).
const maxUploadBytes = 5 * 1024 * 1024;

/// The picked image as a multipart file for an upload field.
Future<http.MultipartFile> imagePart(String field, XFile file) async {
  final bytes = await file.readAsBytes();
  final name = file.name.isNotEmpty ? file.name : '$field.jpg';
  final lower = name.toLowerCase();
  final type = lower.endsWith('.png')
      ? MediaType('image', 'png')
      : lower.endsWith('.webp')
      ? MediaType('image', 'webp')
      : MediaType('image', 'jpeg');
  return http.MultipartFile.fromBytes(field, bytes, filename: name, contentType: type);
}
