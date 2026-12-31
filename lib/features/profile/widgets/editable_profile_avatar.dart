import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sportify_amateur/core/services/user_profile_service.dart';
import 'package:sportify_amateur/core/theme/keepsync_colors.dart';
import 'package:sportify_amateur/core/utils/api_error_messages.dart';
import 'package:sportify_amateur/widgets/player_avatar.dart';

enum _AvatarAction { gallery, camera, remove }

/// Foto de perfil editable: galería, cámara o quitar.
class EditableProfileAvatar extends StatefulWidget {
  final String? avatarUrl;
  final String displayName;
  final double radius;
  final ValueChanged<String?> onChanged;

  const EditableProfileAvatar({
    super.key,
    required this.avatarUrl,
    required this.displayName,
    required this.onChanged,
    this.radius = 50,
  });

  @override
  State<EditableProfileAvatar> createState() => _EditableProfileAvatarState();
}

class _EditableProfileAvatarState extends State<EditableProfileAvatar> {
  static const _maxSide = 400.0;
  static const _maxBytes = 500 * 1024;

  final UserProfileService _service = UserProfileService();
  final ImagePicker _picker = ImagePicker();
  bool _busy = false;

  bool get _hasPhoto => widget.avatarUrl?.trim().isNotEmpty ?? false;

  Future<void> _openOptions() async {
    if (_busy) return;
    final danger = context.ks.financeNegative;
    final action = await showModalBottomSheet<_AvatarAction>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Elegir de la galería'),
              onTap: () => Navigator.pop(ctx, _AvatarAction.gallery),
            ),
            if (_picker.supportsImageSource(ImageSource.camera))
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Sacar una foto'),
                onTap: () => Navigator.pop(ctx, _AvatarAction.camera),
              ),
            if (_hasPhoto)
              ListTile(
                leading: Icon(Icons.delete_outline, color: danger),
                title: Text('Quitar foto', style: TextStyle(color: danger)),
                onTap: () => Navigator.pop(ctx, _AvatarAction.remove),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;

    switch (action) {
      case _AvatarAction.gallery:
        await _pickAndUpload(ImageSource.gallery);
      case _AvatarAction.camera:
        await _pickAndUpload(ImageSource.camera);
      case _AvatarAction.remove:
        await _remove();
    }
  }

  Future<void> _pickAndUpload(ImageSource source) async {
    final Uint8List bytes;
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: _maxSide,
        maxHeight: _maxSide,
        imageQuality: 75,
        preferredCameraDevice: CameraDevice.front,
        requestFullMetadata: false,
      );
      if (picked == null || !mounted) return;
      setState(() => _busy = true);
      bytes = await picked.readAsBytes();
    } catch (e) {
      _fail(ApiErrorMessages.from(
        e,
        fallback: source == ImageSource.camera
            ? 'No pudimos abrir la cámara. Intentá de nuevo.'
            : 'No pudimos abrir la galería. Intentá de nuevo.',
      ));
      return;
    }

    try {
      final dataUri = await _toDataUri(bytes);
      final url = await _service.updateAvatar(dataUri);
      _done(url, 'Foto de perfil actualizada');
    } catch (e) {
      _fail(ApiErrorMessages.from(
        e,
        fallback: 'No pudimos guardar la foto. Intentá de nuevo.',
      ));
    }
  }

  Future<void> _remove() async {
    setState(() => _busy = true);
    try {
      await _service.removeAvatar();
      _done(null, 'Quitamos tu foto de perfil');
    } catch (e) {
      _fail(ApiErrorMessages.from(
        e,
        fallback: 'No pudimos quitar la foto. Intentá de nuevo.',
      ));
    }
  }

  void _done(String? url, String message) {
    if (!mounted) return;
    setState(() => _busy = false);
    widget.onChanged(url);
    _snack(message, KeepSyncColors.turf);
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() => _busy = false);
    _snack(message, KeepSyncColors.flare);
  }

  void _snack(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: color),
    );
  }

  static String? _detectMime(Uint8List b) {
    if (b.length < 12) return null;
    if (b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) return 'image/jpeg';
    if (b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47) {
      return 'image/png';
    }
    if (ascii.decode(b.sublist(0, 4), allowInvalid: true) == 'RIFF' &&
        ascii.decode(b.sublist(8, 12), allowInvalid: true) == 'WEBP') {
      return 'image/webp';
    }
    return null;
  }

  /// Algunas plataformas no achican la imagen o devuelven otro formato;
  /// en ese caso se recodifica como PNG dentro del límite.
  static Future<String> _toDataUri(Uint8List bytes) async {
    final mime = _detectMime(bytes);
    if (mime != null && bytes.length <= _maxBytes) {
      return 'data:$mime;base64,${base64Encode(bytes)}';
    }

    final ui.Image source;
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      source = (await codec.getNextFrame()).image;
      codec.dispose();
    } catch (_) {
      throw Exception('Ese formato de imagen no sirve. Probá con un JPG o PNG.');
    }

    try {
      for (final side in const [400, 320, 256]) {
        final scale =
            math.min(1.0, side / math.max(source.width, source.height));
        final w = math.max(1, (source.width * scale).round());
        final h = math.max(1, (source.height * scale).round());
        final recorder = ui.PictureRecorder();
        Canvas(recorder).drawImageRect(
          source,
          Rect.fromLTWH(
              0, 0, source.width.toDouble(), source.height.toDouble()),
          Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
          Paint()..filterQuality = FilterQuality.medium,
        );
        final picture = recorder.endRecording();
        final resized = await picture.toImage(w, h);
        final data = await resized.toByteData(format: ui.ImageByteFormat.png);
        resized.dispose();
        picture.dispose();
        if (data != null && data.lengthInBytes <= _maxBytes) {
          final png = data.buffer
              .asUint8List(data.offsetInBytes, data.lengthInBytes);
          return 'data:image/png;base64,${base64Encode(png)}';
        }
      }
    } finally {
      source.dispose();
    }
    throw Exception('La foto es demasiado pesada. Probá con otra.');
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.radius * 2;
    final badge = (widget.radius * 0.66).clamp(28.0, 36.0);

    return Semantics(
      button: true,
      label: _hasPhoto ? 'Cambiar foto de perfil' : 'Agregar foto de perfil',
      child: Tooltip(
        message: _hasPhoto ? 'Cambiar foto' : 'Agregar foto',
        child: InkWell(
          onTap: _busy ? null : _openOptions,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: size,
            height: size,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                PlayerAvatar(
                  avatarUrl: widget.avatarUrl,
                  displayName: widget.displayName,
                  radius: widget.radius,
                  backgroundColor: KeepSyncColors.ink3,
                  foregroundColor: KeepSyncColors.volt,
                ),
                if (_busy)
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: KeepSyncColors.ink.withValues(alpha: 0.6),
                      ),
                      child: const Center(
                        child: SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(strokeWidth: 3),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: badge,
                    height: badge,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: KeepSyncColors.volt,
                      border: Border.all(color: KeepSyncColors.ink, width: 2),
                    ),
                    child: Icon(
                      Icons.photo_camera,
                      size: badge * 0.52,
                      color: KeepSyncColors.onVolt,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
