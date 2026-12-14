import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'package:ticklo/core/images/optimized_image.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/poster.dart';

/// Event or session poster at the top of a page: the whole poster at its own
/// shape (square, portrait or wide) on a blurred copy of itself that fades
/// into the page (D-094, D-117).
class PosterHero extends StatefulWidget {
  const PosterHero({super.key, required this.url, required this.name, this.height = 320, this.top, this.heroTag});

  final String? url;
  final String name;

  /// Poster height used while the poster loads and when there is none.
  final double height;

  /// Buttons over the hero (back, share).
  final Widget? top;

  /// Shared with the event card so the poster flies into place.
  final String? heroTag;

  @override
  State<PosterHero> createState() => _PosterHeroState();
}

class _PosterHeroState extends State<PosterHero> {
  /// Width divided by height of the real poster, once it is known.
  double? _aspect;
  ImageStream? _stream;
  ImageStreamListener? _listener;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(PosterHero old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) {
      _aspect = null;
      _resolve();
    }
  }

  void _resolve() {
    _unlisten();
    final url = widget.url;
    if (url == null || url.isEmpty) return;
    // Same provider and size as Poster, so the image decodes only once.
    final provider = ResizeImage.resizeIfNeeded(
      1080,
      null,
      CachedNetworkImageProvider(posterImageUrl(url), headers: optimizedImageHeaders),
    );
    final stream = provider.resolve(createLocalImageConfiguration(context));
    final listener = ImageStreamListener(
      (info, _) {
        final w = info.image.width, h = info.image.height;
        if (!mounted || w == 0 || h == 0) return;
        final aspect = w / h;
        if (aspect != _aspect) setState(() => _aspect = aspect);
      },
      onError: (_, _) {},
    );
    stream.addListener(listener);
    _stream = stream;
    _listener = listener;
  }

  void _unlisten() {
    if (_stream != null && _listener != null) _stream!.removeListener(_listener!);
    _stream = null;
    _listener = null;
  }

  @override
  void dispose() {
    _unlisten();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final padTop = media.padding.top;
    const side = 20.0, above = 66.0, below = 22.0;

    // Fill the width at the poster's own shape, but never taller than about
    // 60% of the screen so the event name stays in view.
    final maxW = media.size.width - side * 2;
    final maxH = (media.size.height * 0.6).clamp(260.0, 640.0);
    final aspect = _aspect ?? (maxW / widget.height);
    var w = maxW, h = maxW / aspect;
    if (h > maxH) {
      h = maxH;
      w = h * aspect;
    }

    final poster = Poster(url: widget.url, name: widget.name, fit: BoxFit.cover);
    final surface = context.colors.surface;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      height: padTop + above + h + below,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRect(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 30, sigmaY: 30, tileMode: TileMode.mirror),
              child: Opacity(opacity: 0.6, child: Poster(url: widget.url, name: widget.name)),
            ),
          ),
          // Soft tint at the top, solid page colour at the bottom so the hero
          // melts into the page instead of ending in a hard line.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0, 0.55, 1],
                colors: [
                  context.tokens.infoContainer.withValues(alpha: 0.55),
                  surface.withValues(alpha: 0.35),
                  surface,
                ],
              ),
            ),
          ),
          Positioned(
            top: padTop + above,
            left: 0,
            right: 0,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                width: w,
                height: h,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: context.colors.shadow.withValues(alpha: 0.2),
                      blurRadius: 28,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: widget.heroTag == null ? poster : Hero(tag: widget.heroTag!, child: poster),
                ),
              ),
            ),
          ),
          if (widget.top != null) Positioned(left: 16, right: 16, top: padTop + 10, child: widget.top!),
        ],
      ),
    );
  }
}
