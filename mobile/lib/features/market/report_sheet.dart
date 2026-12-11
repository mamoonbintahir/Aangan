import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/form_widgets.dart';
import '../../core/widgets/state_views.dart';
import '../../data/providers.dart';

const reportReasons = [
  'scam',
  'prohibited_species',
  'welfare',
  'wrong_info',
  'offensive',
  'other',
];

Future<void> showReportSheet(BuildContext context, WidgetRef ref, {String? listingId, String? postId}) async {
  assert(listingId != null || postId != null);
  final sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _ReportSheet(listingId: listingId, postId: postId),
  );
  if (sent == true && context.mounted) showSnack(context, context.tr('report_sent'));
}

class _ReportSheet extends ConsumerStatefulWidget {
  const _ReportSheet({this.listingId, this.postId});
  final String? listingId;
  final String? postId;

  @override
  ConsumerState<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<_ReportSheet> {
  String? _reason;
  final _details = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_reason == null) return;
    setState(() => _sending = true);
    try {
      if (widget.postId != null) {
        await ref.read(feedRepositoryProvider).reportPost(widget.postId!, _reason!);
      } else {
        await ref.read(listingRepositoryProvider).report(
              listingId: widget.listingId!,
              reason: _reason!,
              details: _details.text.trim().isEmpty ? null : _details.text.trim(),
            );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() => _sending = false);
        showSnack(context, context.tr('error_message'), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.tr(widget.postId != null ? 'report_post' : 'report_listing'), style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(context.tr('report_sub'), style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: AppSpace.lg),
            for (final r in reportReasons) ...[
              SelectTile(
                title: context.tr('reason_$r'),
                selected: _reason == r,
                compact: true,
                onTap: () => setState(() => _reason = r),
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 8),
            if (widget.postId == null)
              AppTextField(
              label: context.tr('details_optional'),
              controller: _details,
              maxLines: 3,
              maxLength: 500,
            ),
            const SizedBox(height: AppSpace.md),
            AppButton(
              label: context.tr('submit_report'),
              loading: _sending,
              onPressed: _reason == null ? null : _send,
            ),
          ],
        ),
      ),
    );
  }
}
