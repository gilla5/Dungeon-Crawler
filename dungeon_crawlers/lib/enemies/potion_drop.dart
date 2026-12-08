import 'dart:math';

/// Whether a defeated enemy leaves a health potion. [chance] runs from 0
/// (never) to 1 (always). [random] is passed in so a test can decide the
/// roll.
bool dropsPotion(double chance, Random random) {
  return random.nextDouble() < chance;
}
