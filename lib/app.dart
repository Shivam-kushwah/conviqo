import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'core/config/app_config.dart';
import 'core/db/local_store.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'features/auth/state/auth_provider.dart';
import 'features/call/presentation/minimized_call_overlay.dart';
import 'features/call/state/call_provider.dart';
import 'features/conversations/state/conversations_provider.dart';
import 'features/notifications/fcm_service.dart';
import 'realtime/realtime_client.dart';

class ConviqoApp extends StatefulWidget {
  const ConviqoApp({super.key});

  @override
  State<ConviqoApp> createState() => _ConviqoAppState();
}

class _ConviqoAppState extends State<ConviqoApp> with WidgetsBindingObserver {
  late final GoRouter _router;
  late final AuthProvider _auth;
  late final CallProvider _call;

  bool _fcmStarted = false;
  bool _onCallScreen = false;

  @override
  void initState() {
    super.initState();
    _auth = context.read<AuthProvider>();
    _call = context.read<CallProvider>();
    _router = AppRouter.create(_auth);
    context.read<FcmService>().onOpenConversation = _openChatFromNotification;
    _auth.addListener(_syncSession);
    _call.addListener(_syncCall);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _auth.bootstrap());
  }

  void _openChatFromNotification(int conversationId) {
    final target = '/chat/$conversationId';
    final current = _router.routerDelegate.currentConfiguration.uri.toString();
    if (current == target) return;
    _router.go('/chats');
    _router.push(target);
  }

  void _syncCall() {
    final shouldShow = _call.isActive && !_call.minimized;
    if (shouldShow && !_onCallScreen) {
      _onCallScreen = true;
      _router.push('/call');
    } else if (!shouldShow && _onCallScreen) {
      _onCallScreen = false;
      if (_router.canPop()) _router.pop();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_auth.isAuthenticated) return;
    final realtime = context.read<RealtimeClient>();
    if (state == AppLifecycleState.resumed) {
      realtime.connect();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      if (!_call.isActive) realtime.disconnect();
    }
  }

  void _syncSession() {
    final realtime = context.read<RealtimeClient>();
    final conversations = context.read<ConversationsProvider>();
    final fcm = context.read<FcmService>();
    if (_auth.isAuthenticated) {
      conversations.setCurrentUser(_auth.user?.id);
      realtime.connect();
      if (!_fcmStarted) {
        _fcmStarted = true;
        fcm.start();
      }
    } else {
      conversations.setCurrentUser(null);
      realtime.disconnect();
      if (_fcmStarted) {
        _fcmStarted = false;
        fcm.stop();
        context.read<LocalStore>().clearAll();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _auth.removeListener(_syncSession);
    _call.removeListener(_syncCall);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = context.watch<ThemeController>().mode;

    final platformBrightness =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
    AppColors.brightness = switch (themeMode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system => platformBrightness,
    };

    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: _router,
      builder: (context, child) {
        AppColors.brightness = Theme.of(context).brightness;
        final content = KeyedSubtree(
          key: ValueKey(AppColors.brightness),
          child: child ?? const SizedBox.shrink(),
        );
        return Stack(
          textDirection: TextDirection.ltr,
          children: [content, const MinimizedCallOverlay()],
        );
      },
    );
  }
}
