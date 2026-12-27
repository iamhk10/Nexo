/// Facts shown on the About screen.
abstract final class AppInfo {
  static const version = '1.1.0';
  static const developer = 'ΣTΣЯПITY';
  static const profileUrl = 'https://github.com/iamhk10';
  static const sourceUrl = 'https://github.com/iamhk10/Nexo';
  static const privacyUrl = '$sourceUrl/blob/main/PRIVACY.md';

  static const moreApps = <MoreApp>[
    MoreApp('Bit', 'A simple, private budget tracker.', 'Bit', true, 0xFF2BE0AE),
    MoreApp('Spinn', 'A clean, fast music player.', 'spinn', true, 0xFF7C5CFF),
    MoreApp('xPlayer', 'Offline music player for your own library.', 'xPlayer',
        true, 0xFFFF5470),
    MoreApp('MyView', 'Habits, workouts, steps and runs in one place.',
        'MyView', true, 0xFF38BDF8),
    MoreApp('Rush-Gate', 'Logic Gate Rush, a puzzle game.', 'Rush-Gate', true,
        0xFFFFB02E),
    MoreApp('MyDairy', 'Your movie, series and anime diary.', 'MyDairy', false,
        0xFF4DA3FF),
    MoreApp('PayMate', 'Split bills with friends.', 'PayMate', false,
        0xFF21C38B),
    MoreApp('VoltKit', 'Calculators and study tools for EEE.', 'VoltKit', false,
        0xFFFFD93D),
    MoreApp('BuildMyCV', 'A free resume studio.', 'BuildMyCV', false,
        0xFFE05CFF),
    MoreApp('CallBreak', 'CallBreak scorecard.', 'CallBreak.com', false,
        0xFFFF7A59),
  ];
}

class MoreApp {
  const MoreApp(
    this.name,
    this.description,
    this.repo,
    this.hasRelease,
    this.color,
  );

  final String name;
  final String description;
  final String repo;
  final bool hasRelease;
  final int color;

  String get url => 'https://github.com/iamhk10/$repo'
      '${hasRelease ? '/releases/latest' : ''}';
}
