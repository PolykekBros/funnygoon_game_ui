import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../theme/palette.dart';

/// Builds the join link encoded in room QR codes.
///
/// On web the SPA's own origin is used (phones open the same deployed app).
/// On other platforms there is no address bar, so the API base URL is used —
/// it serves the same SPA when WEB_DIR is configured.
String joinUrlFor(String roomCode, {required String apiBaseUrl}) {
  final base = kIsWeb ? Uri.base.origin : apiBaseUrl;
  return '$base/?join=$roomCode';
}

/// QR code on a snow-white card so phone cameras get maximum contrast.
class JoinQrCode extends StatelessWidget {
  const JoinQrCode({super.key, required this.url, this.size = 160});

  final String url;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppPalette.snow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: QrImageView(
        data: url,
        size: size,
        semanticsLabel: 'QR-код для входа: $url',
        backgroundColor: AppPalette.snow,
        eyeStyle: const QrEyeStyle(
          eyeShape: QrEyeShape.square,
          color: AppPalette.night,
        ),
        dataModuleStyle: const QrDataModuleStyle(
          dataModuleShape: QrDataModuleShape.square,
          color: AppPalette.night,
        ),
      ),
    );
  }
}