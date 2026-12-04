import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/manager/theme_manager.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/tv/screens/connect_screen.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class TvApp extends ConsumerWidget {
  const TvApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(
      appSettingProvider.select((state) => state.locale),
    );
    final themeMode = ref.watch(
      themeSettingProvider.select((state) => state.themeMode),
    );
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      navigatorKey: globalState.navigatorKey,
      onNavigationNotification: (_) => true,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        AppUiLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      builder: (context, child) {
        return KeyboardInsetHold(child: child!);
      },
      scrollBehavior: const BaseScrollBehavior(),
      title: appDisplayName,
      locale: getLocaleForString(locale),
      supportedLocales: AppLocalizations.delegate.supportedLocales,
      themeMode: themeMode,
      theme: watchAppTheme(ref, Brightness.light),
      darkTheme: watchAppTheme(ref, Brightness.dark),
      themeAnimationStyle: AnimationStyle.noAnimation,
      home: const ConnectScreen(),
    );
  }
}
