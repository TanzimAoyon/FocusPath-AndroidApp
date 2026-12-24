import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Compact, zero-bitmap configuration for FocusPath's Duolingo-style
/// layered vector Avatar Maker.
///
/// Serializes to a tiny JSON map (`~120 bytes`) stored under
/// `profile.customAvatar` while preserving a valid web fallback emoji/symbol
/// in `profile.avatar` so FocusPath Web never breaks.
class CustomAvatarConfig {
  const CustomAvatarConfig({
    this.skinToneIndex = 1,
    this.faceShapeIndex = 0,
    this.hairStyleIndex = 0,
    this.hairColorIndex = 0,
    this.eyeStyleIndex = 0,
    this.accessoryIndex = 0,
    this.outfitStyleIndex = 0,
    this.outfitColorIndex = 0,
    this.backgroundColorIndex = 0,
  });

  final int skinToneIndex;
  final int faceShapeIndex;
  final int hairStyleIndex;
  final int hairColorIndex;
  final int eyeStyleIndex;
  final int accessoryIndex;
  final int outfitStyleIndex;
  final int outfitColorIndex;
  final int backgroundColorIndex;

  // Palette & Part Catalogs
  static const List<Color> skinTones = [
    Color(0xFFFDE2C8),
    Color(0xFFF3C8A0),
    Color(0xFFDDA574),
    Color(0xFFB97D4B),
    Color(0xFF8D5524),
    Color(0xFF5C381C),
  ];

  static const List<String> faceShapes = [
    'Round',
    'Oval',
    'Soft Square',
  ];

  static const List<String> hairStyles = [
    'Fluffy Crop',
    'Classic Bob',
    'Spiky',
    'Ponytail',
    'Curly Cloud',
    'Side Part',
  ];

  static const List<Color> hairColors = [
    Color(0xFF231D1A), // Espresso
    Color(0xFF5A3825), // Chestnut
    Color(0xFFD99B38), // Golden
    Color(0xFFA9442A), // Auburn
    Color(0xFF283A5A), // Midnight Blue
    Color(0xFF277B4B), // Forest Emerald
  ];

  static const List<String> eyeStyles = [
    'Bright',
    'Happy',
    'Focused',
    'Wink',
  ];

  static const List<String> accessories = [
    'None',
    'Glasses',
    'Headphones',
    'Headband',
    'Wizard Hat',
  ];

  static const List<String> outfitStyles = [
    'Hoodie',
    'Sweater',
    'Collar',
    'Cape',
  ];

  static const List<Color> outfitColors = [
    Color(0xFF2E7D32), // Forest Green
    Color(0xFF58B368), // Leaf Green
    Color(0xFF2F5D8C), // Slate Blue
    Color(0xFFC97B2B), // Warm Amber
    Color(0xFF7B4B94), // Scholar Plum
    Color(0xFF2D3A34), // Deep Charcoal
  ];

  static const List<Color> backgroundColors = [
    Color(0xFFDFF3D8), // Sage Mint
    Color(0xFFFFF4CC), // Soft Gold
    Color(0xFFE3F2FD), // Sky Mist
    Color(0xFFF3E8FF), // Lavender Cloud
    Color(0xFFFFE8D6), // Peach Cream
    Color(0xFF1E3524), // Deep Forest
  ];

  factory CustomAvatarConfig.random([math.Random? random]) {
    final rng = random ?? math.Random();
    return CustomAvatarConfig(
      skinToneIndex: rng.nextInt(skinTones.length),
      faceShapeIndex: rng.nextInt(faceShapes.length),
      hairStyleIndex: rng.nextInt(hairStyles.length),
      hairColorIndex: rng.nextInt(hairColors.length),
      eyeStyleIndex: rng.nextInt(eyeStyles.length),
      accessoryIndex: rng.nextInt(accessories.length),
      outfitStyleIndex: rng.nextInt(outfitStyles.length),
      outfitColorIndex: rng.nextInt(outfitColors.length),
      backgroundColorIndex: rng.nextInt(backgroundColors.length),
    );
  }

