import 'package:flutter/widgets.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// The real camera: decodes QR codes only and reports each text. Nothing is stored.
Widget realQrCamera(void Function(String raw) onRaw, void Function() onError) =>
    MobileScanner(
      controller: MobileScannerController(
        formats: const [BarcodeFormat.qrCode],
        detectionSpeed: DetectionSpeed.noDuplicates,
      ),
      onDetect: (capture) {
        for (final b in capture.barcodes) {
          final v = b.rawValue;
          if (v != null) onRaw(v);
        }
      },
      errorBuilder: (context, error) {
        // Build must not set state: report after this frame.
        WidgetsBinding.instance.addPostFrameCallback((_) => onError());
        return const SizedBox.shrink();
      },
    );
