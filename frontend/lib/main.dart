import 'package:flutter/material.dart';

import 'app_localization.dart';
import 'screens/activity_list_screen.dart';
import 'screens/activity_management_screen.dart';
import 'screens/create_activity_screen.dart';
import 'screens/login_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/register_screen.dart';
import 'screens/user_public_screen.dart';
import 'session_controller.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FollowFunApp());
}

class FollowFunApp extends StatefulWidget {
  const FollowFunApp({super.key});

  @override
  State<FollowFunApp> createState() => _FollowFunAppState();
}

class _FollowFunAppState extends State<FollowFunApp> {
  final SessionController _sessionController = SessionController();
  final AppLocalization _localization = AppLocalization();

  @override
  void initState() {
    super.initState();
    _sessionController.bootstrap();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[
        _sessionController,
        _localization,
      ]),
      builder: (BuildContext context, Widget? child) {
        return MaterialApp(
          title: _localization.tr('appName'),
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          home: _buildInitialPage(),
          routes: <String, WidgetBuilder>{
            '/login': (_) => LoginScreen(
              sessionController: _sessionController,
              localization: _localization,
            ),
            '/register': (_) => RegisterScreen(
              localization: _localization,
              onLanguageSelected: _localization.setLanguage,
            ),
            '/activities': (_) =>
                ActivityListScreen(
                  sessionController: _sessionController,
                  localization: _localization,
                ),
            '/create': (_) =>
                CreateActivityScreen(
                  sessionController: _sessionController,
                ),
            '/manage': (_) =>
                ActivityManagementScreen(
                  sessionController: _sessionController,
                ),
            '/profile': (_) =>
                ProfileScreen(
                  sessionController: _sessionController,
                  localization: _localization,
                ),
          },
          onGenerateRoute: (RouteSettings settings) {
            if (settings.name == '/user-public') {
              final Map<String, dynamic> args =
                  settings.arguments as Map<String, dynamic>;
              return MaterialPageRoute<void>(
                builder: (_) => UserPublicScreen(
                  userId: args['userId'] as int,
                  userName: args['userName'] as String?,
                  sessionController: _sessionController,
                  localization: _localization,
                ),
              );
            }
            return null;
          },
        );
      },
    );
  }

  Widget _buildInitialPage() {
    if (_sessionController.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_sessionController.isLoggedIn) {
      return ActivityListScreen(
        sessionController: _sessionController,
        localization: _localization,
      );
    }
    return LoginScreen(
      sessionController: _sessionController,
      localization: _localization,
    );
  }
}
