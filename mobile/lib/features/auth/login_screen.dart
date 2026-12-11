import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/app_config.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/form_widgets.dart';
import '../../core/widgets/state_views.dart';
import '../../data/providers.dart';
import '../../data/repositories/repositories.dart';
import 'session_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _phone = TextEditingController();
  bool _loading = false;
  bool _googleLoading = false;

  Future<void> _google() async {
    setState(() => _googleLoading = true);
    try {
      final user = await ref.read(authRepositoryProvider).signInWithGoogle();
      await ref.read(sessionProvider.notifier).signIn(user);
    } catch (e) {
      if (!mounted) return;
      final cancelled = e is AppException && e.code == 'sign_in_cancelled';
      if (!cancelled) showSnack(context, context.trError(e), error: true);
    } finally {
      if (mounted) setState(() => _googleLoading = false);
    }
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final phone = PkPhone.normalize(_phone.text)!;
    setState(() => _loading = true);
    try {
      await ref.read(authRepositoryProvider).sendOtp(
            phone,
            onAutoVerified: (user) => ref.read(sessionProvider.notifier).signIn(user),
          );
      if (!mounted) return;
      context.push(Routes.otp, extra: phone);
    } catch (e) {
      if (mounted) showSnack(context, context.trError(e) == context.tr('error_message') ? context.tr('err_otp_send') : context.trError(e), error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(AppSpace.xl),
            children: [
              Text(context.tr('signin_title'),
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: AppSpace.sm),
              Text(context.tr('signin_subtitle'),
                  style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: AppSpace.xl),
              // Google sign-in is free (no SMS charges) and works on every Android phone.
              OutlinedButton.icon(
                key: const Key('google_sign_in'),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                onPressed: _googleLoading ? null : _google,
                icon: _googleLoading
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('G', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF4285F4))),
                label: Text(context.tr('continue_google'), style: const TextStyle(fontSize: 16)),
              ),
              if (!AppConfig.useFirebase) ...[
              const SizedBox(height: AppSpace.xl),
              Row(
                children: [
                  const Expanded(child: Divider()),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(context.tr('or_phone_demo'), style: Theme.of(context).textTheme.bodySmall),
                  ),
                  const Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: AppSpace.lg),
              AppTextField(
                label: context.tr('phone_number'),
                controller: _phone,
                hint: '03XX XXXXXXX',
                keyboardType: TextInputType.phone,
                // Phone numbers stay left-to-right even in Urdu.
                textDirection: TextDirection.ltr,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
                  LengthLimitingTextInputFormatter(16),
                ],
                validatorKey: Validators.phone,
                textInputAction: TextInputAction.done,
              ),
              const SizedBox(height: AppSpace.xl),
              AppButton(
                label: context.tr('send_code'),
                loading: _loading,
                onPressed: _submit,
              ),
              ],
              const SizedBox(height: AppSpace.lg),
              Text(context.tr('login_terms'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
