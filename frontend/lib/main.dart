import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:provider/provider.dart';

import 'package:ecom/app_colors.dart';
import 'package:ecom/app_theme.dart';
import 'package:ecom/route_generator.dart';
import 'package:ecom/Services/Providers/auth.provider.dart';
import 'package:ecom/core/deep_links/slot_deep_link.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final appLinks = AppLinks();
  final initialLink = await appLinks.getInitialLink();
  final authProvider = AuthProvider();
  await authProvider.getAuthToken();
  final storedToken =
      await const FlutterSecureStorage().read(key: 'accessToken');

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: AppColors.ivory,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: AppColors.surface,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  runApp(
    ChangeNotifierProvider(
      create: (_) => AuthProvider(authToken: storedToken),
      child: MainApp(
        initialRoute: storedToken != null ? '/home' : '/onboarding',
      ),
    ),
  );
  runApp(ChangeNotifierProvider.value(
    value: authProvider,
    child: MainApp(
      appLinks: appLinks,
      authProvider: authProvider,
      initialLink: initialLink,
    ),
  ));
}

class MainApp extends StatefulWidget {
  const MainApp({
    super.key,
    required this.appLinks,
    required this.authProvider,
    this.initialLink,
  });

  final AppLinks appLinks;
  final AuthProvider authProvider;
  final Uri? initialLink;

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  StreamSubscription<Uri>? _linkSubscription;
  String? _lastHandledLink;

  @override
  void initState() {
    super.initState();
    _linkSubscription = widget.appLinks.uriLinkStream.listen(_openLinkedSlot);
    final initialLink = widget.initialLink;
    if (initialLink != null) _openLinkedSlot(initialLink);
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    super.dispose();
  }

  void _openLinkedSlot(Uri uri) {
    if (_lastHandledLink == uri.toString()) return;
    final slotId = slotIdFromDeepLink(uri);
    if (slotId == null) return;
    _lastHandledLink = uri.toString();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final navigator = _navigatorKey.currentState;
      if (navigator == null) return;
      if (widget.authProvider.authToken == null) {
        navigator.pushNamedAndRemoveUntil(
          '/login',
          (_) => false,
          arguments: slotId,
        );
        return;
      }
      navigator.pushNamedAndRemoveUntil('/home', (_) => false);
      navigator.pushNamed('/slots/detail', arguments: slotId);
    });
  }
}

class MainApp extends StatelessWidget {
  const MainApp({super.key, this.initialRoute = '/onboarding'});

  final String initialRoute;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BuyTogether',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigatorKey,
      onGenerateRoute: AppRouter.generateRoute,
      initialRoute: widget.authProvider.authToken == null ? '/' : '/home',
      initialRoute: initialRoute,
      theme: AppTheme.appTHeme,
      darkTheme: AppTheme.appTHeme,
      themeMode: ThemeMode.light,
    );
  }
}
