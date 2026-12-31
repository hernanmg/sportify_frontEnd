import 'package:flutter/material.dart';
import 'package:sportify_amateur/core/theme/keepsync_colors.dart';
import 'package:sportify_amateur/core/widgets/image_from_url_or_data.dart';

/// Avatar de jugador: foto de perfil o inicial del nombre.
/// Si la foto no carga, vuelve a mostrar la inicial.
class PlayerAvatar extends StatelessWidget {
  final String? avatarUrl;
  final String displayName;
  final double radius;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final String? badgeText;

  const PlayerAvatar({
    super.key,
    this.avatarUrl,
    required this.displayName,
    this.radius = 20,
    this.backgroundColor,
    this.foregroundColor,
    this.badgeText,
  });

  String get _initial {
    final t = displayName.trim();
    if (t.isEmpty) return '?';
    return t.characters.first.toUpperCase();
  }

  Color _foreground(ColorScheme scheme) {
    if (foregroundColor != null) return foregroundColor!;
    final bg = backgroundColor;
    if (bg == null) return scheme.onPrimaryContainer;
    // Fondos translúcidos se apoyan sobre la superficie del tema.
    if (bg.a < 0.5) return scheme.onSurface;
    return ThemeData.estimateBrightnessForColor(bg) == Brightness.dark
        ? KeepSyncColors.white
        : KeepSyncColors.ink;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = backgroundColor ?? scheme.primaryContainer;
    final url = avatarUrl?.trim();
    final hasImage = ImageFromUrlOrData.provider(url) != null;
    final size = radius * 2;

    final fallback = Container(
      width: size,
      height: size,
      color: bg,
      alignment: Alignment.center,
      child: Text(
        badgeText ?? _initial,
        maxLines: 1,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: radius * 0.85,
          color: _foreground(scheme),
        ),
      ),
    );

    final Widget avatar = ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: hasImage
            ? ImageFromUrlOrData(
                imageUrl: url,
                width: size,
                height: size,
                fit: BoxFit.cover,
                placeholder: fallback,
                errorWidget: fallback,
              )
            : fallback,
      ),
    );

    if (badgeText != null && hasImage) {
      return Stack(
        clipBehavior: Clip.none,
        children: [
          avatar,
          Positioned(
            right: -2,
            bottom: -2,
            child: CircleAvatar(
              radius: radius * 0.45,
              backgroundColor: scheme.secondary,
              child: Text(
                badgeText!,
                maxLines: 1,
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: radius * 0.4,
                  fontWeight: FontWeight.bold,
                  color: scheme.onSecondary,
                ),
              ),
            ),
          ),
        ],
      );
    }

    return avatar;
  }
}
