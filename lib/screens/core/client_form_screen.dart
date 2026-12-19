import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../models/firestore_client_model.dart';
import '../../services/client_firestore_repository.dart';
import '../../theme/app_colors.dart';
import '../../utils/client_validators.dart';
import '../../widgets/glass/glass.dart';

/// Dedicated Create & Edit screen for a Cloud Firestore client record at:
/// `users/{uid}/clients/{clientId}`
///
/// Screens never touch Firestore directly; all writes and duplicate checks are
/// delegated to [ClientRepository].
class ClientFormScreen extends StatefulWidget {
  final String userId;
  final FirestoreClient? existingClient;
  final ClientRepository? repository;

  const ClientFormScreen({
    super.key,
    required this.userId,
    this.existingClient,
    this.repository,
  });

  bool get isEditing => existingClient != null;

  @override
  State<ClientFormScreen> createState() => _ClientFormScreenState();
}

class _ClientFormScreenState extends State<ClientFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _companyController;
  late final TextEditingController _contactController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;
  late final TextEditingController _countryController;
  late final TextEditingController _tradeVolumeController;
  late final TextEditingController _totalDealsController;
  late final TextEditingController _ratingController;
  late final TextEditingController _paymentTermsController;

  late ClientRole _selectedRole;
  late ClientStatus _selectedStatus;
  late bool _isVerified;

  bool _isSaving = false;
  bool _hasSubmittedOnce = false;
  String? _submitError;

  ClientRepository get _repo =>
      widget.repository ?? ClientFirestoreRepository.instance;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingClient;

    _companyController = TextEditingController(
      text: existing?.companyName ?? '',
    );
    _contactController = TextEditingController(
      text: existing?.contactPerson ?? '',
    );
    _emailController = TextEditingController(text: existing?.email ?? '');
    _phoneController = TextEditingController(text: existing?.phone ?? '');
    _countryController = TextEditingController(text: existing?.country ?? '');
    _tradeVolumeController = TextEditingController(
      text: existing != null
          ? existing.tradeVolumeUsd.toStringAsFixed(
              existing.tradeVolumeUsd.truncateToDouble() ==
                      existing.tradeVolumeUsd
                  ? 0
                  : 2,
            )
          : '',
    );
    _totalDealsController = TextEditingController(
      text: existing != null ? existing.totalDeals.toString() : '',
    );
    _ratingController = TextEditingController(
      text: existing != null ? existing.rating.toStringAsFixed(1) : '4.5',
    );
    _paymentTermsController = TextEditingController(
      text: existing?.paymentTerms ?? 'LC at sight / 30 days',
    );

    _selectedRole = existing?.role ?? ClientRole.importer;
    _selectedStatus = existing?.status ?? ClientStatus.active;
    _isVerified = existing?.isVerified ?? false;
  }

  @override
  void dispose() {
    _companyController.dispose();
    _contactController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _countryController.dispose();
    _tradeVolumeController.dispose();
    _totalDealsController.dispose();
    _ratingController.dispose();
    _paymentTermsController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    setState(() {
      _hasSubmittedOnce = true;
      _submitError = null;
    });

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() => _isSaving = true);

    final record = FirestoreClient(
      id: widget.existingClient?.id ?? '',
      companyName: _companyController.text.trim(),
      contactPerson: _contactController.text.trim(),
      email: _emailController.text.trim(),
      phone: _phoneController.text.trim(),
      country: _countryController.text.trim(),
      role: _selectedRole,
      status: _selectedStatus,
      tradeVolumeUsd: double.parse(_tradeVolumeController.text.trim()),
      totalDeals: int.parse(_totalDealsController.text.trim()),
      rating: double.parse(_ratingController.text.trim()),
      isVerified: _isVerified,
      paymentTerms: _paymentTermsController.text.trim(),
      createdAt: widget.existingClient?.createdAt,
      updatedAt: widget.existingClient?.updatedAt,
    );

    try {
      if (widget.isEditing) {
        await _repo.updateClient(widget.userId, record);
      } else {
        await _repo.createClient(widget.userId, record);
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.isEditing
                      ? '${record.companyName} updated successfully.'
                      : '${record.companyName} saved to Cloud Firestore.',
                ),
              ),
            ],
          ),
          backgroundColor: AppColors.successGreen,
        ),
      );
      Navigator.pop(context, true);
    } on ClientRepositoryException catch (e) {
      if (!mounted) return;
      setState(() => _submitError = e.message);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.error_outline, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text(e.message)),
            ],
          ),
          backgroundColor: AppColors.alertRed,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      const fallback = 'Unexpected error while saving. Please try again.';
      setState(() => _submitError = fallback);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(fallback),
          backgroundColor: AppColors.alertRed,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.cardDark : Colors.white;
    final borderColor = isDark ? AppColors.borderDark : const Color(0xFFE2E8F0);
    final textPrimary = isDark ? AppColors.textPrimaryDark : AppColors.deepNavy;
    final textSecondary = isDark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;
    final surfaceBg = isDark ? AppColors.surfaceDark : const Color(0xFFF8FAFC);

    final dateFormat = DateFormat('MMM d, yyyy • hh:mm a');

    return GlassScaffold(
      title: widget.isEditing ? 'Edit Client Record' : 'Add New Client',
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Form(
                key: _formKey,
                autovalidateMode: _hasSubmittedOnce
                    ? AutovalidateMode.onUserInteraction
                    : AutovalidateMode.disabled,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_submitError != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.redTint,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppColors.alertRed.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.warning_amber_rounded,
                              color: AppColors.alertRed,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _submitError!,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.alertRed,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // Section 1: Organization & Contact
                    _buildSectionCard(
                      title: 'Organization & Contact Details',
                      icon: Icons.business_rounded,
                      cardBg: cardBg,
                      borderColor: borderColor,
                      textPrimary: textPrimary,
                      children: [
                        _buildInputField(
                          controller: _companyController,
                          label: 'Company Name *',
                          hint: 'e.g. Al-Noor Rice Exporters (2–50 chars)',
                          icon: Icons.apartment_outlined,
                          validator: ClientValidators.validateCompanyName,
                          maxLength: 50,
                          surfaceBg: surfaceBg,
                          borderColor: borderColor,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                        ),
                        const SizedBox(height: 12),
                        _buildInputField(
                          controller: _contactController,
                          label: 'Contact Person *',
                          hint: 'e.g. Muhammad Usman (2–50 chars)',
                          icon: Icons.person_outline,
                          validator: ClientValidators.validateContactPerson,
                          maxLength: 50,
                          surfaceBg: surfaceBg,
                          borderColor: borderColor,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                        ),
                        const SizedBox(height: 12),
                        _buildInputField(
                          controller: _emailController,
                          label: 'Business Email *',
                          hint: 'e.g. usman@alnoor.pk',
                          icon: Icons.email_outlined,
                          keyboardType: TextInputType.emailAddress,
                          validator: ClientValidators.validateEmail,
                          surfaceBg: surfaceBg,
                          borderColor: borderColor,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                        ),
                        const SizedBox(height: 12),
                        _buildInputField(
                          controller: _phoneController,
                          label: 'Phone Number *',
                          hint: 'e.g. +92 300 1234567 (10–15 digits)',
                          icon: Icons.phone_outlined,
                          keyboardType: TextInputType.phone,
                          validator: ClientValidators.validatePhone,
                          maxLength: 20,
                          surfaceBg: surfaceBg,
                          borderColor: borderColor,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                        ),
                        const SizedBox(height: 12),
                        _buildInputField(
                          controller: _countryController,
                          label: 'Country & City *',
                          hint: 'e.g. Dubai, UAE (2–40 chars)',
                          icon: Icons.location_on_outlined,
                          validator: ClientValidators.validateCountry,
                          maxLength: 40,
                          surfaceBg: surfaceBg,
                          borderColor: borderColor,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Section 2: Trade Classification & Metrics
                    _buildSectionCard(
                      title: 'Trade Classification & Commercial Metrics',
                      icon: Icons.analytics_outlined,
                      cardBg: cardBg,
                      borderColor: borderColor,
                      textPrimary: textPrimary,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<ClientRole>(
                                initialValue: _selectedRole,
                                decoration: _fieldDecoration(
                                  label: 'Partner Role *',
                                  icon: Icons.swap_horiz_rounded,
                                  surfaceBg: surfaceBg,
                                  borderColor: borderColor,
                                  textSecondary: textSecondary,
                                ),
                                dropdownColor: cardBg,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: textPrimary,
                                ),
                                items: ClientRole.values
                                    .map(
                                      (role) => DropdownMenuItem(
                                        value: role,
                                        child: Text(role.label),
                                      ),
                                    )
                                    .toList(),
                                onChanged: _isSaving
                                    ? null
                                    : (val) {
                                        if (val != null) {
                                          setState(() => _selectedRole = val);
                                        }
                                      },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: DropdownButtonFormField<ClientStatus>(
                                initialValue: _selectedStatus,
                                decoration: _fieldDecoration(
                                  label: 'Account Status *',
                                  icon: Icons.flag_outlined,
                                  surfaceBg: surfaceBg,
                                  borderColor: borderColor,
                                  textSecondary: textSecondary,
                                ),
                                dropdownColor: cardBg,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: textPrimary,
                                ),
                                items: ClientStatus.values
                                    .map(
                                      (status) => DropdownMenuItem(
                                        value: status,
                                        child: Text(status.label),
                                      ),
                                    )
                                    .toList(),
                                onChanged: _isSaving
                                    ? null
                                    : (val) {
                                        if (val != null) {
                                          setState(() => _selectedStatus = val);
                                        }
                                      },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _buildInputField(
                          controller: _tradeVolumeController,
                          label: 'Annual Trade Volume (USD) *',
                          hint: 'e.g. 250000 (> 0 up to 100,000,000)',
                          icon: Icons.attach_money_rounded,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9.]'),
                            ),
                          ],
                          validator: ClientValidators.validateTradeVolume,
                          surfaceBg: surfaceBg,
                          borderColor: borderColor,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _buildInputField(
                                controller: _totalDealsController,
                                label: 'Total Deals *',
                                hint: '1 – 10,000',
                                icon: Icons.handshake_outlined,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                validator: ClientValidators.validateTotalDeals,
                                surfaceBg: surfaceBg,
                                borderColor: borderColor,
                                textPrimary: textPrimary,
                                textSecondary: textSecondary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _buildInputField(
                                controller: _ratingController,
                                label: 'Rating (1.0–5.0) *',
                                hint: 'e.g. 4.8',
                                icon: Icons.star_outline_rounded,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                    RegExp(r'[0-9.]'),
                                  ),
                                ],
                                validator: ClientValidators.validateRating,
                                surfaceBg: surfaceBg,
                                borderColor: borderColor,
                                textPrimary: textPrimary,
                                textSecondary: textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _buildInputField(
                          controller: _paymentTermsController,
                          label: 'Payment Terms *',
                          hint: 'e.g. LC at sight / 30 days',
                          icon: Icons.receipt_long_outlined,
                          validator: ClientValidators.validatePaymentTerms,
                          maxLength: 40,
                          surfaceBg: surfaceBg,
                          borderColor: borderColor,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                        ),
                        const SizedBox(height: 10),
                        Material(
                          color: surfaceBg,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(color: borderColor),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: SwitchListTile(
                            value: _isVerified,
                            activeThumbColor: AppColors.tradeTeal,
                            title: Text(
                              'KYC Verified Trade Partner',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                              ),
                            ),
                            subtitle: Text(
                              'Marks this partner as compliance-verified (boolean field)',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: textSecondary,
                              ),
                            ),
                            onChanged: _isSaving
                                ? null
                                : (val) => setState(() => _isVerified = val),
                          ),
                        ),
                      ],
                    ),

                    // Timestamps metadata preview when editing
                    if (widget.isEditing &&
                        (widget.existingClient?.createdAt != null ||
                            widget.existingClient?.updatedAt != null)) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (widget.existingClient?.createdAt != null)
                              Text(
                                'Created: ${dateFormat.format(widget.existingClient!.createdAt!.toLocal())}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: textSecondary,
                                ),
                              ),
                            if (widget.existingClient?.updatedAt != null)
                              Text(
                                'Last Updated: ${dateFormat.format(widget.existingClient!.updatedAt!.toLocal())}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: textSecondary,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 20),

                    // Save / Update button with loading state & disabled protection
                    SizedBox(
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: _isSaving ? null : _handleSubmit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.tradeTeal,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: AppColors.tradeTeal
                              .withValues(alpha: 0.55),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: _isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              )
                            : Icon(
                                widget.isEditing
                                    ? Icons.save_as_rounded
                                    : Icons.cloud_upload_outlined,
                                size: 20,
                              ),
                        label: Text(
                          _isSaving
                              ? (widget.isEditing
                                    ? 'Updating Record...'
                                    : 'Saving to Firestore...')
                              : (widget.isEditing
                                    ? 'Update Client Record'
                                    : 'Save Client to Firestore'),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: AppColors.tradeTeal),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required String? Function(String?) validator,
    required Color surfaceBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
    int? maxLength,
  }) {
    return TextFormField(
      controller: controller,
      enabled: !_isSaving,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      maxLength: maxLength,
      validator: validator,
      style: TextStyle(fontSize: 14, color: textPrimary),
      decoration: _fieldDecoration(
        label: label,
        hint: hint,
        icon: icon,
        surfaceBg: surfaceBg,
        borderColor: borderColor,
        textSecondary: textSecondary,
      ),
    );
  }

  InputDecoration _fieldDecoration({
    required String label,
    String? hint,
    required IconData icon,
    required Color surfaceBg,
    required Color borderColor,
    required Color textSecondary,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      counterText: '',
      prefixIcon: Icon(icon, size: 19, color: textSecondary),
      filled: true,
      fillColor: surfaceBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.tradeTeal, width: 1.6),
      ),
    );
  }
}
