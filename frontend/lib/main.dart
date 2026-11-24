import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:provider/provider.dart';

import 'package:ecom/app_colors.dart';
import 'package:ecom/app_theme.dart';
import 'package:ecom/route_generator.dart';
import 'package:ecom/Services/Providers/auth.provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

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
}

class MainApp extends StatelessWidget {
  const MainApp({super.key, this.initialRoute = '/onboarding'});

  final String initialRoute;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BuyTogether',
      debugShowCheckedModeBanner: false,
      onGenerateRoute: AppRouter.generateRoute,
      initialRoute: initialRoute,
      theme: AppTheme.appTHeme,
      darkTheme: AppTheme.appTHeme,
      themeMode: ThemeMode.light,
    );
  }
}
