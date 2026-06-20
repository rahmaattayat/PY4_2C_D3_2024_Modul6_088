import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

class VisionController extends ChangeNotifier with WidgetsBindingObserver {
  CameraController? controller;

  bool isInitialized = false;
  bool isLoading = false;
  bool isTorchOn = false;
  bool isCapturing = false;
  String? errorMessage;

  bool _isDisposed = false;
  bool _isReinitializing = false;

  bool isGalleryResult = false;

  bool isGrayscaleEnabled = false;
  bool showHistogram = false;
  bool edgeDetectionEnabled = false;

  double contrast = 1.0;
  double brightness = 0.0;
  double blurSigma = 0.0;

  String? capturedImagePath;

  List<double> histogramBins = List<double>.filled(16, 0.0);
  double averageLuma = 0.0;

  final ImagePicker _imagePicker = ImagePicker();

  VisionController() {
    WidgetsBinding.instance.addObserver(this);
    initCamera();
  }

  bool get isPermissionDeniedPermanently =>
      errorMessage?.contains('ditolak permanen') == true;

  bool get hasCapturedResult => capturedImagePath != null;

  bool get hasAnalysisResult =>
      averageLuma > 0 || histogramBins.any((value) => value > 0);

  bool get canAdjustFiltersAfterResult => isGalleryResult;

  String get pcdSummary {
    if (!hasCapturedResult) {
      final filterList = <String>[];
      if (isGrayscaleEnabled) filterList.add('Grayscale');
      if (showHistogram) filterList.add('Histogram EQ');
      if (contrast != 1.0) filterList.add('Contrast');
      if (brightness != 0.0) filterList.add('Brightness');
      if (blurSigma > 0.0) filterList.add('Blur');
      if (edgeDetectionEnabled) filterList.add('Edge');

      final active = filterList.isEmpty ? 'Natural' : filterList.join(', ');
      return 'PCD: $active';
    }

    final exposure = averageLuma < 75
        ? 'Gelap'
        : averageLuma > 180
            ? 'Terlalu terang'
            : 'Normal';

    final filterList = <String>[];
    if (isGrayscaleEnabled) filterList.add('Grayscale');
    if (showHistogram) filterList.add('Histogram EQ');
    if (contrast != 1.0) filterList.add('Contrast');
    if (brightness != 0.0) filterList.add('Brightness');
    if (blurSigma > 0.0) filterList.add('Blur');
    if (edgeDetectionEnabled) filterList.add('Edge');

    final active = filterList.isEmpty ? 'Natural' : filterList.join(', ');
    return 'Hasil PCD: $active • Exposure: $exposure';
  }

  Future<void> initCamera() async {
    if (_isDisposed || _isReinitializing) return;
    _isReinitializing = true;

    isLoading = true;
    errorMessage = null;
    isInitialized = false;
    notifyListeners();

    final status = await Permission.camera.request();
    if (!status.isGranted) {
      errorMessage = status.isPermanentlyDenied
          ? 'No Camera Access.\nIzin kamera ditolak permanen. Buka pengaturan untuk memberikan izin.'
          : 'No Camera Access.\nIzin kamera diperlukan untuk menampilkan preview.';
      isLoading = false;
      _isReinitializing = false;
      notifyListeners();
      return;
    }

    try {
      final oldController = controller;
      controller = null;

      if (oldController != null) {
        try {
          if (oldController.value.isStreamingImages) {
            await oldController.stopImageStream();
          }
        } catch (_) {}
        try {
          await oldController.dispose();
        } catch (_) {}
      }

      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        errorMessage = 'Tidak ada kamera terdeteksi pada perangkat ini.';
      } else {
        final selectedCamera = cameras.firstWhere(
          (camera) => camera.lensDirection == CameraLensDirection.back,
          orElse: () => cameras.first,
        );

        final newController = CameraController(
          selectedCamera,
          ResolutionPreset.medium,
          enableAudio: false,
          imageFormatGroup: ImageFormatGroup.yuv420,
        );

        controller = newController;

        await newController.initialize();
        await newController.setFlashMode(FlashMode.off);

        isTorchOn = false;
        isInitialized = newController.value.isInitialized;
      }
    } on CameraException catch (e) {
      errorMessage = 'Gagal inisialisasi kamera: ${e.code}';
    } catch (e) {
      errorMessage = 'Terjadi kesalahan saat menyiapkan kamera: $e';
    }

    isLoading = false;
    _isReinitializing = false;

