import 'dart:async';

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
import '../../core/widgets/app_card.dart';
import '../../core/widgets/state_views.dart';
import '../../data/providers.dart';
import '../../data/repositories/repositories.dart';
import 'session_controller.dart';

class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({super.key, required this.phone});

  final String? phone;

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  static const _cooldownSeconds = 60;
  final _code = TextEditingController();
  Timer? _timer;
  int _secondsLeft = _cooldownSeconds;
  bool _verifying = false;
  bool _resending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.phone == null) {
      // Lost state (e.g. app restarted) — go back to phone entry.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go(Routes.login);
      });
    }
    _startCooldown();
  }

  void _startCooldown() {
    _timer?.cancel();
    _secondsLeft = _cooldownSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_secondsLeft <= 1) t.cancel();
      if (mounted) setState(() => _secondsLeft = (_secondsLeft - 1).clamp(0, _cooldownSeconds));
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final invalid = Validators.otp(_code.text);
    if (invalid != null) {
      setState(() => _error = context.tr(invalid));
      return;
    }
    setState(() {
      _verifying = true;
      _error = null;
    });
    try {
      final user = await ref.read(authRepositoryProvider).verifyOtp(
            verificationId: '',
            code: _code.text.trim(),
          );
      await ref.read(sessionProvider.notifier).signIn(user);
      // Router redirect moves on to profile setup.
    } on AppException catch (e) {
      if (mounted) setState(() => _error = context.trError(e));
    } catch (_) {
      if (mounted) setState(() => _error = context.tr('error_message'));
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _resend() async {
    setState(() => _resending = true);
    try {
      await ref.read(authRepositoryProvider).sendOtp(
            widget.phone!,
            resend: true,
            onAutoVerified: (user) => ref.read(sessionProvider.notifier).signIn(user),
          );
      if (!mounted) return;
      showSnack(context, context.tr('code_resent'));
      setState(_startCooldown);
    } catch (_) {
      if (mounted) showSnack(context, context.tr('err_otp_send'), error: true);
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = widget.phone == null ? '' : PkPhone.display(widget.phone!);
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpace.xl),
          children: [
            Text(context.tr('otp_title'), style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: AppSpace.sm),
            Text(context.trf('otp_subtitle', {'phone': '\u2066$phone\u2069'}),
                style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: AppSpace.xl),
            TextField(
              controller: _code,
              autofocus: true,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              textDirection: TextDirection.ltr,
              maxLength: 6,
              style: const TextStyle(fontSize: 28, letterSpacing: 12, fontWeight: FontWeight.w700),
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (v) {
                if (v.length == 6 && !_verifying) _verify();
              },
              decoration: InputDecoration(
                counterText: '',
                hintText: '••••••',
                errorText: _error,
              ),
            ),
            if (AppConfig.useMocks || AppConfig.useDevAuth) ...[
              const SizedBox(height: AppSpace.md),
              NoticeBanner(text: context.trf('demo_otp', {'code': AppConfig.mockOtp})),
            ],
            const SizedBox(height: AppSpace.xl),
            AppButton(label: context.tr('verify'), loading: _verifying, onPressed: _verify),
            const SizedBox(height: AppSpace.md),
            Center(
              child: _secondsLeft > 0
                  ? Text(context.trf('resend_in', {'s': '$_secondsLeft'}),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textMuted))
                  : AppButton(
                      label: context.tr('resend_code'),
                      variant: AppButtonVariant.text,
                      loading: _resending,
                      expanded: false,
                      onPressed: _resend,
                    ),
            ),
            TextButton(
              onPressed: () => context.pop(),
              child: Text(context.tr('change_number')),
            ),
          ],
        ),
      ),
    );
  }
}
