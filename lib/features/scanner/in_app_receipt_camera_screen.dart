import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/astralith_icon.dart';

/// Full-Screen In-App Live Camera Viewfinder for Receipt OCR (v2.5.0)
/// Stays 100% inside Astralith without launching the phone's external camera app.
/// Returns the captured/selected image file path (String?) via Navigator.pop.
class InAppReceiptCameraScreen extends StatefulWidget {
  const InAppReceiptCameraScreen({
    super.key,
    required this.languageCode,
  });

  final String languageCode;

  @override
  State<InAppReceiptCameraScreen> createState() =>
      _InAppReceiptCameraScreenState();
}

class _InAppReceiptCameraScreenState extends State<InAppReceiptCameraScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  CameraController? _controller;
  bool _isInitializing = true;
  bool _isCapturing = false;
  bool _torchOn = false;
  String? _errorMessage;
  Offset? _focusTapPos;

  late final AnimationController _laserCtrl;

  bool get _isId => widget.languageCode == 'id';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _laserCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
    _initCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _laserCtrl.dispose();
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      ctrl.dispose();
      _controller = null;
    } else if (state == AppLifecycleState.resumed) {
      _initCamera();
    }
  }

  Future<void> _initCamera() async {
    if (!mounted) return;
    setState(() {
      _isInitializing = true;
      _errorMessage = null;
    });

    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (!mounted) return;
        setState(() {
          _isInitializing = false;
          _errorMessage = _isId
              ? 'Kamera tidak ditemukan pada perangkat ini.'
              : 'No camera detected on this device.';
        });
        return;
      }

      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      final ctrl = CameraController(
        back,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      await ctrl.initialize();
      try {
        await ctrl.setFlashMode(FlashMode.off);
      } catch (_) {}

      if (!mounted) {
        await ctrl.dispose();
        return;
      }

      setState(() {
        _controller = ctrl;
        _isInitializing = false;
        _torchOn = false;
      });
    } on CameraException catch (e) {
      if (!mounted) return;
      final denied = e.code.toLowerCase().contains('denied') ||
          e.code.toLowerCase().contains('access');
      setState(() {
        _isInitializing = false;
        _errorMessage = denied
            ? (_isId
                ? 'Izin kamera belum diberikan. Izinkan akses kamera untuk Astralith atau pilih foto dari galeri.'
                : 'Camera permission was denied. Allow camera access for Astralith or pick a receipt from Gallery.')
            : (_isId
                ? 'Gagal membuka kamera: ${e.description ?? e.code}'
                : 'Failed to open camera: ${e.description ?? e.code}');
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _errorMessage = _isId
            ? 'Kamera tidak tersedia saat ini ($e).'
            : 'Camera unavailable right now ($e).';
      });
    }
  }

  Future<void> _toggleTorch() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    AstralithHaptics.light();
    final next = !_torchOn;
    try {
      await ctrl.setFlashMode(next ? FlashMode.torch : FlashMode.off);
      if (mounted) setState(() => _torchOn = next);
    } catch (_) {
      // Device may lack flash hardware
    }
  }

  Future<void> _capturePhoto() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized || _isCapturing) return;
    AstralithHaptics.medium();
    setState(() => _isCapturing = true);
    try {
      final XFile file = await ctrl.takePicture();
      if (_torchOn) {
        try {
          await ctrl.setFlashMode(FlashMode.off);
        } catch (_) {}
      }
      if (!mounted) return;
      Navigator.of(context).pop<String>(file.path);
    } catch (e) {
      if (!mounted) return;
      AstralithHaptics.error();
      setState(() {
        _isCapturing = false;
        _errorMessage = _isId
            ? 'Gagal mengambil foto struk ($e).'
            : 'Failed to capture receipt ($e).';
      });
    }
  }

  Future<void> _pickFromGallery() async {
    if (_isCapturing) return;
    AstralithHaptics.light();
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 96,
        maxWidth: 2400,
      );
      if (picked != null && mounted) {
        Navigator.of(context).pop<String>(picked.path);
      }
    } catch (_) {}
  }

  Future<void> _handleTapToFocus(
    TapUpDetails details,
    BoxConstraints constraints,
  ) async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    final dx = (details.localPosition.dx / constraints.maxWidth).clamp(0.0, 1.0);
    final dy =
        (details.localPosition.dy / constraints.maxHeight).clamp(0.0, 1.0);
    setState(() => _focusTapPos = details.localPosition);
    try {
      await ctrl.setFocusPoint(Offset(dx, dy));
      await ctrl.setExposurePoint(Offset(dx, dy));
    } catch (_) {}
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _focusTapPos = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _controller;
    final ready = ctrl != null && ctrl.value.isInitialized;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Live In-App Camera Preview (Full Screen)
          if (ready)
            LayoutBuilder(
              builder: (context, constraints) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => _handleTapToFocus(d, constraints),
                child: ClipRect(
                  child: FittedBox(
                    fit: BoxFit.cover,
                    child: SizedBox(
                      width: ctrl.value.previewSize?.height ??
                          constraints.maxWidth,
                      height: ctrl.value.previewSize?.width ??
                          constraints.maxHeight,
                      child: CameraPreview(ctrl),
                    ),
                  ),
                ),
              ),
            )
          else if (_isInitializing)
            const Center(
              child: CircularProgressIndicator(
                color: AstralithColors.solarYellow,
              ),
            )
          else
            // Permission denied / error graceful fallback
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: AstralithColors.solarYellow.withOpacity(0.14),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: const AstralithIcon(
                        AwesomeIcon.receipt,
                        size: 30,
                        color: AstralithColors.solarYellow,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _errorMessage ??
                          (_isId
                              ? 'Kamera tidak tersedia.'
                              : 'Camera unavailable.'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AstralithColors.pureWhite,
                        fontSize: 14,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        OutlinedButton(
                          onPressed: _initCamera,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AstralithColors.pureWhite,
                            side: BorderSide(
                              color: Colors.white.withOpacity(0.24),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Text(_isId ? 'Coba Lagi' : 'Retry'),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton(
                          onPressed: _pickFromGallery,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AstralithColors.pureWhite,
                            foregroundColor: AstralithColors.obsidianBg,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Text(
                            _isId ? 'Pilih Galeri' : 'Open Gallery',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

          // 2. Receipt Framing Overlay + Animated OCR Laser Line
          if (ready)
            IgnorePointer(
              child: AnimatedBuilder(
                animation: _laserCtrl,
                builder: (_, __) => CustomPaint(
                  painter: _ReceiptFramePainter(
                    laserProgress: Curves.easeInOutSine.transform(
                      _laserCtrl.value,
                    ),
                  ),
                ),
              ),
            ),

          // Tap-to-focus indicator ring
          if (_focusTapPos != null)
            Positioned(
              left: _focusTapPos!.dx - 28,
              top: _focusTapPos!.dy - 28,
              child: IgnorePointer(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AstralithColors.solarYellow,
                      width: 2,
                    ),
                  ),
                ),
              ),
            ),

          // 3. Top Glass Bar (Close + Title + Torch)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: Row(
                  children: [
                    _CamCircleButton(
                      icon: AwesomeIcon.closeCircle,
                      onTap: () {
                        AstralithHaptics.light();
                        Navigator.of(context).pop();
                      },
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.54),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.14),
                          ),
                        ),
                        child: Text(
                          _isId
                              ? 'Posisikan struk di dalam bingkai'
                              : 'Align receipt inside frame',
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AstralithColors.pureWhite,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    _CamCircleButton(
                      icon: AwesomeIcon.sparkle,
                      active: _torchOn,
                      onTap: _toggleTorch,
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 4. Bottom Capture Controls (Gallery + Shutter + Offline Badge)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withOpacity(0.78),
                    Colors.black.withOpacity(0.94),
                  ],
                ),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Gallery button
                      GestureDetector(
                        onTap: _pickFromGallery,
                        child: Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.22),
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const AstralithIcon(
                                AwesomeIcon.exportDoc,
                                size: 20,
                                color: AstralithColors.pureWhite,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _isId ? 'Galeri' : 'Gallery',
                                style: const TextStyle(
                                  color: AstralithColors.pureWhite,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Main In-App Shutter Button
                      GestureDetector(
                        onTap: ready && !_isCapturing ? _capturePhoto : null,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          width: 76,
                          height: 76,
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AstralithColors.solarYellow,
                              width: 3.5,
                            ),
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _isCapturing
                                  ? AstralithColors.solarYellow
                                  : AstralithColors.pureWhite,
                            ),
                            alignment: Alignment.center,
                            child: _isCapturing
                                ? const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: AstralithColors.obsidianBg,
                                    ),
                                  )
                                : const AstralithIcon(
                                    AwesomeIcon.receipt,
                                    size: 26,
                                    color: AstralithColors.obsidianBg,
                                  ),
                          ),
                        ),
                      ),

                      // Offline OCR Badge (visual symmetry)
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.14),
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const AstralithIcon(
                              AwesomeIcon.shieldTick,
                              size: 18,
                              color: AstralithColors.mintEmerald,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'OCR',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.75),
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CamCircleButton extends StatelessWidget {
  const _CamCircleButton({
    required this.icon,
    required this.onTap,
    this.active = false,
  });

  final AwesomeIcon icon;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: active
              ? AstralithColors.solarYellow
              : Colors.black.withOpacity(0.54),
          border: Border.all(
            color: active
                ? AstralithColors.solarYellow
                : Colors.white.withOpacity(0.18),
          ),
        ),
        alignment: Alignment.center,
        child: AstralithIcon(
          icon,
          size: 20,
          color:
              active ? AstralithColors.obsidianBg : AstralithColors.pureWhite,
        ),
      ),
    );
  }
}

