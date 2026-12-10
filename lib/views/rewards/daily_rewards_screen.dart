import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/auth_provider.dart';
import '../../services/rewards_service.dart';
import '../shared/notification_bell_button.dart';
import '../user/login_screen.dart';

class DailyRewardsScreen extends StatefulWidget {
  final int initialTab; // 0 = Spin Wheel, 1 = Crystal Ball

  const DailyRewardsScreen({Key? key, this.initialTab = 0}) : super(key: key);

  @override
  State<DailyRewardsScreen> createState() => _DailyRewardsScreenState();
}

class _DailyRewardsScreenState extends State<DailyRewardsScreen>
    with SingleTickerProviderStateMixin {
  final RewardsService _rewardsService = RewardsService();

  static const List<Map<String, dynamic>> _wheelSegments = [
    {'label': '10 Pts', 'color': Color(0xFF6B21A8)},
    {'label': '25 Pts', 'color': Color(0xFF9333EA)},
    {'label': '3m Chat', 'color': Color(0xFFEAB308)},
    {'label': '50 Pts', 'color': Color(0xFF7E22CE)},
    {'label': '100 Pts', 'color': Color(0xFFA855F7)},
    {'label': '5m Video', 'color': Color(0xFFF59E0B)},
    {'label': '15 Pts', 'color': Color(0xFF581C87)},
    {'label': '5m Voice', 'color': Color(0xFFEF4444)},
  ];

  late int _activeTab;
  bool _isLoading = true;
  bool _isSpinning = false;
  bool _isCheckingIn = false;
  bool _isConsultingBall = false;

  Map<String, dynamic>? _summary;
  Map<String, dynamic>? _crystalBallResult;

  late AnimationController _wheelController;
  late Animation<double> _wheelAnimation;
  double _currentAngle = 0.0;

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab.clamp(0, 1);
    _wheelController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    );
    _wheelAnimation = const AlwaysStoppedAnimation<double>(0.0);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadSummary());
  }

  @override
  void dispose() {
    _wheelController.dispose();
    super.dispose();
  }

  Future<void> _loadSummary() async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    if (!auth.isLoggedIn) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    setState(() => _isLoading = true);
    try {
      final data = await _rewardsService.getGamificationSummary();
      if (mounted) {
        setState(() {
          _summary = data;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  bool get _canSpinToday {
    if (_summary == null) return true;
    return _summary!['canSpinToday'] == true;
  }

  bool get _canConsultCrystalBallToday {
    if (_summary == null) return true;
    return _summary!['canConsultCrystalBallToday'] == true;
  }

  bool get _canCheckInToday {
    if (_summary == null) return false;
    return _summary!['canCheckInToday'] == true;
  }

  int get _pointsBalance {
    final v = _summary?['pointsBalance'];
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '0') ?? 0;
  }

  int get _currentStreak {
    final v = _summary?['currentStreak'];
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '0') ?? 0;
  }

  String get _tierLevel => (_summary?['tierLevel'] ?? 'Bronze').toString();

  Future<void> _handleDailyCheckIn() async {
    if (_isCheckingIn) return;
    setState(() => _isCheckingIn = true);
    try {
      final res = await _rewardsService.dailyCheckIn();
      if (!mounted) return;
      final success = res['success'] == true;
      final msg = (res['message'] ?? (success ? 'Daily check-in claimed!' : 'Check-in unavailable')).toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: success ? AppColors.successGreen : AppColors.errorRed,
        ),
      );
      if (success) await _loadSummary();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Check-in failed: $e'), backgroundColor: AppColors.errorRed),
        );
      }
    } finally {
      if (mounted) setState(() => _isCheckingIn = false);
    }
  }

  Future<void> _handleSpinWheel() async {
    if (_isSpinning) return;
    if (!_canSpinToday) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You have already used your daily fortune spin today! Come back tomorrow.'),
          backgroundColor: AppColors.primary,
        ),
      );
      return;
    }

    setState(() => _isSpinning = true);
    try {
      final res = await _rewardsService.spinWheel();
      if (!mounted) return;

      if (res['success'] != true) {
        setState(() => _isSpinning = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text((res['message'] ?? 'Unable to spin right now.').toString()),
            backgroundColor: AppColors.errorRed,
          ),
        );
        return;
      }

      final rawIdx = res['prizeIndex'];
      final prizeIndex = (rawIdx is num ? rawIdx.toInt() : int.tryParse(rawIdx?.toString() ?? '0') ?? 0)
          .clamp(0, _wheelSegments.length - 1);

      // Top pointer is at -pi/2 (12 o'clock). Segment idx center starts at:
      // idx * segmentAngle + segmentAngle / 2 - pi/2 (in our CustomPainter, segment 0 starts at -pi/2).
      final segmentAngle = (2 * math.pi) / _wheelSegments.length;
      final prizeCenterOffset = prizeIndex * segmentAngle + segmentAngle / 2;
      final targetModulo = (2 * math.pi - prizeCenterOffset) % (2 * math.pi);
      final currentModulo = _currentAngle % (2 * math.pi);
      final deltaModulo = (targetModulo - currentModulo + 2 * math.pi) % (2 * math.pi);
      final targetAngle = _currentAngle + (5 * 2 * math.pi) + deltaModulo;

      _wheelAnimation = Tween<double>(
        begin: _currentAngle,
        end: targetAngle,
      ).animate(CurvedAnimation(parent: _wheelController, curve: Curves.easeOutCubic));

      _wheelController.reset();
      await _wheelController.forward();
      _currentAngle = targetAngle;

      if (!mounted) return;
      setState(() => _isSpinning = false);
      await _loadSummary();
      if (!mounted) return;
      _showSpinResultDialog(res);
    } catch (e) {
      if (mounted) {
        setState(() => _isSpinning = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Spin failed: $e'), backgroundColor: AppColors.errorRed),
        );
      }
    }
  }

  void _showSpinResultDialog(Map<String, dynamic> res) {
    final prizeLabel = (res['prizeLabel'] ?? 'Reward').toString();
    final message = (res['message'] ?? 'Congratulations!').toString();
    final pts = (res['pointsEarned'] is num) ? (res['pointsEarned'] as num).toInt() : 0;
    final passCode = (res['passCode'] ?? '').toString();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: const [
            Icon(Icons.auto_awesome_rounded, color: AppColors.accentGold, size: 26),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Fortune Wheel Reward',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF3E8FF),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFD8B4FE)),
              ),
              child: Column(
                children: [
                  Text(
                    prizeLabel,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                  if (pts > 0) ...[
                    const SizedBox(height: 6),
                    Text(
                      '+$pts Karma Points',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.successGreen,
                      ),
                    ),
                  ],
                  if (passCode.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Pass Code: $passCode',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              message,
              style: const TextStyle(fontSize: 13.5, color: Color(0xFF475569)),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Awesome!'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleConsultCrystalBall() async {
    if (_isConsultingBall) return;
    if (!_canConsultCrystalBallToday) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You have already consulted the Crystal Ball today! Come back tomorrow.'),
          backgroundColor: AppColors.primary,
        ),
      );
      return;
    }

    setState(() {
      _isConsultingBall = true;
      _crystalBallResult = null;
    });
    try {
      final res = await _rewardsService.consultCrystalBall();
      if (!mounted) return;
      final success = res['success'] == true;
      setState(() {
        _isConsultingBall = false;
        if (success) _crystalBallResult = res;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text((res['message'] ?? (success ? 'Fortune revealed!' : 'Unavailable')).toString()),
          backgroundColor: success ? AppColors.successGreen : AppColors.errorRed,
        ),
      );
      if (success) await _loadSummary();
    } catch (e) {
      if (mounted) {
        setState(() => _isConsultingBall = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Crystal Ball failed: $e'), backgroundColor: AppColors.errorRed),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Daily Rewards & Spin Wheel',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white),
        ),
        actions: const [
          NotificationBellButton(onlyWhenPushed: true),
        ],
      ),
      body: !auth.isLoggedIn
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.casino_rounded, color: AppColors.primary, size: 56),
                    const SizedBox(height: 14),
                    const Text(
                      'Sign In to Spin & Claim Daily Rewards',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Log in to spin the daily wheel of fortune, consult the Crystal Ball, and earn Karma Points & free reading passes.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13.5, color: Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const LoginScreen()),
                        );
                        if (mounted) _loadSummary();
                      },
                      child: const Text('Sign In', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
            )
          : _isLoading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _loadSummary,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Summary Header Card
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            gradient: AppColors.cardGradient,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '$_pointsBalance Karma Points',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Tier: $_tierLevel • Streak: $_currentStreak day${_currentStreak == 1 ? '' : 's'}',
                                      style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                                    ),
                                  ],
                                ),
                              ),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _canCheckInToday ? AppColors.accentGold : Colors.white24,
                                  foregroundColor: _canCheckInToday ? Colors.black : Colors.white70,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: _canCheckInToday && !_isCheckingIn ? _handleDailyCheckIn : null,
                                child: _isCheckingIn
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      )
                                    : Text(
                                        _canCheckInToday ? 'Check In' : 'Checked In',
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                                      ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Tab Switcher
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: _buildTabButton(0, Icons.rotate_right_rounded, 'Spin Wheel'),
                              ),
                              Expanded(
                                child: _buildTabButton(1, Icons.remove_red_eye_rounded, 'Crystal Ball'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        if (_activeTab == 0) _buildSpinWheelPane() else _buildCrystalBallPane(),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildTabButton(int index, IconData icon, String label) {
    final selected = _activeTab == index;
    return InkWell(
      onTap: () => setState(() => _activeTab = index),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: selected ? Colors.white : const Color(0xFF475569)),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: selected ? Colors.white : const Color(0xFF475569),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpinWheelPane() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          const Text(
            'Daily Wheel of Fortune',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
          ),
          const SizedBox(height: 4),
          const Text(
            'Spin once every 24 hours to win Free Chat, Video Call passes or Karma Points!',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 18),

          // Pointer
          const Icon(Icons.arrow_drop_down_rounded, color: AppColors.accentGoldDark, size: 42),

          // Wheel
          SizedBox(
            width: 280,
            height: 280,
            child: Stack(
              alignment: Alignment.center,
              children: [
                AnimatedBuilder(
                  animation: _wheelController,
                  builder: (context, child) {
                    final angle = _wheelController.isAnimating
                        ? _wheelAnimation.value
                        : _currentAngle;
                    return Transform.rotate(
                      angle: angle,
                      child: CustomPaint(
                        size: const Size(270, 270),
                        painter: _FortuneWheelPainter(segments: _wheelSegments),
                      ),
                    );
                  },
                ),
                GestureDetector(
                  onTap: (_isSpinning || !_canSpinToday) ? null : _handleSpinWheel,
                  child: Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _canSpinToday ? AppColors.accentGold : const Color(0xFFCBD5E1),
                      border: Border.all(color: Colors.white, width: 4),
                      boxShadow: const [
                        BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 3)),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: _isSpinning
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.black),
                          )
                        : Text(
                            _canSpinToday ? 'SPIN' : 'DONE',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: Colors.black,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            _canSpinToday
                ? 'Spin is available!'
                : 'You used your daily spin. Come back tomorrow!',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              color: _canSpinToday ? AppColors.successGreen : const Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCrystalBallPane() {
    final fortuneText = (_crystalBallResult?['fortuneText'] ?? '').toString();
    final ptsEarned = (_crystalBallResult?['pointsEarned'] is num)
        ? (_crystalBallResult!['pointsEarned'] as num).toInt()
        : 0;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          const Text(
            'Oracle Crystal Ball',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
          ),
          const SizedBox(height: 4),
          const Text(
            'Gaze into the mystical sphere to receive a divine daily fortune & Karma points.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 24),
          Container(
            width: 140,
            height: 140,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(
                colors: [Color(0xFFC084FC), Color(0xFF6B21A8), Color(0xFF2E1065)],
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withOpacity(_isConsultingBall ? 0.55 : 0.25),
                  blurRadius: _isConsultingBall ? 28 : 16,
                  spreadRadius: _isConsultingBall ? 6 : 2,
                ),
              ],
            ),
            child: const Icon(Icons.auto_awesome_rounded, color: AppColors.accentGold, size: 54),
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: (_isConsultingBall || !_canConsultCrystalBallToday)
                  ? null
                  : _handleConsultCrystalBall,
              icon: _isConsultingBall
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.remove_red_eye_rounded),
              label: Text(
                _canConsultCrystalBallToday
                    ? (_isConsultingBall ? 'Gazing into Orb...' : 'Consult Crystal Ball')
                    : 'Consulted Today',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
            ),
          ),
          if (fortuneText.isNotEmpty) ...[
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFDF8EC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.accentGold.withOpacity(0.5)),
              ),
              child: Column(
                children: [
                  Text(
                    '"$fortuneText"',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      fontStyle: FontStyle.italic,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  if (ptsEarned > 0) ...[
                    const SizedBox(height: 8),
                    Text(
                      '+$ptsEarned Karma Points Earned',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5,
                        color: AppColors.successGreen,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FortuneWheelPainter extends CustomPainter {
  final List<Map<String, dynamic>> segments;

  _FortuneWheelPainter({required this.segments});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final sweepAngle = (2 * math.pi) / segments.length;

    final borderPaint = Paint()
      ..color = AppColors.accentGold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6;

    for (int i = 0; i < segments.length; i++) {
      final startAngle = -math.pi / 2 + i * sweepAngle;
      final paint = Paint()
        ..color = segments[i]['color'] as Color
        ..style = PaintingStyle.fill;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepAngle,
        true,
        paint,
      );

      final dividerPaint = Paint()
        ..color = Colors.white24
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawLine(
        center,
        Offset(
          center.dx + radius * math.cos(startAngle),
          center.dy + radius * math.sin(startAngle),
        ),
        dividerPaint,
      );

      // Draw label
      final labelAngle = startAngle + sweepAngle / 2;
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(labelAngle);
      final textPainter = TextPainter(
        text: TextSpan(
          text: segments[i]['label'].toString(),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11.5,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(
        canvas,
        Offset(radius * 0.44, -textPainter.height / 2),
      );
      canvas.restore();
    }

    canvas.drawCircle(center, radius - 3, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _FortuneWheelPainter oldDelegate) => false;
}
