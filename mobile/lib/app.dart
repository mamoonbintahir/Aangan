import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/session_controller.dart';

class AanganApp extends ConsumerStatefulWidget {
  const AanganApp({super.key});

  @override
  ConsumerState<AanganApp> createState() => _AanganAppState();
}

class _AanganAppState extends ConsumerState<AanganApp> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(sessionProvider.notifier).bootstrap());
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final lang = ref.watch(sessionProvider.select((s) => s.languageCode));
    return MaterialApp.router(
      title: 'Aangan',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(lang),
      routerConfig: router,
      locale: Locale(lang),
      supportedLocales: const [Locale('en'), Locale('ur')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    );
  }
}
