import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_styles.dart';
import '../../../providers/home_provider.dart';
import '../../menu_pages/horoscopes_screen.dart';

class HomeServicesWidget extends StatelessWidget {
  const HomeServicesWidget({Key? key}) : super(key: key);

  IconData _iconForCategory(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('tarot')) return Icons.style_rounded;
    if (lower.contains('horoscope') || lower.contains('astrology')) return Icons.brightness_7_rounded;
    if (lower.contains('love') || lower.contains('relationship')) return Icons.favorite_rounded;
    if (lower.contains('career') || lower.contains('financ')) return Icons.account_balance_rounded;
    if (lower.contains('heal') || lower.contains('aura') || lower.contains('spiritual')) return Icons.spa_rounded;
    if (lower.contains('dream')) return Icons.nights_stay_rounded;
    return Icons.auto_awesome_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final home = Provider.of<HomeProvider>(context);
    final categories = home.categories;

    if (categories.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Our Specialized Services",
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 146,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: categories.length,
            itemBuilder: (ctx, idx) {
              final cat = categories[idx];
              final cleanName = cat.name.trim();
              final cleanDesc = (cat.description != null && cat.description!.trim().isNotEmpty)
                  ? cat.description!.trim()
                  : 'Connect with verified $cleanName specialists.';
              final isHoroscope = cleanName.toLowerCase().contains('horoscope');

              return InkWell(
                onTap: () {
                  if (isHoroscope) {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const HoroscopesScreen()));
                  } else {
                    home.selectCategory(cat.id);
                  }
                },
                borderRadius: BorderRadius.circular(AppStyles.borderRadiusMedium),
                child: Container(
                  width: 200,
                  margin: const EdgeInsets.only(right: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppStyles.borderRadiusMedium),
                    border: Border.all(
                      color: home.selectedCategoryId == cat.id ? AppColors.primary : const Color(0xFFE2E8F0),
                      width: home.selectedCategoryId == cat.id ? 1.5 : 1,
                    ),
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
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3E8FF),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(_iconForCategory(cleanName), color: AppColors.primary, size: 22),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        cleanName,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0F172A)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        cleanDesc,
                        style: const TextStyle(color: Color(0xFF64748B), fontSize: 11.5, height: 1.3),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
