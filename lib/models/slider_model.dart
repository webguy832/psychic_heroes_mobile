import 'package:flutter/foundation.dart' show kIsWeb;

class SliderDto {
  final int id;
  final String title;
  final String? subtitle;
  final String imageUrl;
  final String? targetUrl;

  SliderDto({
    required this.id,
    required this.title,
    this.subtitle,
    required this.imageUrl,
    this.targetUrl,
  });

  factory SliderDto.fromJson(Map<String, dynamic> json) {
    String img = json['imageUrl'] ?? json['bannerImage'] ?? '';
    if (img.isEmpty && json['bannerPath'] != null && json['bannerPath'].toString().isNotEmpty) {
      final banner = json['bannerPath'].toString().trim();
      if (banner.startsWith('http://') || banner.startsWith('https://')) {
        img = banner;
      } else {
        final clean = banner.startsWith('/') ? banner.substring(1) : banner;
        final encodedFile = Uri.encodeComponent(clean.contains('/') ? clean.substring(clean.lastIndexOf('/') + 1) : clean);
        if (clean.startsWith('Content/')) {
          final prefix = clean.substring(0, clean.lastIndexOf('/') + 1);
          img = kIsWeb ? '/$prefix$encodedFile' : 'https://psychicheroes.online/$prefix$encodedFile';
        } else {
          img = kIsWeb
              ? '/Content/Psychic/images/banners/$encodedFile'
              : 'https://psychicheroes.online/Content/Psychic/images/banners/$encodedFile';
        }
      }
    }
    return SliderDto(
      id: json['id'] ?? json['bannerId'] ?? 0,
      title: json['title']?.toString() ?? json['bannerTitle']?.toString() ?? '',
      subtitle: json['subtitle']?.toString() ?? json['description']?.toString(),
      imageUrl: img,
      targetUrl: json['targetUrl']?.toString() ?? json['link']?.toString(),
    );
  }
}