  static int _clampIdx(dynamic raw, int maxLen) {
    final parsed = raw is num ? raw.toInt() : int.tryParse('$raw') ?? 0;
    return parsed.clamp(0, maxLen - 1);
  }

  static CustomAvatarConfig? tryFromJson(dynamic raw) {
    if (raw is! Map) return null;
    return CustomAvatarConfig(
      skinToneIndex: _clampIdx(raw['skin'], skinTones.length),
      faceShapeIndex: _clampIdx(raw['face'], faceShapes.length),
      hairStyleIndex: _clampIdx(raw['hair'], hairStyles.length),
      hairColorIndex: _clampIdx(raw['hairColor'], hairColors.length),
      eyeStyleIndex: _clampIdx(raw['eyes'], eyeStyles.length),
      accessoryIndex: _clampIdx(raw['acc'], accessories.length),
      outfitStyleIndex: _clampIdx(raw['outfit'], outfitStyles.length),
      outfitColorIndex: _clampIdx(raw['outfitColor'], outfitColors.length),
      backgroundColorIndex: _clampIdx(raw['bg'], backgroundColors.length),
    );
  }

  Map<String, dynamic> toJson() => {
        'skin': skinToneIndex,
        'face': faceShapeIndex,
        'hair': hairStyleIndex,
        'hairColor': hairColorIndex,
        'eyes': eyeStyleIndex,
        'acc': accessoryIndex,
        'outfit': outfitStyleIndex,
        'outfitColor': outfitColorIndex,
        'bg': backgroundColorIndex,
      };

  CustomAvatarConfig copyWith({
    int? skinToneIndex,
    int? faceShapeIndex,
    int? hairStyleIndex,
    int? hairColorIndex,
    int? eyeStyleIndex,
    int? accessoryIndex,
    int? outfitStyleIndex,
    int? outfitColorIndex,
    int? backgroundColorIndex,
  }) {
    return CustomAvatarConfig(
      skinToneIndex: (skinToneIndex ?? this.skinToneIndex)
          .clamp(0, skinTones.length - 1),
      faceShapeIndex: (faceShapeIndex ?? this.faceShapeIndex)
          .clamp(0, faceShapes.length - 1),
      hairStyleIndex: (hairStyleIndex ?? this.hairStyleIndex)
          .clamp(0, hairStyles.length - 1),
      hairColorIndex: (hairColorIndex ?? this.hairColorIndex)
          .clamp(0, hairColors.length - 1),
      eyeStyleIndex:
          (eyeStyleIndex ?? this.eyeStyleIndex).clamp(0, eyeStyles.length - 1),
      accessoryIndex: (accessoryIndex ?? this.accessoryIndex)
          .clamp(0, accessories.length - 1),
      outfitStyleIndex: (outfitStyleIndex ?? this.outfitStyleIndex)
          .clamp(0, outfitStyles.length - 1),
      outfitColorIndex: (outfitColorIndex ?? this.outfitColorIndex)
          .clamp(0, outfitColors.length - 1),
      backgroundColorIndex: (backgroundColorIndex ?? this.backgroundColorIndex)
          .clamp(0, backgroundColors.length - 1),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CustomAvatarConfig &&
        other.skinToneIndex == skinToneIndex &&
        other.faceShapeIndex == faceShapeIndex &&
        other.hairStyleIndex == hairStyleIndex &&
        other.hairColorIndex == hairColorIndex &&
        other.eyeStyleIndex == eyeStyleIndex &&
        other.accessoryIndex == accessoryIndex &&
        other.outfitStyleIndex == outfitStyleIndex &&
        other.outfitColorIndex == outfitColorIndex &&
        other.backgroundColorIndex == backgroundColorIndex;
  }

  @override
  int get hashCode => Object.hash(
        skinToneIndex,
        faceShapeIndex,
        hairStyleIndex,
        hairColorIndex,
        eyeStyleIndex,
        accessoryIndex,
        outfitStyleIndex,
        outfitColorIndex,
        backgroundColorIndex,
      );
}
