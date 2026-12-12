import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../services/advisor_service.dart';

class AdvisorWalletOverviewMetrics extends StatelessWidget {
  final Map<String, dynamic>? summaryData;
  final double fallbackBalance;

  const AdvisorWalletOverviewMetrics({
    Key? key,
    required this.summaryData,
    required this.fallbackBalance,
  }) : super(key: key);

  double _num(String key, [double fallback = 0]) {
    final v = summaryData?[key];
    if (v is num) return v.toDouble();
    return double.tryParse(v?.toString() ?? '') ?? fallback;
  }

  String _money(double val) => '\$${val.toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) {
    final available = _num('availableBalance', fallbackBalance);
    final totalEarnings = _num('totalEarnings');
    final processing = _num('processingWithdrawals');
    final withdrawn = _num('withdrawnAmount');
    final today = _num('earningsToday');
    final thisWeek = _num('earningsThisWeek');
    final thisMonth = _num('earningsThisMonth');
    final bonuses = _num('bonusesThisMonth');

    return Column(
      children: [
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 1.55,
          children: [
            _statCard(
              label: "AVAILABLE BALANCE",
              value: _money(available),
              sub: "Ready for withdrawal",
              bg: const Color(0xFF0F172A),
              titleColor: Colors.white70,
              valueColor: Colors.white,
              subColor: Colors.white60,
            ),
            _statCard(
              label: "TOTAL LIFETIME EARNINGS",
              value: _money(totalEarnings),
              sub: "Cumulative earnings",
              bg: const Color(0xFF065F46),
              titleColor: Colors.white70,
              valueColor: Colors.white,
              subColor: Colors.white60,
            ),
            _statCard(
              label: "PROCESSING WITHDRAWALS",
              value: _money(processing),
              sub: "Locked in review",
              bg: const Color(0xFFFFFBEB),
              border: const Color(0xFFFDE68A),
              titleColor: const Color(0xFF92400E),
              valueColor: const Color(0xFFB45309),
              subColor: const Color(0xFFD97706),
            ),
            _statCard(
              label: "TOTAL WITHDRAWN",
              value: _money(withdrawn),
              sub: "Successfully paid out",
              bg: const Color(0xFFF0F9FF),
              border: const Color(0xFFBAE6FD),
              titleColor: const Color(0xFF075985),
              valueColor: const Color(0xFF0369A1),
              subColor: const Color(0xFF0284C7),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _miniCard("Today", _money(today))),
            const SizedBox(width: 8),
            Expanded(child: _miniCard("This Week", _money(thisWeek))),
            const SizedBox(width: 8),
            Expanded(child: _miniCard("This Month", _money(thisMonth))),
            const SizedBox(width: 8),
            Expanded(child: _miniCard("Bonuses", _money(bonuses), valueColor: const Color(0xFF16A34A))),
          ],
        ),
      ],
    );
  }

  Widget _statCard({
    required String label,
    required String value,
    required String sub,
    required Color bg,
    Color? border,
    required Color titleColor,
    required Color valueColor,
    required Color subColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: border != null ? Border.all(color: border) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: titleColor, letterSpacing: 0.4),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: valueColor)),
          ),
          Text(sub, style: TextStyle(fontSize: 10.5, color: subColor), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Widget _miniCard(String label, String value, {Color valueColor = const Color(0xFF0F172A)}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)), maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: valueColor)),
          ),
        ],
      ),
    );
  }
}

class AdvisorPayoutMethodsTab extends StatefulWidget {
  final List<Map<String, dynamic>> methods;
  final VoidCallback onReload;

  const AdvisorPayoutMethodsTab({
    Key? key,
    required this.methods,
    required this.onReload,
  }) : super(key: key);

  @override
  State<AdvisorPayoutMethodsTab> createState() => _AdvisorPayoutMethodsTabState();
}

class _AdvisorPayoutMethodsTabState extends State<AdvisorPayoutMethodsTab> {
  final AdvisorService _advisorService = AdvisorService();
  bool _busy = false;

  String _statusLabel(int s) {
    switch (s) {
      case 1:
        return 'Pending Verification';
      case 2:
        return 'Verified';
      case 3:
        return 'Rejected';
      default:
        return 'Unverified';
    }
  }

  Color _statusBg(int s) {
    switch (s) {
      case 1:
        return const Color(0xFFFEF3C7);
      case 2:
        return const Color(0xFFDCFCE7);
      case 3:
        return const Color(0xFFFEE2E2);
      default:
        return const Color(0xFFF1F5F9);
    }
  }

