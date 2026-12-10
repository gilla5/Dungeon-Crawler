/// Life written as whole points, '88/100'.
///
/// A guarded hit takes half points, so life can be 0.5 or 87.5. It is
/// rounded up: truncating would write a living hero as 0. Life never goes
/// below 0, so 0 is shown only when the hero is dead.
String lifeText(double life, double maxLife) =>
    '${life.ceil()}/${maxLife.toInt()}';
