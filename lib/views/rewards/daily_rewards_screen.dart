import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/auth_provider.dart';
import '../../providers/user_provider.dart';
import '../../services/rewards_service.dart';
import '../shared/notification_bell_button.dart';
import '../user/login_screen.dart';

class DailyRewardsScreen extends StatefulWidget {
  final int initialTab;
  // 0 = Daily Streak, 1 = Fortune Wheel, 2 = Tarot Draw, 3 = Crystal Ball,
  // 4 = Zodiac Match, 5 = Quests, 6 = Redeem Store, 7 = History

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

  static const List<Map<String, dynamic>> _tabs = [
    {'label': 'Daily Streak', 'icon': Icons.calendar_today_rounded},
    {'label': 'Fortune Wheel', 'icon': Icons.rotate_right_rounded},
    {'label': 'Tarot Draw', 'icon': Icons.auto_awesome_rounded},
    {'label': 'Crystal Ball', 'icon': Icons.remove_red_eye_rounded},
    {'label': 'Zodiac Match', 'icon': Icons.psychology_rounded},
    {'label': 'Quests', 'icon': Icons.flag_rounded},
    {'label': 'Redeem Store', 'icon': Icons.store_rounded},
    {'label': 'History', 'icon': Icons.history_rounded},
  ];

  late int _activeTab;
  bool _isLoading = true;
  bool _isSpinning = false;
  bool _isCheckingIn = false;
  bool _isFlippingTarot = false;
  bool _isConsultingBall = false;
  bool _isConverting = false;
  String? _redeemingId;
  String? _usingPassId;

  Map<String, dynamic>? _summary;
  List<Map<String, dynamic>> _catalog = [];
  List<Map<String, dynamic>> _myPasses = [];
  List<Map<String, dynamic>> _myHistory = [];
  Map<String, dynamic>? _crystalBallResult;

  // Convert Karma Points state
  int _convertPoints = 100;
  String _convertServiceType = 'FreeChat';

  // Tarot state
  final List<Map<String, dynamic>> _tarotCards = [
    {'id': 0, 'name': 'Card I', 'flipped': false, 'result': null},
    {'id': 1, 'name': 'Card II', 'flipped': false, 'result': null},
    {'id': 2, 'name': 'Card III', 'flipped': false, 'result': null},
  ];
  Map<String, dynamic>? _selectedTarotResult;

  // Zodiac Memory Match state
  List<Map<String, dynamic>> _memoryCards = [];
  final List<int> _selectedMemoryIndices = [];
  bool _memoryStarted = false;
  int _memoryTimer = 0;
  int _memoryMatchedPairs = 0;
  Timer? _memoryInterval;
  Map<String, dynamic>? _memoryResult;

