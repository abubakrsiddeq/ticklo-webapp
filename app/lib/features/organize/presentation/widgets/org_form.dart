import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'package:ticklo/core/images/optimized_image.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/field_label.dart';

/// A labelled text field for the organizer forms.
class LabeledField extends StatelessWidget {
  const LabeledField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.error,
    this.helper,
    this.keyboard,
    this.maxLines = 1,
    this.mono = false,
    this.enabled = true,
    this.formatters,
    this.capitalization = TextCapitalization.none,
    this.onChanged,
    this.prefix,
    this.trailing,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? error;
  final String? helper;
  final TextInputType? keyboard;
  final int maxLines;
  final bool mono;
  final bool enabled;
  final List<TextInputFormatter>? formatters;
  final TextCapitalization capitalization;
  final ValueChanged<String>? onChanged;
  final String? prefix;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FieldLabel(label, trailing: trailing),
          TextField(
            controller: controller,
            enabled: enabled,
            keyboardType: keyboard ?? (maxLines > 1 ? TextInputType.multiline : null),
            maxLines: maxLines,
            minLines: maxLines > 1 ? 3 : 1,
            inputFormatters: formatters,
            textCapitalization: capitalization,
            onChanged: onChanged,
            style: mono ? monoStyle(size: 15, color: context.colors.onSurface) : null,
            decoration: InputDecoration(
              hintText: hint,
              errorText: error,
              errorMaxLines: 3,
              helperText: helper,
              helperMaxLines: 3,
              prefixText: prefix,
            ),
          ),
        ],
      ),
    );
  }
}

/// "Off / Optional / Required" style picker in a row.
class ChoiceRow<T> extends StatelessWidget {
  const ChoiceRow({super.key, required this.options, required this.value, required this.onChanged});
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    // Shrinks a little on narrow phones instead of overflowing.
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: _pills(context),
    );
  }

  Widget _pills(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: context.tokens.surfaceLow, borderRadius: BorderRadius.circular(12)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (v, label) in options)
            GestureDetector(
              onTap: () => onChanged(v),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: v == value ? context.tokens.card : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                  boxShadow: v == value
                      ? [BoxShadow(color: context.colors.shadow.withValues(alpha: 0.08), blurRadius: 4)]
                      : null,
                ),
                child: Text(
                  label,
                  style: context.text.labelMedium?.copyWith(
                    fontWeight: v == value ? FontWeight.w700 : FontWeight.w500,
                    color: v == value ? context.colors.onSurface : context.colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Two big option cards ("Public / Hidden", "I am the head / Someone else").
class OptionCards<T> extends StatelessWidget {
  const OptionCards({super.key, required this.options, required this.value, required this.onChanged});
  final List<(T, String, String)> options;
  final T? value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final (i, (v, title, sub)) in options.indexed) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => onChanged(v),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: v == value ? context.tokens.successContainer.withValues(alpha: 0.5) : context.tokens.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: v == value ? context.colors.primary : context.colors.outlineVariant,
                    width: v == value ? 1.5 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: context.text.titleSmall),
                    const SizedBox(height: 2),
                    Text(sub, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// A picked image (logo, proof, poster) with Change, or an empty drop area.
class ImagePickTile extends StatelessWidget {
  const ImagePickTile({
    super.key,
    required this.file,
    required this.emptyText,
    required this.onPick,
    this.url,
    this.error,
    this.hint,
    this.square = true,
  });

  final XFile? file;
  final String? url;
  final String emptyText;
  final String? hint;
  final VoidCallback onPick;
  final String? error;
  final bool square;

  @override
  Widget build(BuildContext context) {
    final has = file != null || (url?.isNotEmpty ?? false);
    final border = error != null ? context.colors.error : context.colors.outlineVariant;
    Widget? preview;
    if (file != null) {
      preview = FutureBuilder(
        future: file!.readAsBytes(),
        builder: (_, s) => s.hasData ? Image.memory(s.data!, fit: BoxFit.cover) : const SizedBox.shrink(),
      );
    } else if (url?.isNotEmpty ?? false) {
      preview = Image.network(
        optimizedImageUrl(url!, 640),
        headers: optimizedImageHeaders,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const Icon(Icons.image_outlined),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onPick,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.tokens.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: border),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: 56,
                      height: square ? 56 : 72,
                      color: context.tokens.surfaceLow,
                      child:
                          preview ?? Icon(Icons.add_photo_alternate_outlined, color: context.colors.onSurfaceVariant),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          file?.name ?? (has ? 'Current image' : emptyText),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.titleSmall,
                        ),
                        if (hint != null)
                          Text(hint!, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
                      ],
                    ),
                  ),
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(minimumSize: const Size(70, 38)),
                    onPressed: onPick,
                    child: Text(has ? 'Change' : 'Choose'),
                  ),
                ],
              ),
            ),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(error!, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
            ),
        ],
      ),
    );
  }
}

/// A poster in its own shape (design 81), with Replace, or an empty area to add one.
class PosterPickTile extends StatelessWidget {
  const PosterPickTile({super.key, required this.file, required this.onPick, this.url, this.error});
  final XFile? file;
  final String? url;
  final VoidCallback onPick;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final has = file != null || (url?.isNotEmpty ?? false);
    final border = error != null ? context.colors.error : context.colors.outlineVariant;
    Widget? image;
    if (file != null) {
      image = FutureBuilder(
        future: file!.readAsBytes(),
        builder: (_, s) => s.hasData ? Image.memory(s.data!, fit: BoxFit.contain) : const SizedBox.shrink(),
      );
    } else if (url?.isNotEmpty ?? false) {
      image = Image.network(
        optimizedImageUrl(url!, 640),
        headers: optimizedImageHeaders,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => Icon(Icons.image_outlined, color: context.colors.onSurfaceVariant),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onPick,
            child: Container(
              height: has ? 260 : 150,
              decoration: BoxDecoration(
                color: context.tokens.surfaceLow,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  Positioned.fill(
                    child:
                        image ??
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_photo_alternate_outlined, size: 32, color: context.colors.primary),
                            const SizedBox(height: 6),
                            Text('Add a poster', style: context.text.titleSmall),
                            Text(
                              'Portrait (4:5) looks best. JPG, PNG or WebP.',
                              style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                            ),
                          ],
                        ),
                  ),
                  if (has)
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 12,
                      child: Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: context.tokens.card.withValues(alpha: 0.9),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'Shown in its own shape',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.bodySmall,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.tonal(
                            style: FilledButton.styleFrom(minimumSize: const Size(0, 38)),
                            onPressed: onPick,
                            child: const Text('Replace'),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(error!, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
            ),
        ],
      ),
    );
  }
}

/// Section card title inside forms.
class FormSection extends StatelessWidget {
  const FormSection({super.key, required this.title, this.subtitle, required this.children, this.trailing});
  final String title;
  final String? subtitle;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    // A Material (not a coloured box) so list tiles inside show their ink.
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: context.tokens.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: context.tokens.cardBorder),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: _body(context),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(title, style: context.text.titleMedium)),
            ?trailing,
          ],
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(subtitle!, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
        ],
        const SizedBox(height: 12),
        ...children,
      ],
    );
  }
}
