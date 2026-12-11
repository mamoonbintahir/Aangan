import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/state_views.dart';
import '../../data/providers.dart';
import 'ai_providers.dart';

/// Conversation history. New chats start from here or from Home.
class AiHomeScreen extends ConsumerWidget {
  const AiHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(conversationsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('ai_history'))),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: AppButton(
                  label: context.tr('new_chat'),
                  onPressed: () => context.push(Routes.newChat()),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.tonal(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                onPressed: () => context.push(Routes.newChat(voice: true)),
                child: Text(context.tr('speak')),
              ),
            ],
          ),
        ),
      ),
      body: async.when(
        loading: () => const LoadingView(),
        error: (_, __) => ErrorView(onRetry: () => ref.invalidate(conversationsProvider)),
        data: (list) {
          if (list.isEmpty) {
            return EmptyView(title: context.tr('no_chats'), message: context.tr('no_chats_sub'));
          }
          return ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: list.length,
            separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
            itemBuilder: (_, i) {
              final c = list[i];
              return Dismissible(
                key: ValueKey(c.id),
                direction: DismissDirection.endToStart,
                background: Container(
                  color: AppColors.error,
                  alignment: AlignmentDirectional.centerEnd,
                  padding: const EdgeInsetsDirectional.only(end: 24),
                  child: Text(context.tr('delete'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                ),
                confirmDismiss: (_) => showConfirmDialog(context,
                    title: context.tr('delete_chat'),
                    message: context.tr('delete_chat_msg'),
                    confirmLabel: context.tr('delete'),
                    destructive: true),
                onDismissed: (_) async {
                  await ref.read(aiRepositoryProvider).delete(c.id);
                  ref.invalidate(conversationsProvider);
                },
                child: ListTile(
                  title: Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(c.preview, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: Text(Fmt.relative(c.updatedAt), style: Theme.of(context).textTheme.bodySmall),
                  onTap: () => context.push(Routes.chat(c.id)),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
