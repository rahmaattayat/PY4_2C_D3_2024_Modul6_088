import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:logbook_app_088/features/vision/vision_controller.dart';
import 'package:logbook_app_088/theme/app_colors.dart';
import 'package:permission_handler/permission_handler.dart';

class VisionOverlayPainter extends CustomPainter {
  final double normalizedX;
  final double normalizedY;
  final double normalizedSize;
  final String label;
  final bool showOverlay;

  VisionOverlayPainter({
    required this.normalizedX,
    required this.normalizedY,
    required this.normalizedSize,
    required this.label,
    required this.showOverlay,
  });

  bool get _isHeavyDamage => label.contains('D40') || label.contains('D20');

  Color get _primaryColor =>
      _isHeavyDamage ? Colors.redAccent : Colors.amber.shade700;

  @override
  void paint(Canvas canvas, Size size) {
    if (!showOverlay) return;

    final centerX = size.width / 2;
    final centerY = size.height / 2;

    final crosshairPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke;

    canvas.drawLine(
      Offset(centerX - 18, centerY),
      Offset(centerX + 18, centerY),
      crosshairPaint,
    );

    canvas.drawLine(
      Offset(centerX, centerY - 18),
      Offset(centerX, centerY + 18),
      crosshairPaint,
    );

    final boxSize = size.width * normalizedSize;
    final left = normalizedX * (size.width - boxSize);
    final top = normalizedY * (size.height - boxSize);

    final detectionRect = Rect.fromLTWH(left, top, boxSize, boxSize);

    final shadowPaint = Paint()
      ..color = Colors.black.withOpacity(0.22)
      ..strokeWidth = 6.0
      ..style = PaintingStyle.stroke
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);

    final detectionPaint = Paint()
      ..color = _primaryColor
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke;

    canvas.drawRect(detectionRect.shift(const Offset(0, 1.5)), shadowPaint);
    canvas.drawRect(detectionRect, detectionPaint);

    final labelPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.bold,
          shadows: [
            Shadow(
              color: Colors.black54,
              blurRadius: 6,
              offset: Offset(0, 1.5),
            ),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    labelPainter.layout();

    double labelX = left;
    double labelY = top - 30;

    if (labelY < 0) {
      labelY = top + boxSize + 6;
    }

    if (labelX + labelPainter.width + 16 > size.width) {
      labelX = size.width - labelPainter.width - 16;
    }

    final labelBgRect = Rect.fromLTWH(
      labelX - 8,
      labelY - 4,
      labelPainter.width + 16,
      labelPainter.height + 8,
    );

    final labelBgPaint = Paint()
      ..color = _primaryColor.withOpacity(0.92)
      ..style = PaintingStyle.fill;

    final labelBorderPaint = Paint()
      ..color = Colors.white.withOpacity(0.35)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    final rrect = RRect.fromRectAndRadius(
      labelBgRect,
      const Radius.circular(10),
    );

    canvas.drawShadow(
      Path()..addRRect(rrect),
      Colors.black.withOpacity(0.30),
      4,
      false,
    );
    canvas.drawRRect(rrect, labelBgPaint);
    canvas.drawRRect(rrect, labelBorderPaint);

    labelPainter.paint(canvas, Offset(labelX, labelY));
  }

  @override
  bool shouldRepaint(covariant VisionOverlayPainter oldDelegate) {
    return oldDelegate.normalizedX != normalizedX ||
        oldDelegate.normalizedY != normalizedY ||
        oldDelegate.normalizedSize != normalizedSize ||
        oldDelegate.label != label ||
        oldDelegate.showOverlay != showOverlay;
  }
}

class HistogramPainter extends CustomPainter {
  final List<double> bins;

  HistogramPainter({required this.bins});

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()
      ..color = Colors.black.withOpacity(0.12)
      ..style = PaintingStyle.fill;

    final gridPaint = Paint()
      ..color = Colors.white.withOpacity(0.12)
      ..strokeWidth = 1;

