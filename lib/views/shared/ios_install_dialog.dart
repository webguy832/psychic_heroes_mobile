import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/external_link_helper.dart';

const String kAndroidApkDownloadUrl =
    'https://github.com/webguy832/psychic_heroes_mobile/releases/latest/download/PsychicHeroes.apk';
const String kIosIpaDownloadUrl =
    'https://github.com/webguy832/psychic_heroes_mobile/releases/latest/download/PsychicHeroes-unsigned.ipa';

void showIosInstallDialog(BuildContext context) {
  showDialog(
    context: context,
    builder: (dialogCtx) => AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(
              color: Color(0xFFF3E8FF),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.apple, color: AppColors.primary, size: 22),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Install on iPhone (iOS)',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Quick Install in Safari (No Signing Needed)',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: AppColors.primary,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  '1. Open this page in Safari on iPhone.\n'
                  '2. Tap the Share button at the bottom.\n'
                  '3. Tap "Add to Home Screen" -> "Add".',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    color: Color(0xFF334155),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Note: Apple iOS only allows installing .ipa files directly when signed via TestFlight, AltStore, or Sideloadly.',
            style: TextStyle(
              fontSize: 11.5,
              height: 1.35,
              color: Color(0xFF64748B),
            ),
          ),
        ],
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogCtx).pop(),
          child: const Text('Close'),
        ),
        ElevatedButton.icon(
          onPressed: () {
            Navigator.of(dialogCtx).pop();
            final opened = openExternalUrl(kIosIpaDownloadUrl);
            if (!opened && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Unable to open .ipa download link.')),
              );
            }
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          icon: const Icon(Icons.download_rounded, size: 17),
          label: const Text('Download .ipa', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
      ],
    ),
  );
}
