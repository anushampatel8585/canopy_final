import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../theme/app_colors.dart';

/// A short, hands-on walkthrough of CANOPY.
///
/// Shown once on first launch (skippable) and replayable from
/// Settings → "How to use CANOPY". Every page has a tiny interactive demo
/// that mirrors the real control, so people learn by tapping. The demos use
/// local state only: nothing here reads or changes real habits, asks for
/// permissions, or touches the network.
class TutorialScreen extends StatefulWidget {
  /// Called when the user finishes or skips the walkthrough.
  final VoidCallback onFinished;

  const TutorialScreen({super.key, required this.onFinished});

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends State<TutorialScreen> {
  static const int _pageCount = 8;
  final PageController _controller = PageController();
  int _page = 0;

  bool get _isLast => _page == _pageCount - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _go(int page) {
    final reduce = MediaQuery.of(context).disableAnimations;
    if (reduce) {
      _controller.jumpToPage(page);
    } else {
      _controller.animateToPage(
        page,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      const _Page(
        title: 'Welcome to CANOPY',
        body:
            'Grow your habits, branch by branch. Here is a one-minute tour — '
            'tap the little demos, nothing you do here changes your real data.',
        demo: _GrowDemo(),
      ),
      const _Page(
        title: 'Add a habit',
        body:
            'On Home, tap the + button. Seven short steps guide you; '
            'tap a step below to see what it is for.',
        demo: _StepsDemo(),
      ),
      const _Page(
        title: 'Log your day',
        body:
            'Tap the circle to mark a habit done, or use + and − for counts '
            'and minutes. It saves instantly.',
        demo: _LogDemo(),
      ),
      const _Page(
        title: 'Build a streak',
        body:
            'Do a habit on every scheduled day and your streak grows. '
            'Try tapping the blocks below — today does not break a streak '
            'until the day is over.',
        demo: _StreakDemo(),
      ),
      const _Page(
        title: 'See the big picture',
        body:
            'The Stats tab shows a calendar for each habit (week, month or '
            'year). Tap a day to fix or add a past log. Future days are '
            'locked.',
        demo: _HeatmapDemo(),
      ),
      const _Page(
        title: 'Gentle reminders',
        body:
            'In Settings you can turn on habit reminders and an evening '
            'nudge for anything unfinished (8:30 PM by default). Android may '
            'deliver them a few minutes late to save battery.',
        demo: _ReminderDemo(),
      ),
      const _Page(
        title: 'Your data stays yours',
        body:
            'No account and no internet. Everything lives on this phone. '
            'Settings → Data & Backup lets you copy a backup, restore one, '
            'or reset.',
        demo: _PrivacyDemo(),
      ),
      const _Page(
        title: 'You are ready',
        body:
            'Start with one small habit. You can replay this tour anytime '
            'from Settings → How to use ${AppConfig.appName}.',
        demo: _ReadyDemo(),
      ),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 12, 0),
                child: _isLast
                    ? const SizedBox(height: 48)
                    : TextButton(
                        key: const Key('tutorial_skip'),
                        onPressed: widget.onFinished,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(64, 48),
                          foregroundColor: AppColors.textSecondary,
                        ),
                        child: const Text('Skip'),
                      ),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (i) => setState(() => _page = i),
                children: pages,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Column(
                children: [
                  Semantics(
                    label: 'Page ${_page + 1} of $_pageCount',
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < _pageCount; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            height: 6,
                            width: i == _page ? 22 : 6,
                            decoration: BoxDecoration(
                              color: i == _page
                                  ? AppColors.aqua
                                  : AppColors.border,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Opacity(
                          opacity: _page == 0 ? 0 : 1,
                          child: OutlinedButton(
                            key: const Key('tutorial_back'),
                            onPressed: _page == 0 ? null : () => _go(_page - 1),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(52),
                              foregroundColor: AppColors.textSecondary,
                              side: const BorderSide(color: AppColors.border),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: const Text('Back'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          key: const Key('tutorial_next'),
                          onPressed: _isLast
                              ? widget.onFinished
                              : () => _go(_page + 1),
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size.fromHeight(52),
                            backgroundColor: AppColors.aqua,
                            foregroundColor: Colors.black,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Text(
                            _isLast ? 'Get started' : 'Next',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One tutorial page: demo on top, short title and text below. Scrolls on
/// small screens or with large system fonts instead of overflowing.
class _Page extends StatelessWidget {
  final String title;
  final String body;
  final Widget demo;

  const _Page({required this.title, required this.body, required this.demo});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.border),
            ),
            child: demo,
          ),
          const SizedBox(height: 24),
          Semantics(
            header: true,
            child: Text(title, style: theme.headlineSmall),
          ),
          const SizedBox(height: 10),
          Text(
            body,
            style: theme.bodyLarge?.copyWith(
              color: AppColors.textSecondary,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

Duration _dur(BuildContext context, int ms) =>
    MediaQuery.of(context).disableAnimations
    ? Duration.zero
    : Duration(milliseconds: ms);

// ---------------------------------------------------------------- demos

/// Page 1: seven little bars "grow" like a canopy.
class _GrowDemo extends StatelessWidget {
  const _GrowDemo();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 120,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (var i = 0; i < 7; i++)
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 8, end: 28.0 + i * 13),
              duration: _dur(context, 500 + i * 140),
              curve: Curves.easeOutBack,
              builder: (_, h, _) => Container(
                width: 24,
                height: h,
                decoration: BoxDecoration(
                  color: Color.lerp(AppColors.deepAqua, AppColors.aqua, i / 6),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Page 2: the seven steps of the real "New Habit" form.
class _StepsDemo extends StatefulWidget {
  const _StepsDemo();

  @override
  State<_StepsDemo> createState() => _StepsDemoState();
}

class _StepsDemoState extends State<_StepsDemo> {
  static const _steps = <(String, String)>[
    ('Basic Information', 'Give it a name, like “Drink water”.'),
    ('Icon', 'Pick a picture you will recognise at a glance.'),
    ('Appearance', 'Choose a colour and a font style.'),
    ('Goal', 'Done / not done, a count, or minutes.'),
    ('Schedule', 'Every day, or only the days you pick.'),
    ('Reminders', 'Optional. Choose times, or skip it.'),
    ('Preview & Confirm', 'Check the summary, then create it.'),
  ];
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < _steps.length; i++)
              ChoiceChip(
                key: Key('tutorial_step_$i'),
                label: Text('${i + 1}  ${_steps[i].$1}'),
                selected: i == _selected,
                onSelected: (_) => setState(() => _selected = i),
                selectedColor: AppColors.aqua.withValues(alpha: 0.25),
                backgroundColor: AppColors.surfaceHigh,
                side: BorderSide(
                  color: i == _selected ? AppColors.aqua : AppColors.border,
                ),
                labelStyle: TextStyle(
                  color: i == _selected
                      ? AppColors.aqua
                      : AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        AnimatedSwitcher(
          duration: _dur(context, 180),
          child: Text(
            _steps[_selected].$2,
            key: ValueKey(_selected),
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 15,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

/// Page 3: tap-to-complete and +/- counting, like the real habit card.
class _LogDemo extends StatefulWidget {
  const _LogDemo();

  @override
  State<_LogDemo> createState() => _LogDemoState();
}

class _LogDemoState extends State<_LogDemo> {
  static const _target = 8;
  int _glasses = 0;
  bool _meditated = false;

  Widget _round(
    IconData icon,
    VoidCallback onTap,
    String label, {
    bool filled = false,
    Color color = AppColors.aqua,
  }) {
    return Semantics(
      button: true,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: 28,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: filled ? color : Colors.transparent,
                border: Border.all(color: color, width: 1.4),
              ),
              child: Icon(icon, size: 18, color: filled ? Colors.black : color),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final done = _glasses >= _target;
    return Column(
      children: [
        Row(
          children: [
            const Icon(Icons.water_drop_rounded, color: AppColors.oceanBlue),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Hydration',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    done ? 'Goal reached ✓' : '$_glasses / $_target glasses',
                    key: const Key('tutorial_glasses'),
                    style: TextStyle(
                      color: done ? AppColors.aqua : AppColors.textTertiary,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            _round(
              Icons.remove_rounded,
              () => setState(() => _glasses = (_glasses - 1).clamp(0, _target)),
              'Remove a glass',
              color: AppColors.oceanBlue,
            ),
            _round(
              Icons.add_rounded,
              () => setState(() => _glasses = (_glasses + 1).clamp(0, _target)),
              'Add a glass',
              filled: true,
              color: AppColors.oceanBlue,
            ),
          ],
        ),
        const Divider(height: 24, color: AppColors.border),
        Row(
          children: [
            const Icon(Icons.self_improvement_rounded, color: AppColors.violet),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Meditation',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    _meditated ? 'Completed today' : 'Not completed yet',
                    style: const TextStyle(
                      color: AppColors.textTertiary,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            _round(
              _meditated ? Icons.check_rounded : Icons.circle_outlined,
              () => setState(() => _meditated = !_meditated),
              _meditated ? 'Mark meditation not done' : 'Mark meditation done',
              filled: _meditated,
              color: AppColors.violet,
            ),
          ],
        ),
      ],
    );
  }
}

/// Page 4: a live streak counter over a tappable week.
class _StreakDemo extends StatefulWidget {
  const _StreakDemo();

  @override
  State<_StreakDemo> createState() => _StreakDemoState();
}

class _StreakDemoState extends State<_StreakDemo> {
  static const _days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  // The last block is "today".
  final List<bool> _done = [false, false, false, true, true, true, false];

  int get _streak {
    var i = _done.length - 1;
    if (!_done[i]) i--; // today not finished yet: yesterday's streak survives
    var n = 0;
    while (i >= 0 && _done[i]) {
      n++;
      i--;
    }
    return n;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.local_fire_department_rounded,
              color: AppColors.coral,
              size: 30,
            ),
            const SizedBox(width: 8),
            Text(
              '$_streak',
              key: const Key('tutorial_streak'),
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 34,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'day streak',
              style: const TextStyle(color: AppColors.textTertiary),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: _done[i],
                  label:
                      '${i == 6 ? 'Today' : 'Day ${i + 1}'}, '
                      '${_done[i] ? 'done' : 'not done'}',
                  child: InkResponse(
                    key: Key('tutorial_day_$i'),
                    onTap: () => setState(() => _done[i] = !_done[i]),
                    radius: 30,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: 30,
                        minHeight: 56,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedContainer(
                            duration: _dur(context, 160),
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: _done[i]
                                  ? AppColors.aqua
                                  : AppColors.surfaceHigh,
                              borderRadius: BorderRadius.circular(10),
                              border: i == 6
                                  ? Border.all(
                                      color: AppColors.aqua,
                                      width: 1.5,
                                    )
                                  : null,
                            ),
                            child: _done[i]
                                ? const Icon(
                                    Icons.check_rounded,
                                    size: 18,
                                    color: Colors.black,
                                  )
                                : null,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            i == 6 ? 'Today' : _days[i],
                            style: const TextStyle(
                              color: AppColors.textTertiary,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Page 5: a small calendar heat-map; tap a day to see its status.
class _HeatmapDemo extends StatefulWidget {
  const _HeatmapDemo();

  @override
  State<_HeatmapDemo> createState() => _HeatmapDemoState();
}

class _HeatmapDemoState extends State<_HeatmapDemo> {
  static const _cols = 12;
  static const _rows = 5;
  int? _selected;

  // Deterministic pattern: 0 = missed, 1 = partial, 2 = done.
  int _level(int index) => const [2, 2, 1, 0, 2, 2, 2, 1, 2, 0][index % 10];

  static const _labels = ['missed', 'partly done', 'done'];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var r = 0; r < _rows; r++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var c = 0; c < _cols; c++)
                  Expanded(child: _cell(r * _cols + c)),
              ],
            ),
          ),
        const SizedBox(height: 10),
        Text(
          _selected == null
              ? 'Tap a square.'
              : 'That day: ${_labels[_level(_selected!)]}. In the app, '
                    'tap a day to edit its log.',
          key: const Key('tutorial_heatmap_caption'),
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
      ],
    );
  }

  Widget _cell(int index) {
    final level = _level(index);
    final color = level == 2
        ? AppColors.aqua
        : level == 1
        ? AppColors.deepAqua
        : AppColors.surfaceHigh;
    return Semantics(
      button: true,
      label: 'Day ${index + 1}, ${_labels[level]}',
      child: InkResponse(
        onTap: () => setState(() => _selected = index),
        radius: 18,
        child: SizedBox(
          width: 24,
          height: 28,
          child: Center(
            child: Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(5),
                border: index == _selected
                    ? Border.all(color: Colors.white, width: 1.5)
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Page 6: two switches that look like the real notification settings.
class _ReminderDemo extends StatefulWidget {
  const _ReminderDemo();

  @override
  State<_ReminderDemo> createState() => _ReminderDemoState();
}

class _ReminderDemoState extends State<_ReminderDemo> {
  bool _habit = true;
  bool _missed = false;

  Widget _row(
    IconData icon,
    String title,
    String sub,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return Row(
      children: [
        Icon(icon, color: AppColors.textSecondary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(color: AppColors.textPrimary)),
              Text(
                sub,
                style: const TextStyle(
                  color: AppColors.textTertiary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        Switch(value: value, onChanged: onChanged),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _row(
          Icons.notifications_none_rounded,
          'Habit reminders',
          'Daily alerts for scheduled habits',
          _habit,
          (v) => setState(() => _habit = v),
        ),
        const Divider(height: 20, color: AppColors.border),
        _row(
          Icons.warning_amber_rounded,
          'Missed habit alerts',
          'Evening reminder for incomplete habits',
          _missed,
          (v) => setState(() => _missed = v),
        ),
        const SizedBox(height: 10),
        const Text(
          'This is only a demo. The first time you turn a real reminder on, '
          'Android asks permission.',
          style: TextStyle(color: AppColors.textTertiary, fontSize: 12),
        ),
      ],
    );
  }
}

/// Page 7: where data lives and what the backup buttons do.
class _PrivacyDemo extends StatefulWidget {
  const _PrivacyDemo();

  @override
  State<_PrivacyDemo> createState() => _PrivacyDemoState();
}

class _PrivacyDemoState extends State<_PrivacyDemo> {
  static const _items = <(IconData, String, String)>[
    (
      Icons.cloud_upload_outlined,
      'Backup',
      'Copies all your habits as text to the clipboard. Paste it somewhere '
          'safe.',
    ),
    (
      Icons.history_rounded,
      'Restore',
      'Paste a backup to bring your habits back. It replaces what is on '
          'this phone, after you confirm.',
    ),
    (
      Icons.delete_outline_rounded,
      'Reset',
      'Erases every habit and starts fresh. This cannot be undone.',
    ),
  ];
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _Pill(
              icon: Icons.smartphone_rounded,
              label: 'Stays on\nthis phone',
            ),
            _Pill(icon: Icons.person_off_outlined, label: 'No account\nneeded'),
            _Pill(icon: Icons.wifi_off_rounded, label: 'No internet\nused'),
          ],
        ),
        const SizedBox(height: 18),
        Wrap(
          alignment: WrapAlignment.spaceEvenly,
          spacing: 8,
          runSpacing: 4,
          children: [
            for (var i = 0; i < _items.length; i++)
              ChoiceChip(
                key: Key('tutorial_data_$i'),
                avatar: Icon(
                  _items[i].$1,
                  size: 16,
                  color: i == _selected
                      ? AppColors.aqua
                      : AppColors.textSecondary,
                ),
                label: Text(_items[i].$2),
                selected: i == _selected,
                onSelected: (_) => setState(() => _selected = i),
                selectedColor: AppColors.aqua.withValues(alpha: 0.25),
                backgroundColor: AppColors.surfaceHigh,
                side: BorderSide(
                  color: i == _selected ? AppColors.aqua : AppColors.border,
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          _items[_selected].$3,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 14,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  final IconData icon;
  final String label;
  const _Pill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Flexible(
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.surfaceHigh,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: AppColors.aqua),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

/// Page 8: a big tick.
class _ReadyDemo extends StatelessWidget {
  const _ReadyDemo();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 120,
      child: Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.4, end: 1),
          duration: _dur(context, 500),
          curve: Curves.elasticOut,
          builder: (_, scale, _) => Transform.scale(
            scale: scale,
            child: Container(
              width: 88,
              height: 88,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.aqua,
              ),
              child: const Icon(
                Icons.check_rounded,
                size: 52,
                color: Colors.black,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
