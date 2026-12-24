import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';
import 'package:image_picker/image_picker.dart';

class DecodedBarcodeResult {
  const DecodedBarcodeResult({
    required this.rawValue,
    required this.detectedFormat,
  });

  /// Decoded string content (e.g. EMVCo QRIS payload or loyalty member code).
  final String rawValue;

  /// Normalized vault format: 'qr', 'ean13', or 'code128'.
  final String detectedFormat;
}

/// On-device offline QR & Barcode image decoder powered by Google ML Kit.
/// Enables uploading QRIS screenshots/photos or loyalty barcodes from gallery
/// without requiring any network call or manual string copy-pasting.
class QrImageDecoderService {
  QrImageDecoderService._();
  static final QrImageDecoderService instance = QrImageDecoderService._();

  final ImagePicker _picker = ImagePicker();

  /// Opens the system photo picker and decodes any QR/barcode inside the selected image.
  /// Returns `null` if the user cancelled or no valid code was detected.
  Future<({bool cancelled, DecodedBarcodeResult? result})>
      pickAndDecodeFromGallery({bool qrisOnly = false}) async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 100,
    );
    if (picked == null) {
      return (cancelled: true, result: null);
    }
    final decoded = await decodeFromFilePath(
      picked.path,
      qrisOnly: qrisOnly,
    );
    return (cancelled: false, result: decoded);
  }

  /// Decodes a QR code or barcode directly from a local image file path.
  Future<DecodedBarcodeResult?> decodeFromFilePath(
    String imagePath, {
    bool qrisOnly = false,
  }) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    final scanner = BarcodeScanner(
      formats: qrisOnly
          ? const [BarcodeFormat.qrCode]
          : const [
              BarcodeFormat.qrCode,
              BarcodeFormat.code128,
              BarcodeFormat.code39,
              BarcodeFormat.code93,
              BarcodeFormat.ean13,
              BarcodeFormat.ean8,
              BarcodeFormat.upca,
              BarcodeFormat.upce,
              BarcodeFormat.itf,
              BarcodeFormat.codabar,
              BarcodeFormat.dataMatrix,
              BarcodeFormat.pdf417,
              BarcodeFormat.aztec,
            ],
    );

    try {
      final barcodes = await scanner.processImage(inputImage);
      if (barcodes.isEmpty) return null;

      if (qrisOnly) {
        // Prioritize genuine EMVCo QRIS strings starting with 000201.
        for (final b in barcodes) {
          final raw = (b.rawValue ?? b.displayValue ?? '').trim();
          if (raw.startsWith('000201')) {
            return DecodedBarcodeResult(
              rawValue: raw,
              detectedFormat: 'qr',
            );
          }
        }
      }

      for (final b in barcodes) {
        final raw = (b.rawValue ?? b.displayValue ?? '').trim();
        if (raw.isEmpty) continue;
        return DecodedBarcodeResult(
          rawValue: raw,
          detectedFormat: _normalizeFormat(b.format),
        );
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      await scanner.close();
    }
  }

  static String _normalizeFormat(BarcodeFormat format) {
    switch (format) {
      case BarcodeFormat.qrCode:
      case BarcodeFormat.aztec:
      case BarcodeFormat.dataMatrix:
        return 'qr';
      case BarcodeFormat.ean13:
        return 'ean13';
      default:
        return 'code128';
    }
  }
}
