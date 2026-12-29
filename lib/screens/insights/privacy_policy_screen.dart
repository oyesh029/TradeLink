import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_config.dart';
import '../../core/security/security_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glass/glass.dart';

/// One section of the privacy policy.
class PolicySection {
  const PolicySection({
    required this.icon,
    required this.title,
    this.body,
    this.bullets = const [],
    this.rows = const [],
    this.footnote,
  });

  final IconData icon;
  final String title;
  final String? body;
  final List<String> bullets;

  /// Two-column facts, e.g. ('Sign-in', 'Firebase Authentication').
  final List<(String, String)> rows;
  final String? footnote;
}

/// In-app privacy policy. Mirrors PRIVACY.md, the copy published for the stores:
/// change both together.
///
/// It needs no sign-in, so it can be opened from onboarding, the sign-in and
/// registration screens and Settings.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  static const lastUpdated = '19 December 2026';

  /// Pushes the policy on top of the current route.
  static Future<void> open(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const PrivacyPolicyScreen()),
      );

  static const sections = <PolicySection>[
    PolicySection(
      icon: Icons.inventory_2_outlined,
      title: 'What we collect',
      bullets: [
        'Account details you enter: name, e-mail, phone number, company and role.',
        'Trade records you create: clients, suppliers, RFQs, quotations, negotiation messages, orders, '
            'shipments, documents, invoices, ledger entries, disputes, compliance screenings, letters of '
            'credit, inspections and tasks.',
        'Files you choose to upload as trade documents (PDF, images, Word, Excel).',
        'An activity log of the changes you make (what changed and when), kept as an audit trail.',
      ],
      footnote: 'We do not collect your location, contacts, advertising identifiers or analytics data.',
    ),
    PolicySection(
      icon: Icons.cloud_outlined,
      title: 'Where it is stored',
      rows: [
        ('Sign-in', 'Google Firebase Authentication'),
        ('Trade records', 'Google Cloud Firestore, under your user ID'),
        ('Files and activity log', 'Supabase (Postgres and Storage)'),
        ('Theme and offline cache', 'Your device'),
      ],
      footnote: 'All traffic is encrypted with HTTPS/TLS. Files open through private links that expire '
          'after 10 minutes.',
    ),
    PolicySection(
      icon: Icons.tune_rounded,
      title: 'How we use it',
      body: 'Only to run the app for you: syncing your workspace across your devices, building documents '
          'and reports, and keeping a history of changes. We do not sell data, show ads or profile you.',
    ),
    PolicySection(
      icon: Icons.visibility_outlined,
      title: 'Who can see it',
      body: 'Only you. Firestore security rules and Supabase row-level security limit every record and '
          'file to the signed-in owner. Google Firebase and Supabase host the data for us as service '
          'providers. We share nothing with anyone else unless the law requires it.',
    ),
    PolicySection(
      icon: Icons.fingerprint_rounded,
      title: 'Biometrics',
      body: 'Fingerprint and face unlock are checked by your phone\'s operating system. TradeLink only '
          'learns whether the check passed; it never receives or stores biometric data.',
    ),
    PolicySection(
      icon: Icons.phonelink_lock_outlined,
      title: 'Device permissions',
      rows: [
        ('Internet and network state', 'Sync your workspace and check that you are online'),
        ('Biometrics', 'Optional fingerprint or face unlock'),
      ],
      footnote: 'Files are chosen with the system file picker, so TradeLink never reads your storage.',
    ),
    PolicySection(
      icon: Icons.delete_sweep_outlined,
      title: 'Keeping and deleting data',
      body: 'Your data is kept while your account exists. Settings → Cloud & data → Delete account '
          'permanently removes your account, every cloud record, uploaded files and the activity log. '
          'You can also clear your workspace and keep the account.',
    ),
    PolicySection(
      icon: Icons.verified_user_outlined,
      title: 'Your rights',
      body: 'You can see and correct your details at any time in the app, and delete everything as '
          'described above. For any other request about your data, use the contact below.',
    ),
    PolicySection(
      icon: Icons.badge_outlined,
      title: 'Children',
      body: 'TradeLink is a business tool for users aged 18 and over. It is not directed at children.',
    ),
    PolicySection(
      icon: Icons.update_rounded,
      title: 'Changes to this policy',
      body: 'When the way the app uses data changes, we update this page and the date at the top.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final hasEmail = AppConfig.supportEmail.isNotEmpty;
    final hasUrl = AppConfig.privacyPolicyUrl.isNotEmpty;
    return GlassScaffold(
      title: 'Privacy policy',
      body: ListView(
        padding: Glass.pagePadding,
        children: [
          const _PolicyHeader(),
          const SizedBox(height: Glass.gap),
          for (var i = 0; i < sections.length; i++)
            _SectionCard(section: sections[i], initiallyExpanded: i == 0),
          const SizedBox(height: 4),
          GlassCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Contact', style: _titleStyle(context)),
                const SizedBox(height: 6),
                Text(
                  hasEmail
                      ? 'Questions about privacy? Write to ${AppConfig.supportEmail}.'
                      : 'Questions about privacy? Use the support address on the app\'s store listing.',
                  style: _bodyStyle(context),
                ),
                if (hasEmail || hasUrl) const SizedBox(height: 14),
                if (hasEmail)
                  GlassButton(
                    label: 'E-mail support',
                    icon: Icons.mail_outline_rounded,
                    secondary: true,
                    onPressed: () => _launch(context, Uri(scheme: 'mailto', path: AppConfig.supportEmail)),
                  ),
                if (hasEmail && hasUrl) const SizedBox(height: 10),
                if (hasUrl)
                  GlassButton(
                    label: 'Read the policy online',
                    icon: Icons.open_in_new_rounded,
                    secondary: true,
                    onPressed: () => _launch(context, Uri.parse(AppConfig.privacyPolicyUrl)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static Future<void> _launch(BuildContext context, Uri uri) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (!SecurityService.isSafeHttpsUrl(uri.toString())) {
      messenger?.showSnackBar(const SnackBar(content: Text('Blocked unsafe non-HTTPS link.')));
      return;
    }
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) => false);
    if (!opened) {
      messenger?.showSnackBar(const SnackBar(content: Text('Could not open the link on this device.')));
    }
  }

  static TextStyle _titleStyle(BuildContext context) =>
      TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Glass.text(context));

  static TextStyle _bodyStyle(BuildContext context) =>
      TextStyle(fontSize: 13.5, height: 1.5, color: Glass.muted(context));
}

class _PolicyHeader extends StatelessWidget {
  const _PolicyHeader();

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: AppColors.tradeTeal.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.shield_outlined, color: AppColors.tradeTeal),
          ),
          const SizedBox(height: 14),
          Text(
            'Your trade data stays yours',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: Glass.text(context)),
          ),
          const SizedBox(height: 6),
          Text(
            'What TradeLink stores, where it lives and how to delete it.',
            style: PrivacyPolicyScreen._bodyStyle(context),
          ),
          const SizedBox(height: 14),
          const Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Chip(icon: Icons.block_rounded, label: 'No ads'),
              _Chip(icon: Icons.visibility_off_outlined, label: 'No trackers'),
              _Chip(icon: Icons.delete_outline_rounded, label: 'Delete anytime'),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Last updated ${PrivacyPolicyScreen.lastUpdated}',
            style: TextStyle(fontSize: 12, color: Glass.muted(context)),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: Glass.fillStrong(context),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Glass.stroke(context)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppColors.tradeTeal),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Glass.text(context))),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.section, required this.initiallyExpanded});

  final PolicySection section;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final body = PrivacyPolicyScreen._bodyStyle(context);
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          tilePadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          shape: const Border(),
          collapsedShape: const Border(),
          iconColor: Glass.muted(context),
          collapsedIconColor: Glass.muted(context),
          leading: Icon(section.icon, color: AppColors.tradeTeal, size: 22),
          title: Text(section.title, style: PrivacyPolicyScreen._titleStyle(context)),
          children: [
            if (section.body != null) Text(section.body!, style: body),
            for (final bullet in section.bullets)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 8, right: 10),
                      child: Container(
                        width: 5,
                        height: 5,
                        decoration: const BoxDecoration(color: AppColors.tradeTeal, shape: BoxShape.circle),
                      ),
                    ),
                    Expanded(child: Text(bullet, style: body)),
                  ],
                ),
              ),
            for (final (label, value) in section.rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Glass.text(context)),
                    ),
                    const SizedBox(height: 2),
                    Text(value, style: body),
                  ],
                ),
              ),
            if (section.footnote != null) ...[
              const SizedBox(height: 4),
              Text(section.footnote!, style: body.copyWith(fontStyle: FontStyle.italic)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Small, quiet "Privacy policy" link for onboarding and sign-in screens.
class PrivacyPolicyLink extends StatelessWidget {
  const PrivacyPolicyLink({super.key, this.label = 'Privacy policy'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TextButton.icon(
        onPressed: () => PrivacyPolicyScreen.open(context),
        icon: Icon(Icons.privacy_tip_outlined, size: 16, color: Glass.muted(context)),
        label: Text(label, style: TextStyle(fontSize: 12.5, color: Glass.muted(context))),
      ),
    );
  }
}