  // Wheel animation
  late AnimationController _wheelController;
  late Animation<double> _wheelAnimation;
  double _currentAngle = 0.0;

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab.clamp(0, _tabs.length - 1);
    _wheelController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    );
    _wheelAnimation = const AlwaysStoppedAnimation<double>(0.0);
    _initMemoryGame();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAllData());
  }

  @override
  void dispose() {
    _wheelController.dispose();
    _memoryInterval?.cancel();
    super.dispose();
  }

  Future<void> _loadAllData() async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    if (!auth.isLoggedIn) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    if (mounted) setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        _rewardsService.getGamificationSummary().catchError((_) => null),
        _rewardsService.getRewardCatalog().catchError((_) => <Map<String, dynamic>>[]),
        _rewardsService.getMyPasses().catchError((_) => <Map<String, dynamic>>[]),
        _rewardsService.getMyHistory().catchError((_) => <Map<String, dynamic>>[]),
      ]);
      if (!mounted) return;
      setState(() {
        _summary = results[0] as Map<String, dynamic>?;
        _catalog = results[1] as List<Map<String, dynamic>>;
        _myPasses = results[2] as List<Map<String, dynamic>>;
        _myHistory = results[3] as List<Map<String, dynamic>>;
        _isLoading = false;
      });
      Provider.of<UserProvider>(context, listen: false).fetchUserProfile();
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  int _intVal(dynamic v, [int fallback = 0]) {
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '') ?? fallback;
  }

  bool get _canCheckInToday => _summary?['canCheckInToday'] == true;
  bool get _canSpinToday => _summary == null || _summary!['canSpinToday'] == true;
  bool get _canFlipTarotToday => _summary == null || _summary!['canFlipTarotToday'] == true;
  bool get _canConsultBallToday => _summary == null || _summary!['canConsultCrystalBallToday'] == true;
  int get _pointsBalance => _intVal(_summary?['pointsBalance']);
  int get _freeMinutesReady => _intVal(_summary?['totalAvailableFreeMinutes']);
  int get _currentStreak => _intVal(_summary?['currentStreak']);
  int get _activePassesCount => _intVal(_summary?['activePassesCount']);
  String get _tierLevel => (_summary?['tierLevel'] ?? 'Mystic Novice').toString();

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppColors.errorRed : AppColors.successGreen,
      ),
    );
  }

  Future<void> _handleDailyCheckIn() async {
    if (_isCheckingIn) return;
    if (!_canCheckInToday) {
      _showSnack('You have already checked in today! Come back tomorrow.');
      return;
    }
    setState(() => _isCheckingIn = true);
    try {
      final res = await _rewardsService.dailyCheckIn();
      final success = res['success'] == true;
      _showSnack((res['message'] ?? (success ? 'Daily reward claimed!' : 'Check-in unavailable.')).toString(), isError: !success);
      if (success) await _loadAllData();
    } catch (e) {
      _showSnack('Daily check-in failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isCheckingIn = false);
    }
  }

  Future<void> _handleSpinWheel() async {
    if (_isSpinning) return;
    if (!_canSpinToday) {
      _showSnack('You have already used your daily fortune spin today! Come back tomorrow.');
      return;
    }

    setState(() => _isSpinning = true);
    try {
      final res = await _rewardsService.spinWheel();
      if (!mounted) return;
      if (res['success'] != true) {
        setState(() => _isSpinning = false);
        _showSnack((res['message'] ?? 'Unable to spin right now.').toString(), isError: true);
        return;
      }

      final prizeIndex = _intVal(res['prizeIndex']).clamp(0, _wheelSegments.length - 1);
      final segmentAngle = (2 * math.pi) / _wheelSegments.length;
      final prizeCenterOffset = prizeIndex * segmentAngle + segmentAngle / 2;
      final targetModulo = (2 * math.pi - prizeCenterOffset) % (2 * math.pi);
      final currentModulo = _currentAngle % (2 * math.pi);
      final deltaModulo = (targetModulo - currentModulo + 2 * math.pi) % (2 * math.pi);
      final targetAngle = _currentAngle + (5 * 2 * math.pi) + deltaModulo;

      _wheelAnimation = Tween<double>(begin: _currentAngle, end: targetAngle)
          .animate(CurvedAnimation(parent: _wheelController, curve: Curves.easeOutCubic));
      _wheelController.reset();
      await _wheelController.forward();
      _currentAngle = targetAngle;

      if (!mounted) return;
      setState(() => _isSpinning = false);
      await _loadAllData();
      if (!mounted) return;
      _showSpinResultDialog(res);
    } catch (e) {
      if (mounted) {
        setState(() => _isSpinning = false);
        _showSnack('Spin failed: $e', isError: true);
      }
    }
  }

  void _showSpinResultDialog(Map<String, dynamic> res) {
    final rawLabel = (res['prizeLabel'] ?? 'Reward').toString();
    final rawMessage = (res['message'] ?? 'Congratulations!').toString();
    final pts = _intVal(res['pointsEarned']);
    final prizeLabel = rawLabel.replaceAll(RegExp(r'\bPass\b', caseSensitive: false), 'Minutes').trim();
    final message = rawMessage.replaceAll(RegExp(r'\bPass\b', caseSensitive: false), 'Minutes').trim();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: const [
            Icon(Icons.auto_awesome_rounded, color: AppColors.accentGold, size: 26),
            SizedBox(width: 8),
            Expanded(
              child: Text('Fortune Wheel Reward', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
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
                  Text(prizeLabel, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.primary)),
                  if (pts > 0) ...[
                    const SizedBox(height: 6),
                    Text('+$pts Karma Points', style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.successGreen)),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13.5, color: Color(0xFF475569))),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              setState(() => _activeTab = 6);
            },
            child: const Text('Redeem Points'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Awesome!'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleFlipTarot(int cardIndex) async {
    if (_isFlippingTarot) return;
    if (!_canFlipTarotToday || _tarotCards[cardIndex]['flipped'] == true) {
      _showSnack('You already picked a card for today. Come again tomorrow!');
      return;
    }
    setState(() => _isFlippingTarot = true);
    try {
      final res = await _rewardsService.tarotFlip(cardIndex);
      if (!mounted) return;
      final success = res['success'] == true;
      setState(() {
        _isFlippingTarot = false;
        if (success) {
          _tarotCards[cardIndex]['flipped'] = true;
          _tarotCards[cardIndex]['result'] = res;
          _selectedTarotResult = res;
        }
      });
      _showSnack((res['message'] ?? (success ? 'Tarot card revealed!' : 'Unavailable')).toString(), isError: !success);
      if (success) await _loadAllData();
    } catch (e) {
      if (mounted) {
        setState(() => _isFlippingTarot = false);
        _showSnack('Tarot flip failed: $e', isError: true);
      }
    }
  }

  Future<void> _handleConsultCrystalBall() async {
    if (_isConsultingBall) return;
    if (!_canConsultBallToday) {
      _showSnack('You have already consulted the Crystal Ball today! Come back tomorrow.');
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
      _showSnack((res['message'] ?? (success ? 'Fortune revealed!' : 'Unavailable')).toString(), isError: !success);
      if (success) await _loadAllData();
    } catch (e) {
      if (mounted) {
        setState(() => _isConsultingBall = false);
        _showSnack('Crystal Ball failed: $e', isError: true);
      }
    }
  }

  void _initMemoryGame() {
    _memoryInterval?.cancel();
    final symbols = [
      {'symbol': '♈', 'name': 'Aries'},
      {'symbol': '♌', 'name': 'Leo'},
      {'symbol': '♏', 'name': 'Scorpio'},
    ];
    final deck = [...symbols, ...symbols].asMap().entries.map((e) => {
      'id': e.key,
      'symbol': e.value['symbol'],
      'name': e.value['name'],
      'flipped': false,
      'matched': false,
    }).toList();
    deck.shuffle();
    _memoryCards = deck;
    _selectedMemoryIndices.clear();
    _memoryMatchedPairs = 0;
    _memoryStarted = false;
    _memoryTimer = 0;
    _memoryResult = null;
  }

  void _startMemoryGame() {
    setState(() {
      _initMemoryGame();
      _memoryStarted = true;
    });
    _memoryInterval = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _memoryTimer++);
    });
  }

  void _flipMemoryCard(int idx) {
    if (!_memoryStarted) _startMemoryGame();
    final card = _memoryCards[idx];
    if (card['flipped'] == true || card['matched'] == true || _selectedMemoryIndices.length >= 2) return;

    setState(() {
      card['flipped'] = true;
      _selectedMemoryIndices.add(idx);
    });

    if (_selectedMemoryIndices.length == 2) {
      final i1 = _selectedMemoryIndices[0];
      final i2 = _selectedMemoryIndices[1];
      if (_memoryCards[i1]['symbol'] == _memoryCards[i2]['symbol']) {
        setState(() {
          _memoryCards[i1]['matched'] = true;
          _memoryCards[i2]['matched'] = true;
          _memoryMatchedPairs++;
          _selectedMemoryIndices.clear();
        });
        if (_memoryMatchedPairs == 3) {
          _completeMemoryGame();
        }
      } else {
        Future.delayed(const Duration(milliseconds: 700), () {
          if (!mounted) return;
          setState(() {
            _memoryCards[i1]['flipped'] = false;
            _memoryCards[i2]['flipped'] = false;
            _selectedMemoryIndices.clear();
          });
        });
      }
    }
  }

  Future<void> _completeMemoryGame() async {
    _memoryInterval?.cancel();
    final seconds = _memoryTimer;
    setState(() => _memoryStarted = false);
    try {
      final res = await _rewardsService.submitMemoryMatch(seconds);
      if (!mounted) return;
      setState(() => _memoryResult = res);
      _showSnack((res['message'] ?? 'Zodiac Match complete!').toString(), isError: res['success'] != true);
      await _loadAllData();
    } catch (e) {
      _showSnack('Failed to submit game score: $e', isError: true);
    }
  }

  Future<void> _handleRedeemItem(Map<String, dynamic> item) async {
    final catalogId = (item['catalogId'] ?? '').toString();
    final cost = _intVal(item['pointsCost']);
    if (_redeemingId != null || catalogId.isEmpty) return;
    if (_pointsBalance < cost) {
      _showSnack('Insufficient Karma Points. You need $cost points!', isError: true);
      return;
    }

    setState(() => _redeemingId = catalogId);
    try {
      final res = await _rewardsService.redeemReward(catalogId);
      if (!mounted) return;
      final success = res['success'] == true;
      setState(() => _redeemingId = null);
      _showSnack((res['message'] ?? (success ? 'Reward redeemed!' : 'Redemption failed.')).toString(), isError: !success);
      if (success) {
        await _loadAllData();
        if (mounted) setState(() => _activeTab = 7); // Switch to My Passes
      }
    } catch (e) {
      if (mounted) {
        setState(() => _redeemingId = null);
        _showSnack('Redemption failed: $e', isError: true);
      }
    }
  }

  Future<void> _handleConvertPoints() async {
    if (_isConverting) return;
    if (_pointsBalance < _convertPoints) {
      _showSnack('You need at least $_convertPoints Karma Points.', isError: true);
      return;
    }
    setState(() => _isConverting = true);
    try {
      final res = await _rewardsService.convertPointsToMinutes(_convertPoints, serviceType: _convertServiceType);
      if (!mounted) return;
      final success = res['success'] == true;
      setState(() => _isConverting = false);
      _showSnack((res['message'] ?? (success ? 'Points converted to free minutes!' : 'Conversion failed.')).toString(), isError: !success);
      if (success) await _loadAllData();
    } catch (e) {
      if (mounted) {
        setState(() => _isConverting = false);
        _showSnack('Conversion failed: $e', isError: true);
      }
    }
  }

  Future<void> _handleUsePass(Map<String, dynamic> pass) async {
    final passId = (pass['passId'] ?? '').toString();
    final passCode = (pass['passCode'] ?? '').toString();
    if (_usingPassId != null || pass['isUsed'] == true || passCode.isEmpty) return;

    setState(() => _usingPassId = passId);
    try {
      final res = await _rewardsService.usePass(passCode);
      if (!mounted) return;
      final success = res['success'] == true;
      setState(() => _usingPassId = null);
      _showSnack((res['message'] ?? (success ? 'Pass activated! Free minutes added.' : 'Failed to activate pass.')).toString(), isError: !success);
      if (success) await _loadAllData();
    } catch (e) {
      if (mounted) {
        setState(() => _usingPassId = null);
        _showSnack('Failed to activate pass: $e', isError: true);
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
          'Cosmic Rewards & Games',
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
                    const Icon(Icons.auto_awesome_rounded, color: AppColors.primary, size: 56),
                    const SizedBox(height: 14),
                    const Text(
                      'Sign In to Play & Earn Karma Rewards',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Claim daily streaks, spin the Fortune Wheel, draw Tarot cards, consult the Crystal Ball, and redeem Karma Points for Free Chat, Voice & Video minutes.',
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
                        await Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
                        if (mounted) _loadAllData();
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
                  onRefresh: _loadAllData,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Hub Summary Header (Tier, Karma Points, Free Minutes, Streak)
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            gradient: AppColors.cardGradient,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildHeaderStat('KARMA BALANCE', '$_pointsBalance Pts', AppColors.accentGold),
                                  ),
                                  Expanded(
                                    child: _buildHeaderStat('FREE MINUTES', '$_freeMinutesReady Mins', const Color(0xFF34D399)),
                                  ),
                                  Expanded(
                                    child: _buildHeaderStat('STREAK', '$_currentStreak Days', Colors.white),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('Tier: $_tierLevel', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                                  GestureDetector(
                                    onTap: () => setState(() => _activeTab = 6),
                                    child: const Text(
                                      'Redeem Points →',
                                      style: TextStyle(color: AppColors.accentGold, fontSize: 12, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Scrollable 9-Tab Bar matching Web App
                        SizedBox(
                          height: 42,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _tabs.length,
                            separatorBuilder: (_, __) => const SizedBox(width: 8),
                            itemBuilder: (ctx, i) {
                              final selected = _activeTab == i;
                              final tab = _tabs[i];
                              return InkWell(
                                onTap: () => setState(() => _activeTab = i),
                                borderRadius: BorderRadius.circular(20),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: selected ? AppColors.primary : Colors.white,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: selected ? AppColors.primary : const Color(0xFFE2E8F0)),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(tab['icon'] as IconData, size: 15, color: selected ? Colors.white : const Color(0xFF475569)),
                                      const SizedBox(width: 6),
                                      Text(
                                        tab['label'] as String,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12.5,
                                          color: selected ? Colors.white : const Color(0xFF475569),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 16),

                        if (_activeTab == 0) _buildStreakPane(),
                        if (_activeTab == 1) _buildSpinWheelPane(),
                        if (_activeTab == 2) _buildTarotPane(),
                        if (_activeTab == 3) _buildCrystalBallPane(),
                        if (_activeTab == 4) _buildMemoryMatchPane(),
                        if (_activeTab == 5) _buildQuestsPane(),
                        if (_activeTab == 6) _buildRedeemStorePane(),
                        if (_activeTab == 7) _buildHistoryPane(),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildHeaderStat(String label, String value, Color valueColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white60, fontSize: 10, fontWeight: FontWeight.bold)),
        const SizedBox(height: 2),
        Text(value, style: TextStyle(color: valueColor, fontSize: 16, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildStreakPane() {
    final rawCalendar = _summary?['streakCalendar'];
    final List<Map<String, dynamic>> calendar = rawCalendar is List && rawCalendar.isNotEmpty
        ? rawCalendar.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : [
            {'day': 1, 'points': 10, 'bonusDescription': '', 'isClaimed': false, 'isToday': true},
            {'day': 2, 'points': 15, 'bonusDescription': '', 'isClaimed': false, 'isToday': false},
            {'day': 3, 'points': 25, 'bonusDescription': '', 'isClaimed': false, 'isToday': false},
            {'day': 4, 'points': 40, 'bonusDescription': '', 'isClaimed': false, 'isToday': false},
            {'day': 5, 'points': 60, 'bonusDescription': 'Bonus Pass', 'isClaimed': false, 'isToday': false},
            {'day': 6, 'points': 80, 'bonusDescription': '', 'isClaimed': false, 'isToday': false},
            {'day': 7, 'points': 150, 'bonusDescription': 'Grand Wheel Spin', 'isClaimed': false, 'isToday': false},
          ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('7-Day Cosmic Login Streak', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
          const SizedBox(height: 4),
          const Text('Log in consecutive days to collect Karma Points and unlock a free wheel spin!', style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B))),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _canCheckInToday ? AppColors.primary : const Color(0xFFCBD5E1),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: (_isCheckingIn || !_canCheckInToday) ? null : _handleDailyCheckIn,
              icon: const Icon(Icons.card_giftcard_rounded),
              label: Text(
                _canCheckInToday ? 'Claim Day ${(_currentStreak % 7) + 1} Reward' : 'Checked In Today',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.85,
            ),
            itemCount: calendar.length,
            itemBuilder: (ctx, i) {
              final d = calendar[i];
              final isClaimed = d['isClaimed'] == true;
              final isToday = d['isToday'] == true;
              final dayNum = _intVal(d['day'], i + 1);
              final pts = _intVal(d['points'], 10);
              return GestureDetector(
                onTap: (isToday && _canCheckInToday) ? _handleDailyCheckIn : null,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isClaimed
                        ? const Color(0xFFECFDF5)
                        : (isToday ? const Color(0xFFF3E8FF) : const Color(0xFFF8FAFC)),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isClaimed
                          ? AppColors.successGreen
                          : (isToday ? AppColors.primary : const Color(0xFFE2E8F0)),
                      width: isToday ? 1.8 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('DAY $dayNum', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF64748B))),
                      const SizedBox(height: 4),
                      Icon(
                        isClaimed ? Icons.check_circle_rounded : (dayNum == 7 ? Icons.emoji_events_rounded : Icons.diamond_rounded),
                        size: 22,
                        color: isClaimed ? AppColors.successGreen : AppColors.accentGoldDark,
                      ),
                      const SizedBox(height: 4),
                      Text('+$pts Pts', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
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
          const Text('Daily Wheel of Fortune', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
          const SizedBox(height: 4),
          const Text('Spin once every 24 hours to win Free Chat, Video Call passes or Karma Points!', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B))),
          const SizedBox(height: 16),
          const Icon(Icons.arrow_drop_down_rounded, color: AppColors.accentGoldDark, size: 42),
          SizedBox(
            width: 280,
            height: 280,
            child: Stack(
              alignment: Alignment.center,
              children: [
                AnimatedBuilder(
                  animation: _wheelController,
                  builder: (context, child) {
                    final angle = _wheelController.isAnimating ? _wheelAnimation.value : _currentAngle;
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
                      boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 3))],
                    ),
                    alignment: Alignment.center,
                    child: _isSpinning
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.black))
                        : Text(_canSpinToday ? 'SPIN' : 'DONE', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.black)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _canSpinToday ? 'Spin is available!' : 'You used your daily spin. Come back tomorrow!',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: _canSpinToday ? AppColors.successGreen : const Color(0xFF64748B)),
          ),
        ],
      ),
    );
  }

  Widget _buildTarotPane() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          const Text('Daily Tarot Fortune Draw', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
          const SizedBox(height: 4),
          const Text('Select one of the three cosmic cards to reveal your daily tarot blessing & Karma Points!', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B))),
          const SizedBox(height: 18),
          Row(
            children: List.generate(_tarotCards.length, (idx) {
              final c = _tarotCards[idx];
              final flipped = c['flipped'] == true;
              final res = c['result'] as Map<String, dynamic>?;
              return Expanded(
                child: GestureDetector(
                  onTap: _isFlippingTarot ? null : () => _handleFlipTarot(idx),
                  child: Container(
                    height: 160,
                    margin: EdgeInsets.only(right: idx < 2 ? 10 : 0),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      gradient: flipped ? null : AppColors.primaryGradient,
                      color: flipped ? const Color(0xFFFDF8EC) : null,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.accentGold, width: 1.5),
                    ),
                    child: flipped && res != null
                        ? Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.wb_sunny_rounded, color: AppColors.accentGoldDark, size: 26),
                              const SizedBox(height: 6),
                              Text((res['cardName'] ?? '').toString(), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF0F172A)), maxLines: 2, overflow: TextOverflow.ellipsis),
                              const SizedBox(height: 6),
                              Text('+${_intVal(res['pointsEarned'])} PTS', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5, color: AppColors.successGreen)),
                            ],
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.auto_awesome_rounded, color: AppColors.accentGold, size: 32),
                              const SizedBox(height: 10),
                              Text(c['name'] as String, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                              const SizedBox(height: 6),
                              Text(_canFlipTarotToday ? 'PICK ME' : 'USED', style: const TextStyle(color: AppColors.accentGold, fontSize: 10.5, fontWeight: FontWeight.bold)),
                            ],
                          ),
                  ),
                ),
              );
            }),
          ),
          if (!_canFlipTarotToday) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.info_outline_rounded, size: 16, color: Color(0xFFB45309)),
                  SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'You already picked a card for today. Come again tomorrow!',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF92400E)),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_selectedTarotResult != null) ...[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: const Color(0xFFF3E8FF), borderRadius: BorderRadius.circular(12)),
              child: Column(
                children: [
                  Text((_selectedTarotResult!['cardName'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.primary)),
                  const SizedBox(height: 4),
                  Text((_selectedTarotResult!['cardDescription'] ?? '').toString(), textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: Color(0xFF334155))),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCrystalBallPane() {
    final fortuneText = (_crystalBallResult?['fortuneText'] ?? '').toString();
    final ptsEarned = _intVal(_crystalBallResult?['pointsEarned']);

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          const Text('Oracle Crystal Ball', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
          const SizedBox(height: 4),
          const Text('Gaze into the mystical sphere to receive a divine daily fortune & Karma points.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B))),
          const SizedBox(height: 22),
          Container(
            width: 130,
            height: 130,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(colors: [Color(0xFFC084FC), Color(0xFF6B21A8), Color(0xFF2E1065)]),
              boxShadow: [BoxShadow(color: AppColors.primary.withOpacity(_isConsultingBall ? 0.55 : 0.25), blurRadius: _isConsultingBall ? 28 : 16, spreadRadius: _isConsultingBall ? 6 : 2)],
            ),
            child: const Icon(Icons.auto_awesome_rounded, color: AppColors.accentGold, size: 50),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: (_isConsultingBall || !_canConsultBallToday) ? null : _handleConsultCrystalBall,
              icon: _isConsultingBall
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.remove_red_eye_rounded),
              label: Text(
                _canConsultBallToday ? (_isConsultingBall ? 'Gazing into Orb...' : 'Consult Crystal Ball') : 'Consulted Today',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
            ),
          ),
          if (fortuneText.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: const Color(0xFFFDF8EC), borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.accentGold.withOpacity(0.5))),
              child: Column(
                children: [
                  Text('"$fortuneText"', textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, fontStyle: FontStyle.italic, color: Color(0xFF0F172A))),
                  if (ptsEarned > 0) ...[
                    const SizedBox(height: 8),
                    Text('+$ptsEarned Karma Points Earned', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: AppColors.successGreen)),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMemoryMatchPane() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          const Text('Zodiac Alignment Memory Challenge', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
          const SizedBox(height: 4),
          const Text('Match all 3 pairs of Zodiac cards in record time to earn Karma Points!', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B))),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Time: ${_memoryTimer}s', style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary)),
              Text('Matches: $_memoryMatchedPairs/3', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
              TextButton.icon(onPressed: _startMemoryGame, icon: const Icon(Icons.refresh_rounded, size: 16), label: const Text('Reset')),
            ],
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 1.0),
            itemCount: _memoryCards.length,
            itemBuilder: (ctx, i) {
              final c = _memoryCards[i];
              final revealed = c['flipped'] == true || c['matched'] == true;
              return GestureDetector(
                onTap: () => _flipMemoryCard(i),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: revealed ? null : AppColors.primaryGradient,
                    color: c['matched'] == true ? const Color(0xFFECFDF5) : (revealed ? const Color(0xFFF3E8FF) : null),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c['matched'] == true ? AppColors.successGreen : AppColors.accentGold),
                  ),
                  alignment: Alignment.center,
                  child: revealed
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(c['symbol'] as String, style: const TextStyle(fontSize: 28, color: AppColors.primary)),
                            Text(c['name'] as String, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                          ],
                        )
                      : const Icon(Icons.star_rounded, color: AppColors.accentGold, size: 28),
                ),
              );
            },
          ),
          if (_memoryResult != null) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFECFDF5), borderRadius: BorderRadius.circular(10)),
              child: Text((_memoryResult!['message'] ?? '').toString(), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.successGreen)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildQuestsPane() {
    final rawQuests = _summary?['quests'];
    final quests = rawQuests is List
        ? rawQuests.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE2E8F0))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Cosmic Quests', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
          const SizedBox(height: 12),
          if (quests.isEmpty)
            const Text('No active quests right now.', style: TextStyle(color: Color(0xFF64748B)))
          else
            ...quests.map((q) {
              final progress = _intVal(q['progress']);
              final maxProg = _intVal(q['maxProgress'], 1).clamp(1, 999999);
              final completed = q['isCompleted'] == true;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE2E8F0))),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(child: Text((q['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0F172A)))),
                        Text('+${_intVal(q['pointsReward'])} PTS', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.primary)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text((q['description'] ?? '').toString(), style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(value: (progress / maxProg).clamp(0.0, 1.0), minHeight: 6),
                    const SizedBox(height: 4),
                    Text(completed ? 'Completed' : '$progress / $maxProg', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: completed ? AppColors.successGreen : const Color(0xFF64748B))),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildRedeemStorePane() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Direct Points-to-Free-Minutes Converter (100 Pts = 1 Free Min)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFD8B4FE)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Convert Karma Points to Free Minutes', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold, color: AppColors.primary)),
              const SizedBox(height: 4),
              const Text('100 Karma Points = 1 Free Minute for Chat, Voice Call, or Video Call.', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: _convertPoints,
                      decoration: const InputDecoration(labelText: 'Points', isDense: true, border: OutlineInputBorder()),
                      items: const [
                        DropdownMenuItem(value: 100, child: Text('100 Pts (1m)')),
                        DropdownMenuItem(value: 300, child: Text('300 Pts (3m)')),
                        DropdownMenuItem(value: 500, child: Text('500 Pts (5m)')),
                        DropdownMenuItem(value: 1000, child: Text('1000 Pts (10m)')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _convertPoints = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _convertServiceType,
                      decoration: const InputDecoration(labelText: 'Mode', isDense: true, border: OutlineInputBorder()),
                      items: const [
                        DropdownMenuItem(value: 'FreeChat', child: Text('Chat')),
                        DropdownMenuItem(value: 'FreeVoice', child: Text('Voice Call')),
                        DropdownMenuItem(value: 'FreeVideo', child: Text('Video Call')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _convertServiceType = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.ctaGreen, foregroundColor: Colors.white),
                  onPressed: (_isConverting || _pointsBalance < _convertPoints) ? null : _handleConvertPoints,
                  child: _isConverting
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text('Convert $_convertPoints Pts to ${_convertPoints ~/ 100} Free Min(s)', style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Rewards Catalog
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE2E8F0))),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Rewards Redemption Store', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                  Text('$_pointsBalance PTS', style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary)),
                ],
              ),
              const SizedBox(height: 12),
              if (_catalog.isEmpty)
                const Text('No rewards available right now.', style: TextStyle(color: Color(0xFF64748B)))
              else
                ..._catalog.map((item) {
                  final id = (item['catalogId'] ?? '').toString();
                  final cost = _intVal(item['pointsCost']);
                  final canRedeem = _pointsBalance >= cost;
                  final busy = _redeemingId == id;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE2E8F0))),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text((item['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0F172A))),
                              const SizedBox(height: 3),
                              Text((item['description'] ?? '').toString(), style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                              const SizedBox(height: 4),
                              Text('$cost PTS', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.accentGoldDark)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: canRedeem ? AppColors.primary : const Color(0xFFE2E8F0),
                            foregroundColor: canRedeem ? Colors.white : const Color(0xFF64748B),
                          ),
                          onPressed: (busy || !canRedeem) ? null : () => _handleRedeemItem(item),
                          child: busy
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Text('Redeem', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMyPassesPane() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE2E8F0))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('My Redeemed Session Passes', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
          const SizedBox(height: 4),
          const Text('Activate a pass to credit free minutes to your account for Chat, Voice, or Video readings.', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
          const SizedBox(height: 14),
          if (_myPasses.isEmpty)
            Column(
              children: [
                const Text("You don't have any active reward passes yet.", style: TextStyle(color: Color(0xFF64748B))),
                const SizedBox(height: 10),
                ElevatedButton(onPressed: () => setState(() => _activeTab = 6), child: const Text('Visit Redeem Store')),
              ],
            )
          else
            ..._myPasses.map((p) {
              final passId = (p['passId'] ?? '').toString();
              final passCode = (p['passCode'] ?? '').toString();
              final isUsed = p['isUsed'] == true;
              final busy = _usingPassId == passId;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE2E8F0))),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text((p['title'] ?? 'Session Pass').toString(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                          const SizedBox(height: 4),
                          GestureDetector(
                            onTap: () {
                              Clipboard.setData(ClipboardData(text: passCode));
                              _showSnack("Pass Code '$passCode' copied!");
                            },
                            child: Text('Code: $passCode (tap to copy)', style: const TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                    ),
                    isUsed
                        ? const Chip(label: Text('Activated', style: TextStyle(fontSize: 11, color: AppColors.successGreen)))
                        : ElevatedButton(
                            style: ElevatedButton.styleFrom(backgroundColor: AppColors.ctaGreen, foregroundColor: Colors.white),
                            onPressed: busy ? null : () => _handleUsePass(p),
                            child: busy
                                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : const Text('Activate', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                          ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildHistoryPane() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE2E8F0))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Reward & Free Minutes History', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
          const SizedBox(height: 12),
          if (_myHistory.isEmpty)
            const Text('No reward history recorded yet.', style: TextStyle(color: Color(0xFF64748B)))
          else
            ..._myHistory.map((h) {
              final title = (h['title'] ?? h['reason'] ?? h['source'] ?? 'Reward').toString();
              final pts = _intVal(h['points'] ?? h['pointsEarned']);
              final mins = _intVal(h['freeMinutes'] ?? h['minutes']);
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.stars_rounded, color: AppColors.accentGoldDark),
                title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                trailing: Text(
                  pts > 0 ? '+$pts PTS' : (mins > 0 ? '+${mins}m Free' : ''),
                  style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.successGreen),
                ),
              );
            }),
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

      canvas.drawArc(Rect.fromCircle(center: center, radius: radius), startAngle, sweepAngle, true, paint);

      final dividerPaint = Paint()
        ..color = Colors.white24
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawLine(
        center,
        Offset(center.dx + radius * math.cos(startAngle), center.dy + radius * math.sin(startAngle)),
        dividerPaint,
      );

      final labelAngle = startAngle + sweepAngle / 2;
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(labelAngle);
      final textPainter = TextPainter(
        text: TextSpan(
          text: segments[i]['label'].toString(),
          style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(canvas, Offset(radius * 0.44, -textPainter.height / 2));
      canvas.restore();
    }

    canvas.drawCircle(center, radius - 3, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _FortuneWheelPainter oldDelegate) => false;
}