class _ReceiptFramePainter extends CustomPainter {
  _ReceiptFramePainter({required this.laserProgress});

  final double laserProgress;

  @override
  void paint(Canvas canvas, Size size) {
    final frameW = (size.width * 0.80).clamp(240.0, 380.0);
    final frameH = (size.height * 0.56).clamp(320.0, 560.0);
    final left = (size.width - frameW) / 2;
    final top = (size.height - frameH) / 2 - 18;
    final frameRect = Rect.fromLTWH(left, top, frameW, frameH);
    final rrect = RRect.fromRectAndRadius(frameRect, const Radius.circular(24));

    // Dim outside framing box
    final outer = Path()..addRect(Offset.zero & size);
    final inner = Path()..addRRect(rrect);
    final mask = Path.combine(PathOperation.difference, outer, inner);
    canvas.drawPath(mask, Paint()..color = Colors.black.withOpacity(0.52));

    // Subtle glass border
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = Colors.white.withOpacity(0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // 4 Glowing Solar Yellow Corner Brackets
    const cornerLen = 28.0;
    const r = 24.0;
    final cornerPaint = Paint()
      ..color = AstralithColors.solarYellow
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(left, top + cornerLen)
        ..lineTo(left, top + r)
        ..quadraticBezierTo(left, top, left + r, top)
        ..lineTo(left + cornerLen, top),
      cornerPaint,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(left + frameW - cornerLen, top)
        ..lineTo(left + frameW - r, top)
        ..quadraticBezierTo(left + frameW, top, left + frameW, top + r)
        ..lineTo(left + frameW, top + cornerLen),
      cornerPaint,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(left, top + frameH - cornerLen)
        ..lineTo(left, top + frameH - r)
        ..quadraticBezierTo(left, top + frameH, left + r, top + frameH)
        ..lineTo(left + cornerLen, top + frameH),
      cornerPaint,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(left + frameW - cornerLen, top + frameH)
        ..lineTo(left + frameW - r, top + frameH)
        ..quadraticBezierTo(
          left + frameW,
          top + frameH,
          left + frameW,
          top + frameH - r,
        )
        ..lineTo(left + frameW, top + frameH - cornerLen),
      cornerPaint,
    );

    // Animated OCR Laser Line sweeping inside the receipt frame
    final laserY = top + 20 + ((frameH - 40) * laserProgress);
    final laserRect = Rect.fromLTWH(left + 12, laserY - 1.5, frameW - 24, 3);
    canvas.drawRect(
      laserRect,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.transparent,
            AstralithColors.solarYellow.withOpacity(0.92),
            Colors.transparent,
          ],
        ).createShader(laserRect),
    );
  }

  @override
  bool shouldRepaint(covariant _ReceiptFramePainter oldDelegate) =>
      oldDelegate.laserProgress != laserProgress;
}
