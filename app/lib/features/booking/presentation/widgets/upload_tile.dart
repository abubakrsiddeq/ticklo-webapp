import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:ticklo/core/theme/app_theme.dart';

/// A photo to send: dashed-looking box before, file name and preview after.
class UploadTile extends StatelessWidget {
  const UploadTile({
    super.key,
    required this.file,
    required this.icon,
    required this.emptyText,
    required this.onPick,
    this.error,
  });

  final XFile? file;
  final IconData icon;
  final String emptyText;
  final VoidCallback onPick;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final picked = file != null;
    final border = error != null
        ? context.colors.error
        : (picked ? context.colors.primary : context.colors.outlineVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: picked ? context.tokens.card : context.tokens.surfaceLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: border, width: picked ? 1.5 : 1),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onPick,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 48,
                      height: 48,
                      color: context.tokens.successContainer,
                      child: picked
                          ? Image.file(File(file!.path), fit: BoxFit.cover)
                          : Icon(icon, color: context.colors.onSurface),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          picked ? file!.name : emptyText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.titleSmall,
                        ),
                        Text(
                          picked ? 'Ready to upload' : 'Tap to choose',
                          style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: context.colors.outlineVariant),
                      color: context.tokens.card,
                    ),
                    child: Text(picked ? 'Change' : 'Add', style: context.text.labelMedium),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(error!, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
          ),
      ],
    );
  }
}
