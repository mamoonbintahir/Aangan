import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/app_config.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/state_views.dart';
import '../onboarding/brand_mark.dart';
import '../auth/session_controller.dart';

class PrivacyScreen extends ConsumerStatefulWidget {
  const PrivacyScreen({super.key});

  @override
  ConsumerState<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends ConsumerState<PrivacyScreen> {
  bool _deleting = false;

  Future<void> _deleteAccount() async {
    final ok = await showConfirmDialog(
      context,
      title: context.tr('delete_account'),
      message: context.tr('delete_account_msg'),
      confirmLabel: context.tr('delete_forever'),
      destructive: true,
    );
    if (!ok) return;
    setState(() => _deleting = true);
    try {
      await ref.read(sessionProvider.notifier).deleteAccount();
      // Router redirect returns to the welcome screen.
    } catch (_) {
      if (mounted) {
        setState(() => _deleting = false);
        showSnack(context, context.tr('error_message'), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final points = ['privacy_p1', 'privacy_p2', 'privacy_p3', 'privacy_p4', 'privacy_p5'];
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('privacy'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final p in points)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.check_circle_outline, color: AppColors.forest, size: 20),
                        const SizedBox(width: 10),
                        Expanded(child: Text(context.tr(p))),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Final policy text must be published before release (Phase 8).
          NoticeBanner(text: context.tr('privacy_policy_pending')),
          const SizedBox(height: 32),
          Text(context.tr('danger_zone'), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(context.tr('delete_account_info'), style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.error,
              side: const BorderSide(color: AppColors.error),
            ),
            onPressed: _deleting ? null : _deleteAccount,
            icon: _deleting
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.delete_forever_outlined),
            label: Text(context.tr('delete_account')),
          ),
        ],
      ),
    );
  }
}

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final faqs = [1, 2, 3, 4, 5];
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('help_support'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final n in faqs)
                  ExpansionTile(
                    shape: const Border(),
                    title: Text(context.tr('faq_q$n'), style: const TextStyle(fontWeight: FontWeight.w600)),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: [Text(context.tr('faq_a$n'))],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(context.tr('contact_us'), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          AppButton(
            label: 'WhatsApp',
            icon: Icons.chat_outlined,
            onPressed: () => launchUrl(
              Uri.parse('https://wa.me/${PkPhone.whatsappDigits(AppConfig.supportWhatsApp)}'),
              mode: LaunchMode.externalApplication,
            ),
          ),
          const SizedBox(height: 8),
          AppButton(
            label: AppConfig.supportEmail,
            icon: Icons.email_outlined,
            variant: AppButtonVariant.secondary,
            onPressed: () => launchUrl(Uri(scheme: 'mailto', path: AppConfig.supportEmail)),
          ),
        ],
      ),
    );
  }
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('about'))),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Center(child: BrandMark(size: 80)),
          const SizedBox(height: 12),
          const Center(
            child: Text('Aangan · آنگن', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
          ),
          Center(child: Text(context.tr('tagline'), style: Theme.of(context).textTheme.bodyMedium)),
          Center(
            child: Text('${context.tr('version')} ${AppConfig.appVersion}',
                style: Theme.of(context).textTheme.bodySmall),
          ),
          const SizedBox(height: 24),
          Text(context.tr('about_body'), style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: 16),
          NoticeBanner(text: context.tr('about_disclaimer'), kind: NoticeKind.warning),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () => showLicensePage(
              context: context,
              applicationName: 'Aangan',
              applicationVersion: AppConfig.appVersion,
            ),
            child: Text(context.tr('licenses')),
          ),
        ],
      ),
    );
  }
}
