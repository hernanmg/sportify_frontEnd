import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:sportify_amateur/core/common/app_config.dart';

/// Muestra imagen desde URL HTTP(S), ruta relativa al backend
/// (ej. `/avatars/<token>`) o data-URI base64.
/// Preparado para migrar a CDN sin cambiar los consumidores.
class ImageFromUrlOrData extends StatelessWidget {
  final String? imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Widget? placeholder;
  final Widget? errorWidget;

  const ImageFromUrlOrData({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.placeholder,
    this.errorWidget,
  });

  /// Convierte rutas relativas en URLs absolutas contra el backend.
  /// Devuelve null si el valor no es una URL soportada.
  static String? resolveUrl(String? imageUrl, {String? baseUrl}) {
    final url = imageUrl?.trim();
    if (url == null || url.isEmpty) return null;
    final lower = url.toLowerCase();
    if (lower.startsWith('http://') || lower.startsWith('https://')) {
      return url;
    }
    if (url.startsWith('//')) return 'https:$url';
    if (url.startsWith('/')) {
      final base =
          (baseUrl ?? AppConfig.apiBaseUrl).trim().replaceAll(RegExp(r'/+$'), '');
      return '$base$url';
    }
    return null;
  }

  // Reutilizar el mismo MemoryImage evita decodificar en cada rebuild.
  static final Map<String, MemoryImage> _memoryCache = {};
  static const _memoryCacheLimit = 40;

  static ImageProvider? provider(String? imageUrl) {
    final url = imageUrl?.trim();
    if (url == null || url.isEmpty) return null;
    if (url.startsWith('data:image')) {
      final cached = _memoryCache[url];
      if (cached != null) return cached;
      try {
        final b64 = url.split(',').last;
        final image = MemoryImage(base64Decode(b64));
        if (_memoryCache.length >= _memoryCacheLimit) {
          _memoryCache.remove(_memoryCache.keys.first);
        }
        _memoryCache[url] = image;
        return image;
      } catch (_) {
        return null;
      }
    }
    final resolved = resolveUrl(url);
    return resolved == null ? null : NetworkImage(resolved);
  }

  @override
  Widget build(BuildContext context) {
    final provider = ImageFromUrlOrData.provider(imageUrl);
    if (provider == null) {
      return SizedBox(
        width: width,
        height: height,
        child: placeholder ??
            errorWidget ??
            Icon(Icons.image_not_supported, size: (height ?? 40) * 0.5),
      );
    }

    return Image(
      image: provider,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, __, ___) =>
          errorWidget ??
          Icon(Icons.broken_image, size: (height ?? 40) * 0.5),
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return SizedBox(
          width: width,
          height: height,
          child: placeholder ??
              const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        );
      },
    );
  }
}
