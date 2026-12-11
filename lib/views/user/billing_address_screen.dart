import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_styles.dart';
import '../../models/package_model.dart';
import '../../models/user_model.dart';
import '../../providers/user_provider.dart';
import '../../services/payment_service.dart';
import '../shared/custom_text_field.dart';
import '../shared/notification_bell_button.dart';

class BillingAddressScreen extends StatefulWidget {
  const BillingAddressScreen({Key? key}) : super(key: key);

  @override
  State<BillingAddressScreen> createState() => _BillingAddressScreenState();
}

class _BillingAddressScreenState extends State<BillingAddressScreen> {
  final PaymentService _paymentService = PaymentService();
  List<CountryDto> _countries = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      Provider.of<UserProvider>(context, listen: false).fetchBillingAddresses();
      final ctrs = await _paymentService.getCountries();
      if (mounted) {
        setState(() => _countries = ctrs);
      }
    });
  }

  String _displayCountryName(BillingAddressDto addr) {
    if (addr.countryCode != null && addr.countryCode!.trim().isNotEmpty) {
      return addr.countryCode!.trim();
    }
    for (final c in _countries) {
      if (c.id.toLowerCase() == addr.country.toLowerCase()) {
        return c.countryText;
      }
    }
    return addr.country;
  }

  void _showAddressDialog({BillingAddressDto? existing}) {
    final userProv = Provider.of<UserProvider>(context, listen: false);
    final user = userProv.user;

    final firstNameCtrl = TextEditingController(text: existing?.firstName ?? user?.firstName ?? '');
    final lastNameCtrl = TextEditingController(text: existing?.lastName ?? user?.lastName ?? '');
    final emailCtrl = TextEditingController(text: existing?.email ?? user?.email ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? user?.phoneNumber ?? '');
    final rawDob = existing?.dateOfBirth ?? user?.dateOfBirth ?? '';
    final dobCtrl = TextEditingController(
      text: rawDob.contains('T') ? rawDob.split('T').first : (rawDob == 'Not set' ? '' : rawDob),
    );
    final address1Ctrl = TextEditingController(text: existing?.addressLine1 ?? user?.addressStreet ?? '');
    final address2Ctrl = TextEditingController(text: existing?.addressLine2 ?? '');
    final cityCtrl = TextEditingController(text: existing?.city ?? user?.addressCity ?? '');
    final stateCtrl = TextEditingController(text: existing?.state ?? user?.addressState ?? '');
    final zipCtrl = TextEditingController(text: existing?.postalCode ?? user?.addressZip ?? '');
    CountryDto? selectedCountry;
    if (_countries.isNotEmpty) {
      final target = (existing?.country ?? existing?.countryCode ?? user?.addressCountry ?? 'United States').trim().toLowerCase();
      selectedCountry = _countries.firstWhere(
        (c) =>
            c.id.toLowerCase() == target ||
            c.countryText.toLowerCase() == target ||
            (c.countryCode ?? '').toLowerCase() == target,
        orElse: () => _countries.first,
      );
    }
    bool isDefault = existing?.isDefault ?? true;
    bool isSaving = false;
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      barrierDismissible: !isSaving,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(
            existing != null ? "Edit Billing Address" : "Add Billing Address",
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppColors.primary),
          ),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: CustomTextField(
                            controller: firstNameCtrl,
                            labelText: "First Name *",
                            validator: (v) => (v == null || v.trim().isEmpty) ? "Required" : null,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: CustomTextField(
                            controller: lastNameCtrl,
                            labelText: "Last Name *",
                            validator: (v) => (v == null || v.trim().isEmpty) ? "Required" : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    CustomTextField(
                      controller: emailCtrl,
                      labelText: "Email *",
                      keyboardType: TextInputType.emailAddress,
                      validator: (v) => (v == null || v.trim().isEmpty) ? "Required" : null,
                    ),
                    const SizedBox(height: 10),
                    CustomTextField(
                      controller: phoneCtrl,
                      labelText: "Phone Number *",
                      keyboardType: TextInputType.phone,
                      validator: (v) => (v == null || v.trim().isEmpty) ? "Required" : null,
                    ),
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: () async {
                        final initial = DateTime.tryParse(dobCtrl.text.trim()) ?? DateTime(1995, 1, 1);
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: initial,
                          firstDate: DateTime(1920),
                          lastDate: DateTime.now(),
                        );
                        if (picked != null) {
                          setDialogState(() {
                            dobCtrl.text =
                                '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                          });
                        }
                      },
                      child: AbsorbPointer(
                        child: CustomTextField(
                          controller: dobCtrl,
                          labelText: "Date of Birth (YYYY-MM-DD)",
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    CustomTextField(
                      controller: address1Ctrl,
                      labelText: "Address Line 1 *",
                      validator: (v) => (v == null || v.trim().isEmpty) ? "Required" : null,
                    ),
                    const SizedBox(height: 10),
                    CustomTextField(
                      controller: address2Ctrl,
                      labelText: "Address Line 2 (Optional)",
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: CustomTextField(
                            controller: cityCtrl,
                            labelText: "City *",
                            validator: (v) => (v == null || v.trim().isEmpty) ? "Required" : null,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: CustomTextField(
                            controller: stateCtrl,
                            labelText: "State / Region *",
                            validator: (v) => (v == null || v.trim().isEmpty) ? "Required" : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: DropdownButtonFormField<CountryDto>(
                            value: selectedCountry,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: "Country *",
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            items: _countries
                                .map((c) => DropdownMenuItem<CountryDto>(
                                      value: c,
                                      child: Text(c.countryText, overflow: TextOverflow.ellipsis),
                                    ))
                                .toList(),
                            onChanged: (val) => setDialogState(() => selectedCountry = val),
                            validator: (v) => v == null ? "Required" : null,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: CustomTextField(
                            controller: zipCtrl,
                            labelText: "Postal / Zip *",
                            validator: (v) => (v == null || v.trim().isEmpty) ? "Required" : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text("Set as Default Address", style: TextStyle(fontSize: 13)),
                      value: isDefault,
                      activeColor: AppColors.primary,
                      onChanged: (v) => setDialogState(() => isDefault = v ?? true),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(ctx),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              onPressed: isSaving
                  ? null
                  : () async {
                      if (!(formKey.currentState?.validate() ?? false)) return;
                      setDialogState(() => isSaving = true);

                      final dto = BillingAddressDto(
                        billingId: existing?.billingId,
                        firstName: firstNameCtrl.text.trim(),
                        lastName: lastNameCtrl.text.trim(),
                        email: emailCtrl.text.trim(),
                        phone: phoneCtrl.text.trim(),
                        dateOfBirth: dobCtrl.text.trim().isNotEmpty ? dobCtrl.text.trim() : null,
                        addressLine1: address1Ctrl.text.trim(),
                        addressLine2: address2Ctrl.text.trim(),
                        city: cityCtrl.text.trim(),
                        state: stateCtrl.text.trim(),
                        country: selectedCountry?.id ?? "00000000-0000-0000-0000-000000000001",
                        countryCode: selectedCountry?.countryText ?? "United States",
                        postalCode: zipCtrl.text.trim(),
                        isDefault: isDefault,
                      );

                      final ok = existing != null && existing.billingId != null
                          ? await userProv.updateBillingAddress(dto)
                          : await userProv.createBillingAddress(dto);

                      if (!mounted) return;
                      if (ok) {
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(existing != null ? "Billing address updated!" : "Billing address saved!"),
                            backgroundColor: AppColors.successGreen,
                          ),
                        );
                      } else {
                        setDialogState(() => isSaving = false);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(userProv.errorMessage ?? "Failed to save billing address."),
                            backgroundColor: AppColors.errorRed,
                          ),
                        );
                      }
                    },
              child: isSaving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(existing != null ? "Update" : "Save"),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BillingAddressDto addr) async {
    if (addr.billingId == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Delete Billing Address"),
        content: Text("Remove '${addr.addressLine1}' from your saved billing addresses?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.errorRed, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Delete"),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final userProv = Provider.of<UserProvider>(context, listen: false);
    final ok = await userProv.deleteBillingAddress(addr.billingId!);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? "Billing address deleted." : (userProv.errorMessage ?? "Failed to delete billing address.")),
        backgroundColor: ok ? AppColors.successGreen : AppColors.errorRed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userProv = Provider.of<UserProvider>(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text("Billing Addresses", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        actions: const [
          NotificationBellButton(onlyWhenPushed: true),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        onPressed: () => _showAddressDialog(),
        child: const Icon(Icons.add_location_alt_rounded, color: Colors.white),
      ),
      body: userProv.isLoading && userProv.billingAddresses.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : userProv.billingAddresses.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.location_off_outlined, size: 48, color: AppColors.primary),
                          const SizedBox(height: 12),
                          const Text(
                            "No Billing Addresses Saved",
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            "Add a billing address for faster checkout and payment verification.",
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                          ),
                          const SizedBox(height: 18),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            onPressed: () => _showAddressDialog(),
                            icon: const Icon(Icons.add_location_alt_rounded, size: 18),
                            label: const Text("Add Billing Address", style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: AppStyles.paddingPage,
                  itemCount: userProv.billingAddresses.length,
                  itemBuilder: (ctx, i) {
                    final addr = userProv.billingAddresses[i];
                    final fullName = '${addr.firstName ?? ''} ${addr.lastName ?? ''}'.trim();
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: AppStyles.paddingCard,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(AppStyles.borderRadiusMedium),
                        border: Border.all(color: addr.isDefault ? AppColors.primary.withOpacity(0.45) : const Color(0xFFE2E8F0)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.03),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.location_on_outlined, color: AppColors.primary),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    if (fullName.isNotEmpty)
                                      Flexible(
                                        child: Text(
                                          fullName,
                                          style: const TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.bold, fontSize: 15),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    if (addr.isDefault) ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF3E8FF),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: const Text(
                                          "DEFAULT",
                                          style: TextStyle(color: AppColors.primary, fontSize: 9.5, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(addr.addressLine1, style: const TextStyle(color: Color(0xFF1E293B), fontWeight: FontWeight.w600, fontSize: 13.5)),
                                if (addr.addressLine2 != null && addr.addressLine2!.isNotEmpty)
                                  Text(addr.addressLine2!, style: const TextStyle(color: Color(0xFF64748B), fontSize: 12.5)),
                                Text("${addr.city}, ${addr.state} ${addr.postalCode}", style: const TextStyle(color: Color(0xFF64748B), fontSize: 12.5)),
                                Text(_displayCountryName(addr), style: const TextStyle(color: Color(0xFF64748B), fontSize: 12.5)),
                                if (addr.phone != null && addr.phone!.isNotEmpty)
                                  Text(addr.phone!, style: const TextStyle(color: AppColors.primary, fontSize: 12)),
                              ],
                            ),
                          ),
                          Column(
                            children: [
                              IconButton(
                                tooltip: "Edit",
                                icon: const Icon(Icons.edit_outlined, color: AppColors.primary, size: 20),
                                onPressed: () => _showAddressDialog(existing: addr),
                              ),
                              if (addr.billingId != null)
                                IconButton(
                                  tooltip: "Delete",
                                  icon: const Icon(Icons.delete_outline_rounded, color: AppColors.errorRed, size: 20),
                                  onPressed: () => _confirmDelete(addr),
                                ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}
