import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:ecom/route_generator.dart';
import 'package:ecom/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:ecom/Services/Providers/auth.provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.white,
      statusBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(ChangeNotifierProvider(
    create: (_) => AuthProvider()..getAuthToken(),
    child: const MainApp(),
  ));
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BuyTogether',
      debugShowCheckedModeBanner: false,
      onGenerateRoute: AppRouter.generateRoute,
      initialRoute: '/',
      theme: AppTheme.appTHeme,
    );
  }
}
