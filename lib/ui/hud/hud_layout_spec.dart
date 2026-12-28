/// Normalized geometry specification for the Shadow Gates mobile HUD.
///
/// Every size and anchor is expressed relative to the 1536 x 698 landscape
/// reference frame and the actual viewport height/width. No widget should
/// hardcode its own layout pixels; they resolve against [HudLayoutMetrics] and
/// [HudLayout] instead.
class HudLayoutSpec {
  HudLayoutSpec._();

  static const double referenceWidth = 1536;
  static const double referenceHeight = 698;

  /// Relative circle hierarchy required by the master HUD specification:
  /// minimap > joystick > primary action > secondary actions.
  static const double minimapDiameterRatio = 0.301;
  static const double joystickDiameterRatio = 0.278;
  static const double primaryDiameterRatio = 0.166;
  static const double secondaryDiameterRatio = 0.092;

  static const double shortcutDiameterRatio = 0.085;
  static const double utilityDiameterRatio = 0.082;
  static const double portraitDiameterRatio = 0.112;

  static const double statusPanelWidthRatio = 0.40;
  static const double statusPanelHeightRatio = 0.125;

  static const double regionHeightRatio = 0.072;
  static const double currencyHeightRatio = 0.062;
  static const double questPillHeightRatio = 0.085;
  static const double toolbarWidthRatio = 0.30;
  static const double questPillWidthRatio = 0.30;
  static const double minimapMenuWidthRatio = 0.34;
  static const double bossBarWidthRatio = 0.30;

  /// Fraction of the portrait diameter overlapping the status panel.
  /// Set to 0.0 so the portrait and status panel sit cleanly side-by-side.
  static const double portraitOverlapFraction = 0.0;

  /// Minimum touch target (dp) for every interactive control.
  static const double minTouchTarget = 48;

  // Height-driven clamps keep circles usable on short phones and readable on
  // 720dp-tall tablets without breaking the relative hierarchy.
  static const double minimapMin = 100;
  static const double minimapMax = 220;
  static const double joystickMin = 82;
  static const double joystickMax = 168;
  static const double primaryMin = 48;
  static const double primaryMax = 112;
  static const double secondaryMin = 30;
  static const double secondaryMax = 60;
  static const double shortcutMin = 28;
  static const double shortcutMax = 46;
  static const double utilityMin = 28;
  static const double utilityMax = 44;
  static const double portraitMin = 38;
  static const double portraitMax = 68;
  static const double statusPanelWidthMin = 148;
  static const double statusPanelWidthMax = 256;
  static const double statusPanelHeightMin = 42;
  static const double statusPanelHeightMax = 68;
  static const double regionHeightMin = 26;
  static const double regionHeightMax = 44;
  static const double currencyHeightMin = 22;
  static const double currencyHeightMax = 34;
  static const double questPillHeightMin = 30;
  static const double questPillHeightMax = 46;

  // Radial fan angles (degrees, 180 = left, 270 = up in screen coordinates).
  // Three inner + four outer slots keep every square touch target disjoint.
  static const List<double> innerRadialAngles = [180, 225, 270];
  static const List<double> outerRadialAngles = [180, 210, 240, 270];

  /// Asset registry ids reserved by the centralized HUD. Visual widgets resolve
  /// these ids through `SgHudAssets` so future AI Visual Factory art can replace
  /// procedural placeholders without touching geometry or gameplay logic.
  static const String assetPortraitFrame = 'sg.hud.portrait.frame';
  static const String assetStatusFrame = 'sg.hud.status.frame';
  static const String assetShortcutLang = 'sg.hud.shortcut.lang';
  static const String assetShortcutDebug = 'sg.hud.shortcut.debug';
  static const String assetShortcutPause = 'sg.hud.shortcut.pause';
  static const String assetMinimapFrame = 'sg.hud.minimap.frame';
  static const String assetIconSettings = 'sg.hud.icon.settings';
  static const String assetIconMenu = 'sg.hud.icon.menu';
  static const String assetCurrencySilver = 'sg.hud.currency.silver';
  static const String assetCurrencyGold = 'sg.hud.currency.gold';
  static const String assetCurrencyCrystals = 'sg.hud.currency.crystals';
  static const String assetCurrencyKeys = 'sg.hud.currency.keys';
  static const String assetQuestIcon = 'sg.hud.quest.icon';
  static const String assetJoystickBase = 'sg.hud.joystick.base';
  static const String assetJoystickKnob = 'sg.hud.joystick.knob';
  static const String assetPrimaryFrame = 'sg.hud.radial.primary.frame';
  static const String assetSecondaryFrame = 'sg.hud.radial.secondary.frame';
  static const String assetIconSword = 'sg.hud.icon.sword';
  static const String assetIconSkills = 'sg.hud.icon.skills';
  static const String assetIconForge = 'sg.hud.icon.forge';
  static const String assetIconShop = 'sg.hud.icon.shop';
  static const String assetIconQuestBook = 'sg.hud.icon.questBook';
  static const String assetIconHero = 'sg.hud.icon.hero';
  static const String assetIconShadows = 'sg.hud.icon.shadows';
  static const String assetIconGate = 'sg.hud.icon.gate';
  static const String assetIconSlash = 'sg.hud.icon.slash';
  static const String assetIconArise = 'sg.hud.icon.arise';
  static const String assetIconDash = 'sg.hud.icon.dash';
  static const String assetIconStorm = 'sg.hud.icon.storm';
  static const String assetIconDomain = 'sg.hud.icon.domain';
  static const String assetIconAuto = 'sg.hud.icon.auto';
  static const String assetIconPotionHp = 'sg.hud.icon.potionHp';
  static const String assetIconPotionMp = 'sg.hud.icon.potionMp';
  static const String assetIconNotification = 'sg.hud.icon.notification';
  static const String assetNameplateFrame = 'sg.hud.nameplate.frame';

  static String portraitAssetFor(String className) => 'sg.hud.portrait.$className';

  static const List<String> portraitClasses = [
    'novice',
    'assassin',
    'battlemage',
    'monarch',
  ];
}
