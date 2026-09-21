import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../l10n/l10n.dart';
import '../state/fit_state.dart';
import '../theme/app_theme.dart';
import 'app_shell.dart';

class GymManeApp extends StatefulWidget {
  const GymManeApp({super.key});

  @override
  State<GymManeApp> createState() => _GymManeAppState();
}

class _GymManeAppState extends State<GymManeApp> {
  // MaterialApp only cares about theme and locale; every other fit change
  // (timers, sets, scroll state) is handled below it by AppShell.
  ThemeMode _mode = fit.themeMode;
  Locale _locale = fit.locale;

  @override
  void initState() {
    super.initState();
    fit.addListener(_onFit);
  }

  @override
  void dispose() {
    fit.removeListener(_onFit);
    super.dispose();
  }

  void _onFit() {
    if (fit.themeMode == _mode && fit.locale == _locale) return;
    setState(() {
      _mode = fit.themeMode;
      _locale = fit.locale;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GymMane',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: _mode,
      locale: _locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const AppShell(),
    );
  }
}
