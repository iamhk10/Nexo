import 'dart:math';

/// Names of the drawn avatars. The index is what travels over the network.
const List<String> kAvatarNames = [
  'Panda', 'Fox', 'Cat', 'Robot', 'Alien', 'Frog', 'Bunny', 'Bear', //
  'Penguin', 'Tiger', 'Ghost', 'Monster', 'Astronaut', 'Koala', 'Chick', 'Ninja',
];

const List<String> _moods = [
  'Turbo', 'Cosmic', 'Neon', 'Swift', 'Lucky', 'Chill', 'Mega', 'Pixel', //
  'Sonic', 'Royal', 'Magic', 'Hyper',
];

/// A fun device name that matches the chosen avatar.
String randomNickname(int avatar, [Random? random]) =>
    '${_moods[(random ?? Random()).nextInt(_moods.length)]} '
    '${kAvatarNames[avatar % kAvatarNames.length]}';