    if (!_isDisposed) {
      notifyListeners();
    }
  }

  Future<void> retry() async {
    await initCamera();
  }

  Future<void> toggleTorch() async {
    final cameraController = controller;
    if (cameraController == null || !cameraController.value.isInitialized) {
      return;
    }

    try {
      if (isTorchOn) {
        await cameraController.setFlashMode(FlashMode.off);
        isTorchOn = false;
      } else {
        await cameraController.setFlashMode(FlashMode.torch);
        isTorchOn = true;
      }
      notifyListeners();
    } on CameraException {
      errorMessage = 'Torch tidak tersedia pada perangkat ini.';
      notifyListeners();
    }
  }

  void toggleGrayscale() {
    isGrayscaleEnabled = !isGrayscaleEnabled;
    notifyListeners();
  }

  void toggleHistogram() {
    showHistogram = !showHistogram;
    notifyListeners();
  }

  void toggleEdgeDetection() {
    edgeDetectionEnabled = !edgeDetectionEnabled;
    notifyListeners();
  }

  void setContrast(double value) {
    contrast = value.clamp(0.6, 1.8);
    notifyListeners();
  }

  void setBrightness(double value) {
    brightness = value.clamp(-0.4, 0.4);
    notifyListeners();
  }

  void setBlurSigma(double value) {
    blurSigma = value.clamp(0.0, 3.0);
    notifyListeners();
  }

  void resetPcdFilters() {
    isGrayscaleEnabled = false;
    showHistogram = false;
    contrast = 1.0;
    brightness = 0.0;
    blurSigma = 0.0;
    edgeDetectionEnabled = false;
    notifyListeners();
  }

  Future<void> captureAndAnalyze() async {
    final cameraController = controller;
    if (cameraController == null ||
        !cameraController.value.isInitialized ||
        isCapturing) {
      return;
    }

    try {
      isCapturing = true;
      errorMessage = null;
      isGalleryResult = false;
      notifyListeners();

      if (cameraController.value.isStreamingImages) {
        try {
          await cameraController.stopImageStream();
        } catch (_) {}
      }

      final XFile file = await cameraController.takePicture();
      await _applySelectedImage(file.path);
    } on CameraException catch (e) {
      errorMessage = 'Gagal mengambil gambar: ${e.description ?? e.code}';
    } catch (e) {
      errorMessage = 'Terjadi kesalahan saat capture: $e';
    } finally {
      isCapturing = false;
      if (!_isDisposed) {
        notifyListeners();
      }
    }
  }

  Future<void> pickImageFromGallery() async {
    if (isCapturing) return;

    try {
      isCapturing = true;
      errorMessage = null;
      resetPcdFilters();
      isGalleryResult = true;
      notifyListeners();

      final XFile? file = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 100,
      );

      if (file != null) {
        await _applySelectedImage(file.path);
      } else {
        isGalleryResult = false;
      }
    } catch (e) {
      errorMessage = 'Gagal mengambil gambar dari galeri: $e';
      isGalleryResult = false;
    } finally {
      isCapturing = false;
      if (!_isDisposed) {
        notifyListeners();
      }
    }
  }

  Future<void> _applySelectedImage(String path) async {
    capturedImagePath = path;
    await _analyzeCapturedImage(path);
  }

  Future<void> retakePhoto() async {
    capturedImagePath = null;
    isGalleryResult = false;
    _clearAnalysisResult();
    notifyListeners();

    final cameraController = controller;
    if (cameraController == null || !cameraController.value.isInitialized) {
      await initCamera();
    }
  }

  Future<void> _analyzeCapturedImage(String path) async {
    try {
      final file = File(path);
      if (!await file.exists()) return;

      final Uint8List bytes = await file.readAsBytes();

      final ui.ImmutableBuffer buffer = await ui.ImmutableBuffer.fromUint8List(
        bytes,
      );
      final ui.ImageDescriptor descriptor =
          await ui.ImageDescriptor.encoded(buffer);

      final int targetWidth = descriptor.width > 360 ? 360 : descriptor.width;
      final int targetHeight =
          descriptor.height > 360 ? 360 : descriptor.height;

      final ui.Codec codec = await descriptor.instantiateCodec(
        targetWidth: targetWidth,
        targetHeight: targetHeight,
      );
      final ui.FrameInfo frameInfo = await codec.getNextFrame();
      final ui.Image image = frameInfo.image;

      final ByteData? byteData = await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );

      if (byteData == null) return;

      final Uint8List rgba = byteData.buffer.asUint8List();
      final bins = List<double>.filled(16, 0.0);

      double total = 0;
      int count = 0;

      for (int i = 0; i < rgba.length; i += 4) {
        final int r = rgba[i];
        final int g = rgba[i + 1];
        final int b = rgba[i + 2];

        final double luma = (0.299 * r) + (0.587 * g) + (0.114 * b);
        total += luma;
        count++;

        final int binIndex = (luma ~/ 16).clamp(0, 15);
        bins[binIndex] += 1;
      }

      if (count == 0) return;

      final double maxBin = bins.reduce((a, b) => a > b ? a : b);
      histogramBins = maxBin == 0
          ? List<double>.filled(16, 0.0)
          : bins.map((e) => e / maxBin).toList();

      averageLuma = total / count;
    } catch (_) {
      histogramBins = List<double>.filled(16, 0.0);
      averageLuma = 0.0;
    }
  }

  void _clearAnalysisResult() {
    histogramBins = List<double>.filled(16, 0.0);
    averageLuma = 0.0;
  }

  Future<void> _releaseCamera() async {
    final cameraController = controller;
    if (cameraController != null) {
      try {
        if (cameraController.value.isStreamingImages) {
          await cameraController.stopImageStream();
        }
      } catch (_) {}

      try {
        await cameraController.dispose();
      } catch (_) {}
    }

    controller = null;
    isInitialized = false;
    isTorchOn = false;

    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_isDisposed) return;

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _releaseCamera();
    } else if (state == AppLifecycleState.resumed) {
      initCamera();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _releaseCamera();
    super.dispose();
  }
}