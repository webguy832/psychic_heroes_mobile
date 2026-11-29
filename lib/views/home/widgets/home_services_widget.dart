import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_styles.dart';
import '../../menu_pages/horoscopes_screen.dart';
import '../../menu_pages/service_detail_screen.dart';

class HomeServicesWidget extends StatelessWidget {
  const HomeServicesWidget({Key? key}) : super(key: key);

  final List<Map<String, dynamic>> _services = const [
    {'title': 'Psychic Reading', 'type': 'psychic', 'icon': Icons.auto_awesome_rounded, 'desc': 'Clairvoyant insights on life path & destiny'},
    {'title': 'Tarot Card Reading', 'type': 'tarot', 'icon': Icons.style_rounded, 'desc': 'Deep guidance through mystical tarot spreads'},
    {'title': 'Astrology & Horoscope', 'type': 'horoscopes', 'icon': Icons.brightness_7_rounded, 'desc': 'Natal chart & planetary transit analysis'},
    {'title': 'Love & Relationships', 'type': 'love', 'icon': Icons.favorite_rounded, 'desc': 'Soulmate, twin flame & relationship clarity'},
    {'title': 'Career & Money Insight', 'type': 'career', 'icon': Icons.account_balance_rounded, 'desc': 'Financial opportunities & career moves'},
    {'title': 'Spiritual Healing', 'type': 'spiritual', 'icon': Icons.spa_rounded, 'desc': 'Energy cleansing & spirit guide connection'},
    {'title': 'Dream & Numerology', 'type': 'dream', 'icon': Icons.nights_stay_rounded, 'desc': 'Uncover hidden dream symbols & numbers'},
  ];

  @override
  Widget build(BuildContext context) {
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
            itemCount: _services.length,
            itemBuilder: (ctx, idx) {
              final service = _services[idx];
              final type = service['type'] as String;
              return InkWell(
                onTap: () {
                  if (type == 'horoscopes') {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const HoroscopesScreen()));
                  } else {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => ServiceDetailScreen(serviceType: type)));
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
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3E8FF),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(service['icon'] as IconData, color: AppColors.primary, size: 22),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        service['title'] as String,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0F172A)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        service['desc'] as String,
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