    final barPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Colors.white70, Colors.amberAccent],
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
      ).createShader(Rect.fromLTWH(0, 0, 200, 60));

    final borderPaint = Paint()
      ..color = Colors.white.withOpacity(0.18)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    final rect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(14),
    );

    canvas.drawRRect(rect, bgPaint);
    canvas.drawRRect(rect, borderPaint);

    for (int i = 1; i <= 3; i++) {
      final y = size.height * (i / 4);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final count = bins.length;
    final barWidth = size.width / (count * 1.4);
    final gap = barWidth * 0.4;

    double x = gap / 2;
    for (final value in bins) {
      final barHeight = value * (size.height - 10);
      final barRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          x,
          size.height - barHeight - 5,
          barWidth,
          barHeight.clamp(3, size.height - 8),
        ),
        const Radius.circular(6),
      );
      canvas.drawRRect(barRect, barPaint);
      x += barWidth + gap;
    }
  }

  @override
  bool shouldRepaint(covariant HistogramPainter oldDelegate) {
    return oldDelegate.bins != bins;
  }
}

class VisionView extends StatefulWidget {
  const VisionView({super.key});

  @override
  State<VisionView> createState() => _VisionViewState();
}

class _VisionViewState extends State<VisionView> {
  late final VisionController _visionController = VisionController();
  Timer? _mockDetectionTimer;
  final Random _random = Random();

  bool _showOverlay = true;
  bool _showPcdPanel = false;

  double _normalizedX = 0.25;
  double _normalizedY = 0.25;
  double _normalizedSize = 0.35;
  String _mockLabel = '[D40] POTHOLE - 92%';

  Future<ui.Image>? _edgeImageFuture;
  String? _edgeImageForPath;

  bool _prevHasCaptured = false;

  @override
  void initState() {
    super.initState();
    _startMockDetection();
    _visionController.addListener(_onControllerChange);
  }

  void _onControllerChange() {
    final nowCaptured = _visionController.hasCapturedResult;

    if (!_prevHasCaptured && nowCaptured) {
      if (mounted) {
        setState(() {
          _showPcdPanel = _visionController.isGalleryResult;
          _edgeImageFuture = null;
          _edgeImageForPath = null;
        });
      }
    }

    if (_prevHasCaptured && !nowCaptured) {
      if (mounted) {
        setState(() {
          _showPcdPanel = false;
          _edgeImageFuture = null;
          _edgeImageForPath = null;
        });
      }
    }

    _prevHasCaptured = nowCaptured;
  }

