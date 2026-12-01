import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/form_widgets.dart';
import '../../core/widgets/state_views.dart';
import '../../data/providers.dart';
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
              Text(context.tr('login_title'),
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: AppSpace.sm),
              Text(context.tr('login_subtitle'),
                  style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: AppSpace.xl),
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
                autofocus: true,
              ),
              const SizedBox(height: AppSpace.xl),
              AppButton(
                label: context.tr('send_code'),
                loading: _loading,
                onPressed: _submit,
              ),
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
