import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:sevanest_customer/app/theme/tokens.dart';
import 'package:sevanest_customer/app/theme/typography.dart';
import 'package:sevanest_customer/features/addresses/presentation/widgets/home_photo_field.dart'
    show PhotoCheck, checkPhoto;
import 'package:sevanest_customer/l10n/gen/app_localizations.dart';

/// Computes the exact source image crop square from [viewportSize], [zoom], and [pan].
Rect computeSquareCropRect({
  required Size imageSize,
  required double viewportSize,
  required double zoom,
  required Offset pan,
}) {
  final imageW = imageSize.width;
  final imageH = imageSize.height;
  final baseScale = math.max(viewportSize / imageW, viewportSize / imageH);
  final scale = baseScale * zoom;
  final drawnW = imageW * scale;
  final drawnH = imageH * scale;
  final maxPanX = math.max(0.0, (drawnW - viewportSize) / 2);
  final maxPanY = math.max(0.0, (drawnH - viewportSize) / 2);
  final clampedPan = Offset(
    pan.dx.clamp(-maxPanX, maxPanX),
    pan.dy.clamp(-maxPanY, maxPanY),
  );
  final left = (viewportSize - drawnW) / 2 + clampedPan.dx;
  final top = (viewportSize - drawnH) / 2 + clampedPan.dy;
  final double srcSide = (viewportSize / scale)
      .clamp(1.0, math.min(imageW, imageH))
      .toDouble();
  final double srcLeft = (-left / scale)
      .clamp(0.0, math.max(0.0, imageW - srcSide))
      .toDouble();
  final double srcTop = (-top / scale)
      .clamp(0.0, math.max(0.0, imageH - srcSide))
      .toDouble();
  return Rect.fromLTWH(srcLeft, srcTop, srcSide, srcSide);
}

/// Decodes raw JPEG/PNG bytes and rejects empty or corrupted files.
Future<ui.Image> decodeProfilePhoto(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  try {
    final frame = await codec.getNextFrame();
    if (frame.image.width <= 0 || frame.image.height <= 0) {
      frame.image.dispose();
      throw const FormatException('photo format');
    }
    return frame.image;
  } finally {
    codec.dispose();
  }
}

/// Renders [srcRect] from [image] to PNG bytes sized within the 5 MB upload ceiling.
Future<Uint8List> encodeCroppedProfilePhoto(
  ui.Image image,
  Rect srcRect,
) async {
  Future<Uint8List?> render(int px) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawImageRect(
      image,
      srcRect,
      Rect.fromLTWH(0, 0, px.toDouble(), px.toDouble()),
      Paint()..filterQuality = FilterQuality.high,
    );
    final cropped = await recorder.endRecording().toImage(px, px);
    try {
      final data = await cropped.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    } finally {
      cropped.dispose();
    }
  }

  final preferred = srcRect.width.round().clamp(64, 800);
  var out = await render(preferred);
  if (out != null && checkPhoto(out) == PhotoCheck.tooBig && preferred > 400) {
    out = await render(400);
  }
  if (out == null || checkPhoto(out) == PhotoCheck.badFormat) {
    throw const FormatException('photo format');
  }
  if (checkPhoto(out) == PhotoCheck.tooBig) {
    throw const FormatException('photo too big');
  }
  return out;
}

/// Shows an interactive circular crop, zoom, and reposition dialog for a decoded profile photo.
/// Returns cropped PNG bytes when confirmed, or `null` when cancelled.
Future<Uint8List?> showProfilePhotoCropSheet(
  BuildContext context, {
  required ui.Image image,
}) => showDialog<Uint8List>(
  context: context,
  barrierDismissible: true,
  useSafeArea: true,
  builder: (_) => _ProfilePhotoCropDialog(image: image),
);

class _ProfilePhotoCropDialog extends StatefulWidget {
  const _ProfilePhotoCropDialog({required this.image});
  final ui.Image image;

  @override
  State<_ProfilePhotoCropDialog> createState() =>
      _ProfilePhotoCropDialogState();
}

class _ProfilePhotoCropDialogState extends State<_ProfilePhotoCropDialog> {
  static const _minZoom = 1.0;
  static const _maxZoom = 4.0;

  late final ui.Image _image = widget.image.clone();
  double _zoom = 1.0;
  double _startZoom = 1.0;
  Offset _pan = Offset.zero;
  double _viewport = 260;
  bool _exporting = false;
  String? _error;

  @override
  void dispose() {
    _image.dispose();
    super.dispose();
  }

  Size get _imageSize =>
      Size(_image.width.toDouble(), _image.height.toDouble());

  Offset _clampPan(Offset candidate, double zoom, double viewport) {
    final baseScale = math.max(
      viewport / _imageSize.width,
      viewport / _imageSize.height,
    );
    final scale = baseScale * zoom;
    final drawnW = _imageSize.width * scale;
    final drawnH = _imageSize.height * scale;
    final maxX = math.max(0.0, (drawnW - viewport) / 2);
    final maxY = math.max(0.0, (drawnH - viewport) / 2);
    return Offset(
      candidate.dx.clamp(-maxX, maxX),
      candidate.dy.clamp(-maxY, maxY),
    );
  }

  void _setZoom(double next) {
    final clamped = next.clamp(_minZoom, _maxZoom);
    setState(() {
      _zoom = clamped;
      _pan = _clampPan(_pan, _zoom, _viewport);
      _error = null;
    });
  }