  void _startMockDetection() {
    _moveMockDetection();

    _mockDetectionTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) return;
      setState(() {
        _moveMockDetection();
      });
    });
  }

  void _moveMockDetection() {
    _normalizedSize = 0.22 + (_random.nextDouble() * 0.18);
    _normalizedX = _random.nextDouble();
    _normalizedY = _random.nextDouble();

    if (_normalizedX > 1 - _normalizedSize) {
      _normalizedX = 1 - _normalizedSize;
    }
    if (_normalizedY > 1 - _normalizedSize) {
      _normalizedY = 1 - _normalizedSize;
    }

    final labels = <String>[
      '[D40] POTHOLE - 92%',
      '[D20] ALLIGATOR CRACK - 88%',
      '[D10] TRANSVERSE CRACK - 85%',
      '[D00] LONGITUDINAL CRACK - 81%',
    ];

    _mockLabel = labels[_random.nextInt(labels.length)];
  }

  Future<void> _openAppSettings() async {
    await openAppSettings();
  }

  Future<void> _pickFromGallery() async {
    setState(() {
      _showPcdPanel = false;
      _edgeImageFuture = null;
      _edgeImageForPath = null;
    });
    await _visionController.pickImageFromGallery();
  }

  List<double> _buildColorMatrix(VisionController controller) {
    final double c = controller.contrast;
    final double b = controller.brightness * 255.0;
    final double t = 128 * (1 - c) + b;

    if (controller.isGrayscaleEnabled && !controller.edgeDetectionEnabled) {
      const double r = 0.2126;
      const double g = 0.7152;
      const double bl = 0.0722;

      return <double>[
        c * r, c * g, c * bl, 0, t,
        c * r, c * g, c * bl, 0, t,
        c * r, c * g, c * bl, 0, t,
        0, 0, 0, 1, 0,
      ];
    }

    return <double>[
      c, 0, 0, 0, t,
      0, c, 0, 0, t,
      0, 0, c, 0, t,
      0, 0, 0, 1, 0,
    ];
  }

  List<double> _buildHistogramEqualizationMatrix() {
    final avg = _visionController.averageLuma;
    final boost = avg < 90
        ? 1.55
        : avg > 170
            ? 1.22
            : 1.38;
    final offset = 128 * (1 - boost);

    return <double>[
      boost, 0, 0, 0, offset,
      0, boost, 0, 0, offset,
      0, 0, boost, 0, offset,
      0, 0, 0, 1, 0,
    ];
  }

  Future<ui.Image> _computeSobelEdgeImage(String path) async {
    final file = File(path);
    final bytes = await file.readAsBytes();

    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final descriptor = await ui.ImageDescriptor.encoded(buffer);

    final int srcW = descriptor.width;
    final int srcH = descriptor.height;
    final int targetW = srcW > 480 ? 480 : srcW;
    final int targetH = srcH > 480 ? 480 : srcH;

    final codec = await descriptor.instantiateCodec(
      targetWidth: targetW,
      targetHeight: targetH,
    );
    final frame = await codec.getNextFrame();
    final img = frame.image;

    final byteData = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (byteData == null) throw Exception('Failed to decode image bytes');

    final rgba = byteData.buffer.asUint8List();
    final w = img.width;
    final h = img.height;

    final gray = Uint8List(w * h);
    for (int i = 0; i < w * h; i++) {
      final r = rgba[i * 4];
      final g = rgba[i * 4 + 1];
      final b = rgba[i * 4 + 2];
      gray[i] = (0.299 * r + 0.587 * g + 0.114 * b).round().clamp(0, 255);
    }

    final output = Uint8List(w * h * 4);

    for (int i = 0; i < w * h * 4; i += 4) {
      output[i + 3] = 255;
    }

    for (int y = 1; y < h - 1; y++) {
      for (int x = 1; x < w - 1; x++) {
        final int gx =
            -gray[(y - 1) * w + (x - 1)] +
             gray[(y - 1) * w + (x + 1)] +
            -2 * gray[y * w + (x - 1)] +
             2 * gray[y * w + (x + 1)] +
            -gray[(y + 1) * w + (x - 1)] +
             gray[(y + 1) * w + (x + 1)];

        final int gy =
            -gray[(y - 1) * w + (x - 1)] +
            -2 * gray[(y - 1) * w + x] +
            -gray[(y - 1) * w + (x + 1)] +
             gray[(y + 1) * w + (x - 1)] +
             2 * gray[(y + 1) * w + x] +
             gray[(y + 1) * w + (x + 1)];

        final int mag = sqrt((gx * gx + gy * gy).toDouble())
            .round()
            .clamp(0, 255);

        final int idx = (y * w + x) * 4;
        output[idx] = mag;
        output[idx + 1] = mag;
        output[idx + 2] = mag;
        output[idx + 3] = 255;
      }
    }

    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      output,
      w,
      h,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    return completer.future;
  }

  Future<ui.Image> _getOrComputeEdgeImage(String path) {
    if (_edgeImageForPath != path || _edgeImageFuture == null) {
      _edgeImageForPath = path;
      _edgeImageFuture = _computeSobelEdgeImage(path);
    }
    return _edgeImageFuture!;
  }

  Widget _buildIconControlButton({
    required IconData icon,
    required VoidCallback? onTap,
    required bool isActive,
    bool isPrimary = false,
    double size = 56,
  }) {
    return Material(
      color: isPrimary
          ? kPink
          : (isActive
              ? Colors.white.withOpacity(0.22)
              : Colors.black.withOpacity(0.35)),
      shape: const CircleBorder(),
      elevation: isPrimary ? 8 : 0,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(
            icon,
            color: isPrimary
                ? Colors.white
                : (isActive ? Colors.white : Colors.white70),
            size: isPrimary ? 28 : 24,
          ),
        ),
      ),
    );
  }

  Widget _buildBottomControlDock() {
    final bool hasResult = _visionController.hasCapturedResult;

    return SafeArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.28),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: Colors.white.withOpacity(0.12),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildIconControlButton(
                  icon: Icons.photo_library_rounded,
                  onTap: _visionController.isCapturing ? null : _pickFromGallery,
                  isActive: _visionController.isGalleryResult,
                ),
                _buildIconControlButton(
                  icon: Icons.tune_rounded,
                  onTap: () {
                    setState(() {
                      _showPcdPanel = !_showPcdPanel;
                    });
                  },
                  isActive: _showPcdPanel,
                ),
                _buildIconControlButton(
                  icon: hasResult
                      ? Icons.camera_alt_rounded
                      : Icons.camera_alt_rounded,
                  onTap: _visionController.isCapturing
                      ? null
                      : (hasResult
                          ? _visionController.retakePhoto
                          : _visionController.captureAndAnalyze),
                  isActive: true,
                  isPrimary: true,
                  size: 72,
                ),
                _buildIconControlButton(
                  icon: _showOverlay
                      ? Icons.layers_rounded
                      : Icons.layers_clear_rounded,
                  onTap: () {
                    setState(() {
                      _showOverlay = !_showOverlay;
                    });
                  },
                  isActive: _showOverlay,
                ),
                _buildIconControlButton(
                  icon: _visionController.isTorchOn
                      ? Icons.flashlight_on_rounded
                      : Icons.flashlight_off_rounded,
                  onTap: _visionController.toggleTorch,
                  isActive: _visionController.isTorchOn,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusChip() {
    if (_showPcdPanel) return const SizedBox.shrink();

    final isHeavy = _mockLabel.contains('D40') || _mockLabel.contains('D20');
    final chipColor = isHeavy ? Colors.redAccent : Colors.amber.shade700;

    return SafeArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.only(
            left: 18,
            right: 18,
            bottom: 116,
          ),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.42),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: Colors.white.withOpacity(0.18),
                width: 1.2,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.radar_rounded,
                  size: 17,
                  color: _showOverlay ? chipColor : Colors.white.withOpacity(0.9),
                ),
                const SizedBox(width: 9),
                Flexible(
                  child: Text(
                    _visionController.pcdSummary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.2,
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

  Widget _buildHistogramCard() {
    if (!_visionController.showHistogram) return const SizedBox.shrink();
    if (!_visionController.hasCapturedResult) return const SizedBox.shrink();

    return SafeArea(
      child: Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: const EdgeInsets.only(top: 14, left: 12),
          child: Container(
            width: 168,
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.34),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: Colors.white.withOpacity(0.14),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Histogram Result',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 60,
                  child: CustomPaint(
                    painter: HistogramPainter(
                      bins: _visionController.histogramBins,
                    ),
                    size: const Size(double.infinity, 60),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Luma avg: ${_visionController.averageLuma.toStringAsFixed(0)}',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.86),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPcdPanel() {
    final bool hasResult = _visionController.hasCapturedResult;
    final bool lockFilters = _visionController.hasCapturedResult &&
        !_visionController.canAdjustFiltersAfterResult;

    final String helperText = !hasResult
        ? 'Mode kamera: pilih filter dulu, lalu tekan tombol kamera.'
        : (_visionController.isGalleryResult
            ? 'Mode galeri: gambar sudah dipilih, sekarang atur PCD tools.'
            : 'Filter sudah diterapkan dari mode kamera. Foto ulang untuk mencoba filter lain.');

    return SafeArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: AnimatedSlide(
          duration: const Duration(milliseconds: 260),
          offset: _showPcdPanel ? Offset.zero : const Offset(0, 1.2),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 220),
            opacity: _showPcdPanel ? 1 : 0,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 112),
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.56),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.14),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.auto_fix_high_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'PCD Tools',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                            ),
                          ),
                        ),
                        if (!lockFilters)
                          TextButton(
                            onPressed: _visionController.resetPcdFilters,
                            style: TextButton.styleFrom(
                              minimumSize: Size.zero,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text(
                              'Reset',
                              style: TextStyle(color: Colors.white70),
                            ),
                          ),
                        GestureDetector(
                          onTap: () => setState(() => _showPcdPanel = false),
                          child: const Icon(
                            Icons.close_rounded,
                            color: Colors.white70,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        helperText,
                        style: TextStyle(
                          color: lockFilters
                              ? Colors.amberAccent.withOpacity(0.85)
                              : Colors.white.withOpacity(0.74),
                          fontSize: 11.8,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    IgnorePointer(
                      ignoring: lockFilters,
                      child: Opacity(
                        opacity: lockFilters ? 0.45 : 1.0,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Wrap(
                              spacing: 10,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: [
                                _buildFilterChip(
                                  label: 'Grayscale',
                                  selected:
                                      _visionController.isGrayscaleEnabled,
                                  onTap: _visionController.toggleGrayscale,
                                ),
                                _buildFilterChip(
                                  label: 'Histogram',
                                  selected: _visionController.showHistogram,
                                  onTap: _visionController.toggleHistogram,
                                ),
                                _buildFilterChip(
                                  label: 'Edge Detect',
                                  selected:
                                      _visionController.edgeDetectionEnabled,
                                  onTap:
                                      _visionController.toggleEdgeDetection,
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            _buildSliderRow(
                              title: 'Contrast',
                              valueText:
                                  _visionController.contrast.toStringAsFixed(2),
                              value: _visionController.contrast,
                              min: 0.6,
                              max: 1.8,
                              onChanged: _visionController.setContrast,
                            ),
                            _buildSliderRow(
                              title: 'Brightness',
                              valueText: _visionController.brightness
                                  .toStringAsFixed(2),
                              value: _visionController.brightness,
                              min: -0.4,
                              max: 0.4,
                              onChanged: _visionController.setBrightness,
                            ),
                            _buildSliderRow(
                              title: 'Convolution Blur',
                              valueText:
                                  _visionController.blurSigma.toStringAsFixed(1),
                              value: _visionController.blurSigma,
                              min: 0.0,
                              max: 3.0,
                              onChanged: _visionController.setBlurSigma,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? kPink.withOpacity(0.75)
              : Colors.white.withOpacity(0.92),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? kPink : Colors.white.withOpacity(0.28),
            width: 1.4,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected) ...[
              const Icon(Icons.check_rounded, size: 14, color: Colors.white),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : Colors.black87,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSliderRow({
    required String title,
    required String valueText,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.8,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              valueText,
              style: TextStyle(
                color: Colors.white.withOpacity(0.84),
                fontSize: 12,
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderThemeData(
            activeTrackColor: Colors.white,
            inactiveTrackColor: Colors.white.withOpacity(0.18),
            thumbColor: kPink,
            overlayColor: kPink.withOpacity(0.18),
            trackHeight: 3.2,
          ),
          child: Slider(
            value: value,
            min: min,
            max: max,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  Widget _buildLoadingState() {
    return Container(
      color: const Color(0xFFF8F1F6),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  color: kPink.withOpacity(0.10),
                  shape: BoxShape.circle,
                ),
                child: const Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator(
                    strokeWidth: 4,
                    valueColor: AlwaysStoppedAnimation<Color>(kPink),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Menghubungkan ke Sensor Visual...',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: kPinkDeep,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Mohon tunggu sebentar, kamera sedang disiapkan agar preview tampil stabil.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey.shade700,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    final canOpenSettings = _visionController.isPermissionDeniedPermanently ||
        (_visionController.errorMessage?.contains('No Camera Access') ?? false);

    return Container(
      color: const Color(0xFFF8F1F6),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
              border: Border.all(
                color: Colors.redAccent.withOpacity(0.15),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withOpacity(0.10),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.camera_alt_rounded,
                    color: Colors.redAccent,
                    size: 32,
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'No Camera Access',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: kPinkDeep,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _visionController.errorMessage ?? 'Kamera tidak dapat diakses.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.grey.shade700,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 22),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.center,
                  children: [
                    ElevatedButton.icon(
                      onPressed: _visionController.retry,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kPink,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 14,
                        ),
                      ),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Coba Lagi'),
                    ),
                    if (canOpenSettings)
                      OutlinedButton.icon(
                        onPressed: _openAppSettings,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: kPinkDeep,
                          side: BorderSide(
                            color: kPink.withOpacity(0.35),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 14,
                          ),
                        ),
                        icon: const Icon(Icons.settings_rounded),
                        label: const Text('Open Settings'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCoverCameraPreview() {
    final controller = _visionController.controller;
    if (controller == null || !controller.value.isInitialized) {
      return const SizedBox.shrink();
    }

    final previewSize = controller.value.previewSize;
    if (previewSize == null) {
      return CameraPreview(controller);
    }

    final double previewWidth = previewSize.height;
    final double previewHeight = previewSize.width;

    return SizedBox.expand(
      child: ClipRect(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: previewWidth,
            height: previewHeight,
            child: CameraPreview(controller),
          ),
        ),
      ),
    );
  }

  Widget _buildProcessedImageView(String path) {
    final file = File(path);

    Widget imageWidget;

    if (_visionController.edgeDetectionEnabled) {
      imageWidget = FutureBuilder<ui.Image>(
        future: _getOrComputeEdgeImage(path),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.white),
            );
          }
          if (!snapshot.hasData) {
            return Image.file(file, fit: BoxFit.cover);
          }
          return RawImage(
            image: snapshot.data,
            fit: BoxFit.cover,
          );
        },
      );
    } else {
      Widget base = Image.file(
        file,
        fit: BoxFit.cover,
      );

      final bool needColorMatrix = _visionController.isGrayscaleEnabled ||
          _visionController.contrast != 1.0 ||
          _visionController.brightness != 0.0;

      if (needColorMatrix) {
        base = ColorFiltered(
          colorFilter: ColorFilter.matrix(_buildColorMatrix(_visionController)),
          child: base,
        );
      }

      if (_visionController.showHistogram) {
        base = ColorFiltered(
          colorFilter: ColorFilter.matrix(_buildHistogramEqualizationMatrix()),
          child: base,
        );
      }

      if (_visionController.blurSigma > 0.0) {
        base = ImageFiltered(
          imageFilter: ui.ImageFilter.blur(
            sigmaX: _visionController.blurSigma,
            sigmaY: _visionController.blurSigma,
          ),
          child: base,
        );
      }

      imageWidget = base;
    }

    return SizedBox.expand(
      child: ClipRect(
        child: imageWidget,
      ),
    );
  }

  @override
  void dispose() {
    _mockDetectionTimer?.cancel();
    _visionController.removeListener(_onControllerChange);
    _visionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _visionController,
      builder: (context, _) {
        final showPreviewOverlay = !_visionController.isLoading &&
            _visionController.errorMessage == null &&
            !_visionController.hasCapturedResult;

        return Scaffold(
          backgroundColor: const Color(0xFFF8F1F6),
          appBar: AppBar(
            title: const Text('Smart-Patrol Vision'),
            backgroundColor: kPink,
            foregroundColor: Colors.white,
          ),
          body: _visionController.isLoading
              ? _buildLoadingState()
              : (_visionController.errorMessage != null &&
                      !_visionController.hasCapturedResult &&
                      !_visionController.isInitialized)
                  ? _buildErrorState()
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        if (_visionController.hasCapturedResult)
                          _buildProcessedImageView(
                            _visionController.capturedImagePath!,
                          )
                        else
                          _buildCoverCameraPreview(),
                        if (showPreviewOverlay)
                          Positioned.fill(
                            child: CustomPaint(
                              painter: VisionOverlayPainter(
                                normalizedX: _normalizedX,
                                normalizedY: _normalizedY,
                                normalizedSize: _normalizedSize,
                                label: _mockLabel,
                                showOverlay: _showOverlay,
                              ),
                            ),
                          ),
                        _buildHistogramCard(),
                        _buildStatusChip(),
                        _buildPcdPanel(),
                        _buildBottomControlDock(),
                      ],
                    ),
        );
      },
    );
  }
}