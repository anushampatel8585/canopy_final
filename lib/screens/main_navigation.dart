import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/habit_repository.dart';
import '../services/notification_service.dart';
import '../services/settings_service.dart';
import 'home_screen.dart';
import 'stats_screen.dart';
import 'streaks_screen.dart';
import 'settings_screen.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});
  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation>
    with WidgetsBindingObserver {
  int _index = 0;
  late DateTime _lastDay;
  Timer? _midnightTimer;

  static const _screens = [
    HomeScreen(),
    StatsScreen(),
    StreaksScreen(),
    SettingsScreen(),
  ];

  static DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  void initState() {
    super.initState();
    _lastDay = _dayOf(DateTime.now());
    WidgetsBinding.instance.addObserver(this);
    _scheduleMidnightRefresh();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _askNotificationsOnce(),
    );
  }

  /// Asks for notification permission the first time the app opens (after the
  /// tutorial). Later, switching a reminder on asks again if still denied.
  Future<void> _askNotificationsOnce() async {
    final settings = SettingsService();
    if (settings.notifPromptShown) return;
    try {
      await settings.setNotifPromptShown(true);
      await NotificationService().requestNotificationPermission();
    } catch (e) {
      debugPrint('Notification prompt skipped: $e');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _midnightTimer?.cancel();
    super.dispose();
  }

  /// Fires just after the next local midnight so an app left open overnight
  /// shows the new date, new "today" progress and fresh streaks.
  void _scheduleMidnightRefresh() {
    _midnightTimer?.cancel();
    final now = DateTime.now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);
    _midnightTimer = Timer(
      nextMidnight.difference(now) + const Duration(seconds: 1),
      () {
        _refresh();
        _scheduleMidnightRefresh();
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
      _scheduleMidnightRefresh(); // timers can be delayed while suspended
    }
  }

  void _refresh() {
    if (!mounted) return;
    final today = _dayOf(DateTime.now());
    final dayChanged = today != _lastDay;
    _lastDay = today;
    context.read<HabitRepository>().refreshForNewDay(
      resyncReminders: dayChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: _index, children: _screens),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart_rounded),
            label: 'Stats',
          ),
          NavigationDestination(
            icon: Icon(Icons.local_fire_department_outlined),
            selectedIcon: Icon(Icons.local_fire_department_rounded),
            label: 'Streaks',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
