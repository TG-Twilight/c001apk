/// Stored values identify the effect, preserving existing choices on upgrade.
/// Each step costs more GPU time: low reads no live backdrop, medium refracts
/// it, high also frosts it. On a Mali-G77 at a fixed clock, medium measured
/// about 13 and high/complete about 29 points of GPU load above low.
enum LiquidGlassLevel {
  low('minimal', '低档', '不读取实时背景，保留弹性滑块与按压光泽'),
  medium('low', '中档', '清透玻璃，实时折射边缘，不磨砂'),
  high('medium', '高档', '磨砂玻璃，图标随滑块折射'),
  complete('high', '完全', '在高档基础上，按住时水滴升起并泛起微光');

  const LiquidGlassLevel(this.storedValue, this.label, this.description);

  final String storedValue;
  final String label;
  final String description;
  bool get usesBackdrop => this != low;
  bool get refractsContent => this == high || this == complete;
  bool get frosts => this == high || this == complete;

  static LiquidGlassLevel fromStored(Object? value) {
    for (final level in values) {
      if (level.storedValue == value) return level;
    }
    return medium;
  }
}