  Color _statusFg(int s) {
    switch (s) {
      case 1:
        return const Color(0xFFB45309);
      case 2:
        return const Color(0xFF15803D);
      case 3:
        return const Color(0xFFB91C1C);
      default:
        return const Color(0xFF475569);
    }
  }

  Future<void> _showOtpDialog(String methodId) async {
    final otpCtrl = TextEditingController();
    bool verifying = false;
    await showDialog(
      context: context,
      barrierDismissible: !verifying,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text("Verify Payout Method", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Enter the OTP sent to your registered email to verify this payout method.",
                style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: otpCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: "OTP Code",
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: verifying ? null : () => Navigator.pop(ctx),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: verifying
                  ? null
                  : () async {
                      final code = otpCtrl.text.trim();
                      if (code.length < 4) return;
                      setDlg(() => verifying = true);
                      final res = await _advisorService.verifyPayoutOtp(methodId, code);
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      final ok = res['success'] == true;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(ok ? "Payout method verified!" : (res['error']?.toString() ?? "OTP verification failed")),
                          backgroundColor: ok ? AppColors.successGreen : AppColors.errorRed,
                        ),
                      );
                      if (ok) widget.onReload();
                    },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
              child: verifying
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text("Verify"),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _payoutFieldDecoration(String label, IconData icon, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
      labelStyle: const TextStyle(color: Color(0xFF475569), fontSize: 13, fontWeight: FontWeight.w500),
      prefixIcon: Icon(icon, size: 18, color: AppColors.primary),
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    );
  }

