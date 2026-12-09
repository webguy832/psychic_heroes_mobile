import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_styles.dart';
import '../../../providers/home_provider.dart';

class HomeTestimonialsWidget extends StatelessWidget {
  const HomeTestimonialsWidget({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final reviews = Provider.of<HomeProvider>(context).testimonials;
    if (reviews.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Client Feedback & Reviews",
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
        ),
        const SizedBox(height: 12),
        Column(
          children: reviews.map((r) {
            final ratingVal = (r['rating'] is num) ? (r['rating'] as num).round().clamp(1, 5) : 5;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: AppStyles.paddingCard,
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
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        r['client']?.toString() ?? 'Verified Client',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                      ),
                      Row(
                        children: List.generate(
                          ratingVal,
                          (_) => const Icon(Icons.star_rounded, color: Color(0xFFF59E0B), size: 16),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '"${r['text']}"',
                    style: const TextStyle(
                      color: Color(0xFF475569),
                      fontSize: 13,
                      fontStyle: FontStyle.italic,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Reading with ${r['advisor']}',
                    style: const TextStyle(color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
