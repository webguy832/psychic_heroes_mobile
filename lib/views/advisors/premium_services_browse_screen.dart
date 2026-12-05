import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/api_endpoints.dart';
import '../../models/premium_service_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/premium_service.dart';
import '../menu_pages/customer_premium_requests_screen.dart';
import '../shared/notification_bell_button.dart';
import 'customer_premium_order_screen.dart';

class PremiumServicesBrowseScreen extends StatefulWidget {
  final bool showBackButton;

  const PremiumServicesBrowseScreen({
    Key? key,
    this.showBackButton = false,
  }) : super(key: key);

  @override
  State<PremiumServicesBrowseScreen> createState() => _PremiumServicesBrowseScreenState();
}

class _PremiumServicesBrowseScreenState extends State<PremiumServicesBrowseScreen> {
  final _premiumService = PremiumService();

  bool _isLoading = true;
  List<PremiumCategoryModel> _categories = [];
  List<PremiumServiceModel> _services = [];
  String? _errorMessage;

  int _selectedCategoryId = 0; // 0 = All

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final results = await Future.wait([
        _premiumService.getPremiumCategories(),
        _premiumService.getLuxeServices(
          categoryId: _selectedCategoryId > 0 ? _selectedCategoryId : null,
          activeOnly: true,
        ),
      ]);
      if (mounted) {
        setState(() {
          _categories = (results[0] as List<PremiumCategoryModel>).where((c) => c.isActive).toList();
          _services = results[1] as List<PremiumServiceModel>;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = "Failed to load luxe services";
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _filterByCategory(int catId) async {
    final nextId = (_selectedCategoryId == catId) ? 0 : catId;
    setState(() {
      _selectedCategoryId = nextId;
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final servs = await _premiumService.getLuxeServices(
        categoryId: nextId > 0 ? nextId : null,
        activeOnly: true,
      );
      if (mounted) {
        setState(() {
          _services = servs;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = "Failed to filter services";
          _isLoading = false;
        });
      }
    }
  }

  String? _getSelectedCategoryTitle() {
    if (_selectedCategoryId <= 0) return null;
    for (final c in _categories) {
      if (c.id == _selectedCategoryId) return c.title;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isLoggedIn = Provider.of<AuthProvider>(context).isLoggedIn;
    final selectedTitle = _getSelectedCategoryTitle();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        automaticallyImplyLeading: widget.showBackButton,
        leading: widget.showBackButton
            ? IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              )
            : null,
        title: Row(
          children: const [
            Icon(Icons.diamond_rounded, color: AppColors.accentGold, size: 20),
            SizedBox(width: 8),
            Text(
              "Luxe Services",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white),
            ),
          ],
        ),
        actions: [
          const NotificationBellButton(onlyWhenPushed: true),
          if (isLoggedIn)
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.accentGold,
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              icon: const Icon(Icons.receipt_long_rounded, size: 16),
              label: const Text(
                "My Orders",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CustomerPremiumRequestsScreen()),
                );
              },
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadData,
        color: AppColors.primary,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Web App Header: "Discover the Services you Seek"
              RichText(
                textAlign: TextAlign.center,
                text: const TextSpan(
                  style: TextStyle(fontSize: 24, color: Color(0xFF0F172A), height: 1.25),
                  children: [
                    TextSpan(text: "Discover the ", style: TextStyle(fontWeight: FontWeight.w500)),
                    TextSpan(text: "Services", style: TextStyle(fontWeight: FontWeight.bold)),
                    TextSpan(text: " you ", style: TextStyle(fontWeight: FontWeight.w500)),
                    TextSpan(text: "Seek", style: TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                "Explore powerful psychic services crafted to help you understand your path, unlock answers, and navigate challenges with intuitive clarity and spiritual insight.",
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF64748B), fontSize: 13, height: 1.5),
              ),

              const SizedBox(height: 20),

              // Dynamic Categories List (matching GetPremiumCategory)
              if (_categories.isNotEmpty) _buildCategoriesSection(),

              const SizedBox(height: 24),

              // Section Title: "Explore More Luxe Services"
              RichText(
                textAlign: TextAlign.center,
                text: const TextSpan(
                  style: TextStyle(fontSize: 22, color: Color(0xFF0F172A)),
                  children: [
                    TextSpan(text: "Explore More ", style: TextStyle(fontWeight: FontWeight.w600)),
                    TextSpan(text: "Luxe", style: TextStyle(fontWeight: FontWeight.w800)),
                    TextSpan(text: " Services", style: TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
              ),

              // Active Filter Indicator (matching web app)
              if (selectedTitle != null) ...[
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    const Text("Filtered by:", style: TextStyle(color: Color(0xFF64748B), fontSize: 12.5, fontWeight: FontWeight.w500)),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF2E9),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFF2B751C).withOpacity(0.35)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            selectedTitle,
                            style: const TextStyle(color: Color(0xFF2E5626), fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () => _filterByCategory(0),
                            child: const Icon(Icons.close_rounded, color: Color(0xFF2E5626), size: 15),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => _filterByCategory(0),
                      child: const Text(
                        "Show All",
                        style: TextStyle(color: Color(0xFF64748B), decoration: TextDecoration.underline, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ],

              const SizedBox(height: 16),

              if (_errorMessage != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(_errorMessage!, style: const TextStyle(color: AppColors.errorRed, fontWeight: FontWeight.w600)),
                ),

              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40.0),
                  child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
                )
              else if (_services.isEmpty)
                _buildEmptyState()
              else
                _buildServicesList(),

              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoriesSection() {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 14,
      runSpacing: 14,
      children: _categories.map((cat) {
        final isSel = _selectedCategoryId == cat.id;
        final catAssetPath = (cat.photoUrl != null && cat.photoUrl!.isNotEmpty)
            ? 'assets/images/servicess/luxe/${cat.photoUrl}'
            : '';

        return InkWell(
          onTap: () => _filterByCategory(cat.id),
          borderRadius: BorderRadius.circular(28),
          child: Container(
            padding: const EdgeInsets.only(left: 4, right: 12, top: 4, bottom: 4),
            decoration: BoxDecoration(
              color: isSel ? const Color(0xFFEAF2E9) : Colors.transparent,
              borderRadius: BorderRadius.circular(28),
              border: isSel
                  ? Border.all(color: const Color(0xFF2E5626).withOpacity(0.4), width: 1.5)
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isSel ? Colors.white : const Color(0xFFF1F5F9),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSel ? const Color(0xFF2E5626).withOpacity(0.35) : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: catAssetPath.isNotEmpty
                      ? Image.asset(
                          catAssetPath,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Icon(Icons.auto_awesome, size: 20, color: AppColors.primary),
                        )
                      : const Icon(Icons.auto_awesome, size: 20, color: AppColors.primary),
                ),
                const SizedBox(width: 10),
                Text(
                  cat.title,
                  style: TextStyle(
                    color: isSel ? const Color(0xFF2E5626) : const Color(0xFF1E293B),
                    fontSize: 13.5,
                    fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildServicesList() {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _services.length,
      separatorBuilder: (_, __) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        final s = _services[index];
        final serviceImgUrl = (s.photo1 != null && s.photo1!.isNotEmpty)
            ? ApiEndpoints.resolveImageUrl(s.photo1!)
            : ((s.photo2 != null && s.photo2!.isNotEmpty) ? ApiEndpoints.resolveImageUrl(s.photo2!) : '');
        final advPhotoUrl = ApiEndpoints.resolveImageUrl(s.advisorPhoto);
        final advName = (s.advisorDisplayName != null && s.advisorDisplayName!.isNotEmpty)
            ? s.advisorDisplayName!
            : 'Advisor';

        return InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => CustomerPremiumOrderScreen(
                  serviceId: s.id,
                  initialService: s,
                  advisorName: s.advisorDisplayName,
                  advisorPhoto: s.advisorPhoto,
                ),
              ),
            );
          },
          borderRadius: BorderRadius.circular(16),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFB99563).withOpacity(0.45)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Service Image Banner (if present)
                if (serviceImgUrl.isNotEmpty)
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
                    child: Image.network(
                      serviceImgUrl,
                      width: double.infinity,
                      height: 170,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),

                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title, Online pill, Price, Rating
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                Text(
                                  s.title,
                                  style: const TextStyle(
                                    color: Color(0xFF0F172A),
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                if (s.isOnline)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEAF2E9),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: const [
                                        Icon(Icons.circle, color: Color(0xFF2B751C), size: 8),
                                        SizedBox(width: 4),
                                        Text(
                                          "Online",
                                          style: TextStyle(color: Color(0xFF2E5626), fontSize: 11, fontWeight: FontWeight.w600),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                "\$${s.price.toStringAsFixed(2)}",
                                style: const TextStyle(
                                  color: Color(0xFF0F172A),
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (s.rating > 0)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.star_rounded, color: Color(0xFFF59E0B), size: 14),
                                    const SizedBox(width: 2),
                                    Text(
                                      "${s.rating.toStringAsFixed(1)}/5",
                                      style: const TextStyle(color: Color(0xFFD97706), fontSize: 11.5, fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ],
                      ),

                      if (s.serviceDescription != null && s.serviceDescription!.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          s.serviceDescription!,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Color(0xFF64748B), fontSize: 13, height: 1.45),
                        ),
                      ],

                      const SizedBox(height: 14),
                      const Divider(color: Color(0xFFF1F5F9), height: 1),
                      const SizedBox(height: 12),

                      // Footer: Advisor Avatar, Name, Delivery Days
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: const Color(0xFFF3E8FF),
                            backgroundImage: advPhotoUrl.isNotEmpty ? NetworkImage(advPhotoUrl) : null,
                            child: advPhotoUrl.isEmpty
                                ? Text(
                                    advName[0].toUpperCase(),
                                    style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold),
                                  )
                                : null,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  "ADVISOR",
                                  style: TextStyle(color: Color(0xFF94A3B8), fontSize: 9.5, fontWeight: FontWeight.bold, letterSpacing: 0.6),
                                ),
                                Text(
                                  advName,
                                  style: const TextStyle(color: Color(0xFF0F172A), fontSize: 13.5, fontWeight: FontWeight.w600),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          Text(
                            "${s.duration} ${s.duration == 1 ? 'day' : 'days'} delivery",
                            style: const TextStyle(color: Color(0xFF64748B), fontSize: 11.5),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 36.0, horizontal: 20.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: const [
          Icon(Icons.diamond_outlined, color: Color(0xFF94A3B8), size: 38),
          SizedBox(height: 10),
          Text(
            "No service found.",
            style: TextStyle(color: Color(0xFF64748B), fontSize: 14, fontWeight: FontWeight.w500),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
