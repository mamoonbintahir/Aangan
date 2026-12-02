import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/form_widgets.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/app_user.dart';
import '../auth/session_controller.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final AppUser? _user = ref.read(sessionProvider).user;
  late final _name = TextEditingController(text: _user?.name ?? '');
  late final _phone =
      TextEditingController(text: _user == null || _user.phone.isEmpty ? '' : PkPhone.display(_user.phone));
  late String? _city = _user?.city;
  late Interest? _interest = _user?.interest;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final user = _user;
    if (!_form.currentState!.validate() || user == null) return;
    setState(() => _saving = true);
    try {
      await ref.read(sessionProvider.notifier).updateUser(
            user.copyWith(
              name: _name.text.trim(),
              city: _city,
              interest: _interest,
              phone: PkPhone.normalize(_phone.text),
            ),
          );
      if (!mounted) return;
      showSnack(context, context.tr('saved_ok'));
      context.pop();
    } catch (_) {
      if (mounted) showSnack(context, context.tr('error_message'), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('edit_profile'))),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              AppTextField(label: context.tr('your_name'), controller: _name, validatorKey: Validators.name),
              const SizedBox(height: 16),
              AppTextField(
                label: context.tr('contact_phone'),
                controller: _phone,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                validatorKey: Validators.phone,
                helper: context.tr('contact_phone_help'),
              ),
              const SizedBox(height: 16),
              CityField(city: _city, onChanged: (c) => setState(() => _city = c)),
              const SizedBox(height: 16),
              Text(context.tr('interests'), style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final i in Interest.values)
                    ChoiceChip(
                      label: Text(context.tr(i.name)),
                      selected: _interest == i,
                      onSelected: (_) => setState(() => _interest = i),
                    ),
                ],
              ),
              const SizedBox(height: AppSpace.xl),
              AppButton(label: context.tr('save'), loading: _saving, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}
