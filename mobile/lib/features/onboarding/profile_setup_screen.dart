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
import '../auth/session_controller.dart';
import 'setup_progress.dart';

class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  String? _city;
  bool _cityError = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(sessionProvider).user;
    _name = TextEditingController(text: user?.name ?? '');
    _phone = TextEditingController(text: user == null || user.phone.isEmpty ? '' : PkPhone.display(user.phone));
    _city = user?.city;
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    final validForm = _form.currentState!.validate();
    setState(() => _cityError = _city == null);
    if (!validForm || _city == null) return;
    final user = ref.read(sessionProvider).user;
    if (user == null) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(sessionProvider.notifier)
          .updateUser(user.copyWith(name: _name.text.trim(), city: _city, phone: PkPhone.normalize(_phone.text)));
      if (mounted) context.push(Routes.interests);
    } catch (_) {
      if (mounted) showSnack(context, context.tr('error_message'), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const SetupProgress(step: 1),
      ),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(AppSpace.xl),
            children: [
              Text(context.tr('setup_title'), style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: AppSpace.xl),
              AppTextField(
                label: context.tr('your_name'),
                controller: _name,
                hint: context.tr('name_hint'),
                validatorKey: Validators.name,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: AppSpace.lg),
              // Shown to buyers on your listings (call / WhatsApp).
              AppTextField(
                label: context.tr('contact_phone'),
                controller: _phone,
                hint: '03XX XXXXXXX',
                helper: context.tr('contact_phone_help'),
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
                  LengthLimitingTextInputFormatter(16),
                ],
                validatorKey: Validators.phone,
                textInputAction: TextInputAction.done,
              ),
              const SizedBox(height: AppSpace.lg),
              CityField(
                city: _city,
                errorText: _cityError ? context.tr('v_city') : null,
                onChanged: (c) => setState(() {
                  _city = c;
                  _cityError = false;
                }),
              ),
              const SizedBox(height: AppSpace.xxl),
              AppButton(label: context.tr('continue'), loading: _saving, onPressed: _next),
            ],
          ),
        ),
      ),
    );
  }
}