  Future<void> _confirm() async {
    if (_exporting) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _exporting = true;
      _error = null;
    });
    try {
      final src = computeSquareCropRect(
        imageSize: _imageSize,
        viewportSize: _viewport,
        zoom: _zoom,
        pan: _pan,
      );
      final bytes = await encodeCroppedProfilePhoto(_image, src);
      if (mounted) Navigator.of(context).pop(bytes);
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() {
        _exporting = false;
        _error = e.message == 'photo too big'
            ? l10n.profilePhotoTooBig
            : l10n.profilePhotoCropFailed;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _exporting = false;
        _error = l10n.profilePhotoCropFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Dialog(
      key: const Key('profile_photo_crop_sheet'),
      backgroundColor: AppColors.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        l10n.profilePhotoCropTitle,
                        style: AppText.screenTitle.copyWith(
                          color: AppColors.navyDeep,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('profile_photo_crop_close_btn'),
                    tooltip: l10n.profilePhotoCropCancel,
                    onPressed: _exporting
                        ? null
                        : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                l10n.profilePhotoCropHint,
                style: AppText.body.copyWith(color: AppColors.slate700),
              ),
              const SizedBox(height: 16),
              Center(
                child: LayoutBuilder(
                  builder: (_, c) {
                    final side = math
                        .min(c.maxWidth, 280.0)
                        .clamp(180.0, 280.0);
                    _viewport = side;
                    return GestureDetector(
                      key: const Key('profile_photo_crop_viewer'),
                      onScaleStart: (_) => _startZoom = _zoom,
                      onScaleUpdate: (d) {
                        if (_exporting) return;
                        setState(() {
                          _zoom = (_startZoom * d.scale).clamp(
                            _minZoom,
                            _maxZoom,
                          );
                          _pan = _clampPan(
                            _pan + d.focalPointDelta,
                            _zoom,
                            side,
                          );
                          _error = null;
                        });
                      },
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: SizedBox.square(
                          dimension: side,
                          child: CustomPaint(
                            painter: _CropPreviewPainter(
                              image: _image,
                              zoom: _zoom,
                              pan: _pan,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  IconButton(
                    key: const Key('profile_photo_zoom_out_btn'),
                    tooltip: l10n.profilePhotoCropZoomOut,
                    onPressed: _exporting || _zoom <= _minZoom
                        ? null
                        : () => _setZoom(_zoom - 0.5),
                    icon: const Icon(Icons.zoom_out_rounded),
                  ),
                  Expanded(
                    child: Slider(
                      key: const Key('profile_photo_zoom_slider'),
                      value: _zoom,
                      min: _minZoom,
                      max: _maxZoom,
                      activeColor: AppColors.teal,
                      onChanged: _exporting ? null : _setZoom,
                    ),
                  ),
                  IconButton(
                    key: const Key('profile_photo_zoom_in_btn'),
                    tooltip: l10n.profilePhotoCropZoomIn,
                    onPressed: _exporting || _zoom >= _maxZoom
                        ? null
                        : () => _setZoom(_zoom + 0.5),
                    icon: const Icon(Icons.zoom_in_rounded),
                  ),
                ],
              ),
              Text(
                l10n.profilePhotoMaxSizeHint,
                textAlign: TextAlign.center,
                style: AppText.meta.copyWith(color: AppColors.slate700),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  key: const Key('profile_photo_crop_error'),
                  textAlign: TextAlign.center,
                  style: AppText.meta.copyWith(color: AppColors.red700),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('profile_photo_crop_cancel_btn'),
                      onPressed: _exporting
                          ? null
                          : () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(l10n.profilePhotoCropCancel),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      key: const Key('profile_photo_crop_confirm_btn'),
                      onPressed: _exporting ? null : _confirm,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        backgroundColor: AppColors.teal,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _exporting
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.surface,
                              ),
                            )
                          : Text(l10n.profilePhotoCropConfirm),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CropPreviewPainter extends CustomPainter {
  const _CropPreviewPainter({
    required this.image,
    required this.zoom,
    required this.pan,
  });

  final ui.Image image;
  final double zoom;
  final Offset pan;

  @override
  void paint(Canvas canvas, Size size) {
    final viewport = size.width;
    final imageW = image.width.toDouble();
    final imageH = image.height.toDouble();
    final baseScale = math.max(viewport / imageW, viewport / imageH);
    final scale = baseScale * zoom;
    final drawnW = imageW * scale;
    final drawnH = imageH * scale;
    final maxPanX = math.max(0.0, (drawnW - viewport) / 2);
    final maxPanY = math.max(0.0, (drawnH - viewport) / 2);
    final clampedPan = Offset(
      pan.dx.clamp(-maxPanX, maxPanX),
      pan.dy.clamp(-maxPanY, maxPanY),
    );
    final dstRect = Rect.fromLTWH(
      (viewport - drawnW) / 2 + clampedPan.dx,
      (viewport - drawnH) / 2 + clampedPan.dy,
      drawnW,
      drawnH,
    );

    canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.navyDeep);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, imageW, imageH),
      dstRect,
      Paint()..filterQuality = FilterQuality.medium,
    );

    final mask = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addOval(
        Rect.fromCircle(center: size.center(Offset.zero), radius: viewport / 2),
      );
    canvas.drawPath(
      mask,
      Paint()..color = AppColors.navyDeep.withValues(alpha: 0.56),
    );
    canvas.drawCircle(
      size.center(Offset.zero),
      viewport / 2 - 1,
      Paint()
        ..color = AppColors.surface.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_CropPreviewPainter old) =>
      old.image != image || old.zoom != zoom || old.pan != pan;
}
