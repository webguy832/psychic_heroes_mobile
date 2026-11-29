import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_styles.dart';

class HomeWhyChooseWidget extends StatelessWidget {
  const HomeWhyChooseWidget({Key? key}) : super(key: key);

  final List<Map<String, dynamic>> _features = const [
    {'title': '100% Confidential', 'desc': 'Private, encrypted 1-on-1 sessions', 'icon': Icons.lock_outline_rounded},
    {'title': 'Verified Expert Psychics', 'desc': 'Screened & background-checked readers', 'icon': Icons.verified_user_outlined},
    {'title': '24/7 Live Availability', 'desc': 'Instant guidance anytime day or night', 'icon': Icons.access_time_rounded},
    {'title': 'Satisfaction Guarantee', 'desc': 'Loved by thousands of repeat clients', 'icon': Icons.thumb_up_alt_outlined},
  ];

  Widget _buildCard(Map<String, dynamic> f) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppStyles.borderRadiusMedium),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(
              color: Color(0xFFF3E8FF),
              shape: BoxShape.circle,
            ),
            child: Icon(f['icon'] as IconData, color: AppColors.primary, size: 20),
          ),
          const SizedBox(height: 10),
          Text(
            f['title'] as String,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: Color(0xFF0F172A)),
          ),
          const SizedBox(height: 4),
          Text(
            f['desc'] as String,
            style: const TextStyle(color: Color(0xFF64748B), fontSize: 11.5, height: 1.35),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Why Choose PsychicHeroes",
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _buildCard(_features[0])),
              const SizedBox(width: 10),
              Expanded(child: _buildCard(_features[1])),
            ],
          ),
        ),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _buildCard(_features[2])),
              const SizedBox(width: 10),
              Expanded(child: _buildCard(_features[3])),
            ],
          ),
        ),
      ],
    );
  }
}