  Widget _methodChip({
    required int value,
    required int current,
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    final active = value == current;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
          decoration: BoxDecoration(
            color: active ? const Color(0xFFF3E8FF) : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active ? AppColors.primary : const Color(0xFFE2E8F0),
              width: active ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(icon, size: 20, color: active ? AppColors.primary : const Color(0xFF64748B)),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: active ? FontWeight.bold : FontWeight.w600,
                  color: active ? AppColors.primary : const Color(0xFF475569),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openAddPayoutDialog() async {
    int type = 2; // 1=SWIFT Bank, 2=PayPal, 4=Payoneer
    bool isDefault = true;
    final emailCtrl = TextEditingController();
    final fullNameCtrl = TextEditingController();
    final countryCtrl = TextEditingController(text: "United States");
    final bankNameCtrl = TextEditingController();
    final accountNumberCtrl = TextEditingController();
    final swiftCtrl = TextEditingController();
    final ibanCtrl = TextEditingController();
    final payoneerIdCtrl = TextEditingController();
    bool submitting = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: !submitting,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.90),
            padding: EdgeInsets.only(bottom: bottomInset),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                // Header
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3E8FF),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.account_balance_wallet_rounded, color: AppColors.primary, size: 22),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Add Payout Method",
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: Color(0xFF0F172A)),
                            ),
                            SizedBox(height: 2),
                            Text(
                              "Select your payout channel & verify with OTP",
                              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: submitting ? null : () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                ),

                // Scrollable Body
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Payout Channel",
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            _methodChip(
                              value: 2,
                              current: type,
                              label: "PayPal",
                              icon: Icons.payments_outlined,
                              onTap: submitting ? () {} : () => setDlg(() => type = 2),
                            ),
                            const SizedBox(width: 8),
                            _methodChip(
                              value: 4,
                              current: type,
                              label: "Payoneer",
                              icon: Icons.credit_card_rounded,
                              onTap: submitting ? () {} : () => setDlg(() => type = 4),
                            ),
                            const SizedBox(width: 8),
                            _methodChip(
                              value: 1,
                              current: type,
                              label: "SWIFT Bank",
                              icon: Icons.account_balance_rounded,
                              onTap: submitting ? () {} : () => setDlg(() => type = 1),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: fullNameCtrl,
                          decoration: _payoutFieldDecoration(
                            type == 1 ? "Account Holder Name *" : "Full Name *",
                            Icons.person_outline_rounded,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (type == 2 || type == 4) ...[
                          TextField(
                            controller: emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            decoration: _payoutFieldDecoration(
                              type == 2 ? "PayPal Email *" : "Payoneer Email *",
                              Icons.email_outlined,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (type == 4) ...[
                          TextField(
                            controller: payoneerIdCtrl,
                            decoration: _payoutFieldDecoration(
                              "Payoneer Customer ID (Optional)",
                              Icons.badge_outlined,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (type == 1) ...[
                          TextField(
                            controller: bankNameCtrl,
                            decoration: _payoutFieldDecoration("Bank Name *", Icons.account_balance_outlined),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: accountNumberCtrl,
                            decoration: _payoutFieldDecoration("Account Number *", Icons.numbers_rounded),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: swiftCtrl,
                            decoration: _payoutFieldDecoration("SWIFT / BIC Code *", Icons.code_rounded),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: ibanCtrl,
                            decoration: _payoutFieldDecoration("IBAN (Optional)", Icons.receipt_long_outlined),
                          ),
                          const SizedBox(height: 12),
                        ],
                        TextField(
                          controller: countryCtrl,
                          decoration: _payoutFieldDecoration("Country", Icons.public_rounded),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            value: isDefault,
                            activeColor: AppColors.primary,
                            onChanged: submitting ? null : (v) => setDlg(() => isDefault = v),
                            title: const Text(
                              "Set as default payout method",
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Footer Actions
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(top: BorderSide(color: Color(0xFFF1F5F9))),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: submitting ? null : () => Navigator.pop(ctx),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF475569),
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: const Text("Cancel", style: TextStyle(fontWeight: FontWeight.w600)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: submitting
                              ? null
                              : () async {
                                  final name = fullNameCtrl.text.trim();
                                  final email = emailCtrl.text.trim();
                                  final country = countryCtrl.text.trim().isEmpty ? 'United States' : countryCtrl.text.trim();
                                  final missingBank = type == 1 &&
                                      (bankNameCtrl.text.trim().isEmpty ||
                                          accountNumberCtrl.text.trim().isEmpty ||
                                          swiftCtrl.text.trim().isEmpty);
                                  if (name.isEmpty || ((type == 2 || type == 4) && email.isEmpty) || missingBank) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text("Please fill in all required fields"),
                                        backgroundColor: AppColors.errorRed,
                                      ),
                                    );
                                    return;
                                  }
                                  final dto = <String, dynamic>{
                                    'type': type,
                                    'isDefault': isDefault,
                                    'currency': 'USD',
                                    'country': country,
                                    if (type == 1) ...{
                                      'accountHolderName': name,
                                      'bankName': bankNameCtrl.text.trim(),
                                      'bankCountry': country,
                                      'accountNumber': accountNumberCtrl.text.trim(),
                                      'swiftBicCode': swiftCtrl.text.trim(),
                                      if (ibanCtrl.text.trim().isNotEmpty) 'iban': ibanCtrl.text.trim(),
                                      'accountType': 'Savings',
                                    },
                                    if (type == 2) ...{
                                      'payPalFullName': name,
                                      'payPalEmail': email,
                                      'payPalCountry': country,
                                      'payPalCurrency': 'USD',
                                    },
                                    if (type == 4) ...{
                                      'payoneerAccountHolderName': name,
                                      'payoneerEmail': email,
                                      'payoneerCountry': country,
                                      'payoneerCurrency': 'USD',
                                      if (payoneerIdCtrl.text.trim().isNotEmpty) 'payoneerCustomerId': payoneerIdCtrl.text.trim(),
                                    },
                                  };
                                  setDlg(() => submitting = true);
                                  final res = await _advisorService.addPayoutMethod(dto);
                                  if (!ctx.mounted) return;
                                  Navigator.pop(ctx);
                                  final ok = res['success'] == true && res['data'] != null;
                                  if (ok) {
                                    widget.onReload();
                                    _showOtpDialog(res['data'].toString());
                                  } else {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(res['error']?.toString() ?? "Failed to add payout method"),
                                        backgroundColor: AppColors.errorRed,
                                      ),
                                    );
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: submitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Text("Save & Verify", style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "Saved Payout Methods",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              ),
              ElevatedButton.icon(
                onPressed: _busy ? null : _openAddPayoutDialog,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text("Add Method", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (widget.methods.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Text(
                "No payout methods added yet. Add PayPal, Payoneer, or Bank Transfer to request withdrawals.",
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
              ),
            )
          else
            ...widget.methods.map((m) {
              final id = (m['id'] ?? '').toString();
              final label = (m['label'] ?? 'Payout Method').toString();
              final masked = (m['masked'] ?? m['payPalEmail'] ?? m['payoneerEmail'] ?? '').toString();
              final isDefault = m['isDefault'] == true;
              final status = (m['verificationStatus'] is num) ? (m['verificationStatus'] as num).toInt() : 0;

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: isDefault ? AppColors.primary : const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0F172A))),
                        ),
                        if (isDefault)
                          Container(
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(color: const Color(0xFFEDE9FE), borderRadius: BorderRadius.circular(12)),
                            child: const Text("Default", style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF5B21B6))),
                          ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: _statusBg(status), borderRadius: BorderRadius.circular(12)),
                          child: Text(_statusLabel(status), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: _statusFg(status))),
                        ),
                      ],
                    ),
                    if (masked.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(masked, style: const TextStyle(color: Color(0xFF64748B), fontSize: 12.5)),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (status != 2)
                          OutlinedButton(
                            onPressed: _busy
                                ? null
                                : () async {
                                    await _advisorService.sendPayoutOtp(id);
                                    if (mounted) _showOtpDialog(id);
                                  },
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text("Verify OTP", style: TextStyle(fontSize: 11.5)),
                          ),
                        if (!isDefault)
                          OutlinedButton(
                            onPressed: _busy
                                ? null
                                : () async {
                                    setState(() => _busy = true);
                                    await _advisorService.setDefaultPayoutMethod(id);
                                    if (mounted) setState(() => _busy = false);
                                    widget.onReload();
                                  },
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text("Set Default", style: TextStyle(fontSize: 11.5)),
                          ),
                        OutlinedButton(
                          onPressed: _busy
                              ? null
                              : () async {
                                  setState(() => _busy = true);
                                  await _advisorService.deletePayoutMethod(id);
                                  if (mounted) setState(() => _busy = false);
                                  widget.onReload();
                                },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.errorRed,
                            side: const BorderSide(color: Color(0xFFFECACA)),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text("Delete", style: TextStyle(fontSize: 11.5)),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

class AdvisorWithdrawalsTab extends StatefulWidget {
  final double availableBalance;
  final Map<String, dynamic>? policy;
  final List<Map<String, dynamic>> payoutMethods;
  final List<Map<String, dynamic>> withdrawals;
  final VoidCallback onReload;

  const AdvisorWithdrawalsTab({
    Key? key,
    required this.availableBalance,
    required this.policy,
    required this.payoutMethods,
    required this.withdrawals,
    required this.onReload,
  }) : super(key: key);

  @override
  State<AdvisorWithdrawalsTab> createState() => _AdvisorWithdrawalsTabState();
}

class _AdvisorWithdrawalsTabState extends State<AdvisorWithdrawalsTab> {
  final AdvisorService _advisorService = AdvisorService();
  final TextEditingController _amountCtrl = TextEditingController();
  String? _selectedMethodId;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _pickDefaultMethod();
  }

  @override
  void didUpdateWidget(covariant AdvisorWithdrawalsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selectedMethodId == null) _pickDefaultMethod();
  }

  void _pickDefaultMethod() {
    if (widget.payoutMethods.isEmpty) return;
    final def = widget.payoutMethods.firstWhere(
      (m) => m['isDefault'] == true,
      orElse: () => widget.payoutMethods.first,
    );
    _selectedMethodId = def['id']?.toString();
  }

  String _statusLabel(int s) {
    switch (s) {
      case 0:
        return 'Pending';
      case 1:
        return 'Approved';
      case 2:
        return 'Paid';
      case 3:
        return 'Declined';
      case 4:
        return 'Cancelled';
      case 5:
        return 'Under Review';
      case 6:
        return 'Processing';
      case 7:
        return 'Failed';
      case 8:
        return 'Info Requested';
      default:
        return 'Pending';
    }
  }

  Color _statusBg(int s) {
    if (s == 2 || s == 1) return const Color(0xFFDCFCE7);
    if (s == 3 || s == 7 || s == 4) return const Color(0xFFFEE2E2);
    return const Color(0xFFFEF3C7);
  }

  Color _statusFg(int s) {
    if (s == 2 || s == 1) return const Color(0xFF15803D);
    if (s == 3 || s == 7 || s == 4) return const Color(0xFFB91C1C);
    return const Color(0xFFB45309);
  }

  Future<void> _submitWithdrawal() async {
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter a valid withdrawal amount."), backgroundColor: AppColors.errorRed),
      );
      return;
    }
    if (_selectedMethodId == null || _selectedMethodId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please add and select a payout method first in Payout Methods tab."),
          backgroundColor: AppColors.errorRed,
        ),
      );
      return;
    }
    if (amount > widget.availableBalance) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Amount exceeds available balance (\$${widget.availableBalance.toStringAsFixed(2)})."),
          backgroundColor: AppColors.errorRed,
        ),
      );
      return;
    }
    final minAmt = (widget.policy?['minAmount'] is num) ? (widget.policy!['minAmount'] as num).toDouble() : 0.0;
    final maxAmt = (widget.policy?['maxAmount'] is num) ? (widget.policy!['maxAmount'] as num).toDouble() : 0.0;
    if (minAmt > 0 && amount < minAmt) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Minimum withdrawal is \$${minAmt.toStringAsFixed(2)}."), backgroundColor: AppColors.errorRed),
      );
      return;
    }
    if (maxAmt > 0 && amount > maxAmt) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Maximum withdrawal is \$${maxAmt.toStringAsFixed(2)}."), backgroundColor: AppColors.errorRed),
      );
      return;
    }

    setState(() => _submitting = true);
    final res = await _advisorService.createWithdrawRequest(
      amount: amount,
      payoutMethodId: _selectedMethodId!,
    );
    if (!mounted) return;
    setState(() => _submitting = false);

    final ok = res['success'] == true;
    if (ok) {
      _amountCtrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Withdrawal request submitted successfully!"), backgroundColor: AppColors.successGreen),
      );
      widget.onReload();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['error']?.toString() ?? "Failed to create withdrawal request"),
          backgroundColor: AppColors.errorRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final minAmt = (widget.policy?['minAmount'] is num) ? (widget.policy!['minAmount'] as num).toDouble() : null;
    final maxAmt = (widget.policy?['maxAmount'] is num) ? (widget.policy!['maxAmount'] as num).toDouble() : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Request Withdrawal Form
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Request Withdrawal",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    "Available: \$${widget.availableBalance.toStringAsFixed(2)}",
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF15803D)),
                  ),
                  if (minAmt != null)
                    Text("•  Min: \$${minAmt.toStringAsFixed(0)}", style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                  if (maxAmt != null && maxAmt > 0)
                    Text("•  Max: \$${maxAmt.toStringAsFixed(0)}", style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: "Withdrawal Amount (USD)",
                  prefixText: "\$ ",
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (widget.payoutMethods.isEmpty)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    "Please add and verify a payout method in the Payout Methods tab before requesting a withdrawal.",
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF92400E)),
                  ),
                )
              else
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  value: widget.payoutMethods.any((m) => m['id']?.toString() == _selectedMethodId)
                      ? _selectedMethodId
                      : null,
                  decoration: InputDecoration(
                    labelText: "Payout Method",
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
                    ),
                  ),
                  items: widget.payoutMethods.map((m) {
                    final id = (m['id'] ?? '').toString();
                    final label = (m['label'] ?? 'Method').toString();
                    final masked = (m['masked'] ?? '').toString();
                    return DropdownMenuItem(
                      value: id,
                      child: Text(
                        masked.isNotEmpty ? "$label ($masked)" : label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (v) => setState(() => _selectedMethodId = v),
                ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _submitting ? null : _submitWithdrawal,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2E7D32),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _submitting
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text("Submit Withdrawal Request", style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Withdrawal History List
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Withdrawal History",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 12),
              if (widget.withdrawals.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text("No withdrawal requests yet.", style: TextStyle(color: Color(0xFF64748B), fontSize: 13)),
                  ),
                )
              else
                ...widget.withdrawals.map((w) {
                  final amt = (w['amount'] is num) ? (w['amount'] as num).toDouble() : 0.0;
                  final status = (w['status'] is num) ? (w['status'] as num).toInt() : 0;
                  final method = (w['payoutMethodLabel'] ?? w['payoutMethodName'] ?? 'Payout').toString();
                  final rawDate = (w['requestedAt'] ?? w['createdAt'] ?? '').toString();
                  final dt = DateTime.tryParse(rawDate)?.toLocal();
                  final dateStr = dt != null ? DateFormat('dd MMM yyyy, h:mm a').format(dt) : rawDate;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "\$${amt.toStringAsFixed(2)}",
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF0F172A)),
                              ),
                              const SizedBox(height: 2),
                              Text(method, style: const TextStyle(fontSize: 12, color: Color(0xFF475569))),
                              if (dateStr.isNotEmpty)
                                Text(dateStr, style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8))),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: _statusBg(status), borderRadius: BorderRadius.circular(20)),
                          child: Text(
                            _statusLabel(status),
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: _statusFg(status)),
                          ),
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
}
