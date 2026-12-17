import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'package:ecom/app_colors.dart';
import 'package:ecom/app_theme.dart';
import 'package:ecom/route_generator.dart';
import 'package:ecom/Services/Providers/auth.provider.dart';
import 'package:ecom/core/deep_links/slot_deep_link.dart';

int _firstFrameTimestamp = 0;

void _recordFirstFrame() {
  final diff = DateTime.now().millisecondsSinceEpoch - _firstFrameTimestamp;
  debugPrint('TIMING: runApp-to-first-frame-ms=$diff');
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('en_IN', null);

  final appLinks = AppLinks();
  final initialLink = await appLinks.getInitialLink();
  final authProvider = AuthProvider();
  unawaited(authProvider.getAuthToken());

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: AppColors.ivory,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: AppColors.surface,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  runApp(
    ChangeNotifierProvider.value(
      value: authProvider,
      child: MainApp(
        appLinks: appLinks,
        authProvider: authProvider,
        initialLink: initialLink,
      ),
    ),
  );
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
  bool _isFirstFrame = true;
  final _firstFrameObserver = _FirstFrameObserver();
  bool _wasAuthenticated = false;

  @override
  void initState() {
    super.initState();
    _wasAuthenticated = widget.authProvider.authToken != null;
    widget.authProvider.addListener(_handleAuthChange);
    _linkSubscription = widget.appLinks.uriLinkStream.listen(_openLinkedSlot);
    final initialLink = widget.initialLink;
    if (initialLink != null) _openLinkedSlot(initialLink);
    WidgetsBinding.instance.addObserver(_FirstFrameObserver());
  }

  @override
  void dispose() {
    widget.authProvider.removeListener(_handleAuthChange);
    _linkSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(_firstFrameObserver);
    super.dispose();
  }

  void _handleAuthChange() {
    final isAuthenticated = widget.authProvider.authToken != null;
    if (_wasAuthenticated && !isAuthenticated) {
      _navigatorKey.currentState?.pushNamedAndRemoveUntil(
        '/login',
        (_) => false,
      );
    }
    _wasAuthenticated = isAuthenticated;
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
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (navigator.mounted) {
          navigator.pushNamed('/slots/detail', arguments: slotId);
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isFirstFrame) {
      _isFirstFrame = false;
      _firstFrameTimestamp = DateTime.now().millisecondsSinceEpoch;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _recordFirstFrame();
      });
    }
    return MaterialApp(
      title: 'BuyTogether',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigatorKey,
      onGenerateRoute: AppRouter.generateRoute,
      initialRoute: widget.authProvider.authToken == null
          ? '/'
          : widget.authProvider.isAdmin
              ? '/admin'
              : '/home',
      theme: AppTheme.appTHeme,
      darkTheme: AppTheme.appTHeme,
      themeMode: ThemeMode.light,
    );
  }
}

class _FirstFrameObserver extends Object with WidgetsBindingObserver {
  @override
  void didSendFirstFrameFinished() {
    _recordFirstFrame();
    WidgetsBinding.instance.removeObserver(this);
  }
}