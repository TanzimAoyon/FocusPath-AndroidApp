import 'package:material_ui/material_ui.dart';

import '../theme/focuspath_colors.dart';
import 'custom_avatar_model.dart';
import 'custom_avatar_painter.dart';

enum AvatarCategory {
  animals('Animals & Nature', Icons.pets_rounded),
  characters('Wizards & Characters', Icons.auto_awesome_rounded),
  badges('Focus Badges', Icons.verified_outlined),
  custom('Create Custom Avatar', Icons.brush_outlined);

  const AvatarCategory(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Represents a selectable Profile avatar.
///
/// - Character & animal avatars store the exact Unicode character in `value`
///   matching FocusPath web's `data-avatar` values and Supabase `profiles.avatar`.
/// - Focus Badges render FocusPath's minimal vector [icon] on Android while
///   storing a web-compatible single symbol in `value` (and recognizing legacy
///   string keys via [legacyKey]) so avatars render cleanly on both Android & Web.
class AvatarChoice {
  const AvatarChoice.character({
    required this.value,
    required this.label,
    required this.category,
  })  : icon = null,
        legacyKey = null;

  const AvatarChoice.badge({
    required this.value,
    required this.legacyKey,
    required this.label,
    required this.icon,
  }) : category = AvatarCategory.badges;

  final String value;
  final String? legacyKey;
  final String label;
  final AvatarCategory category;
  final IconData? icon;

  bool get isVectorBadge => icon != null;

  bool matches(String raw) {
    final trimmed = raw.trim();
    if (trimmed == value) return true;
    if (legacyKey != null && trimmed.toLowerCase() == legacyKey) return true;
    return false;
  }
}

/// Renders a FocusPath circular profile avatar matching `.profile-avatar`
/// in `Frontend/style.css` (`linear-gradient(135deg,#dff3d8,#fff4cc)` with white
/// inner ring and `#dce8db` outer halo).
class FocusPathAvatar extends StatelessWidget {
  const FocusPathAvatar({
    super.key,
    required this.avatarKey,
    this.customAvatar,
    this.size = 56,
  });

  final String avatarKey;
  final CustomAvatarConfig? customAvatar;
  final double size;

  /// Exact 14 avatars from FocusPath web (`Frontend/index.html` `#avatarOptions`)
  /// plus additional cute animals, wizards, fictional characters, and all 10
  /// existing Flutter vector Focus Badges.
  static const List<AvatarChoice> choices = [
    // Exact 14 Web App Avatars (Animals & Nature) + matching cute companions
    AvatarChoice.character(
      value: '🦊',
      label: 'Fox',
      category: AvatarCategory.animals,
    ),
    AvatarChoice.character(
      value: '🐼',
      label: 'Panda',
      category: AvatarCategory.animals,
    ),
    AvatarChoice.character(
      value: '🦉',
      label: 'Owl',
      category: AvatarCategory.animals,
    ),
    AvatarChoice.character(
      value: '🐯',
      label: 'Tiger',
      category: AvatarCategory.animals,
    ),
    AvatarChoice.character(
      value: '🌱',
      label: 'Seedling',
      category: AvatarCategory.animals,
    ),
    AvatarChoice.character(
      value: '🐻',
      label: 'Bear',
      category: AvatarCategory.animals,
    ),
    AvatarChoice.character(
      value: '🐸',
      label: 'Frog',
      category: AvatarCategory.animals,
    ),
    AvatarChoice.character(
      value: '🐰',
      label: 'Rabbit',
      category: AvatarCategory.animals,
    ),
    AvatarChoice.character(
      value: '🐱',
      label: 'Cat',
      category: AvatarCategory.animals,
    ),
    AvatarChoice.character(
      value: '🐶',
      label: 'Dog',
      category: AvatarCategory.animals,
    ),
    AvatarChoice.character(
      value: '🦋',
      label: 'Butterfly',
      category: AvatarCategory.animals,
    ),
    AvatarChoice.character(
      value: '⭐',
      label: 'Star',
      category: AvatarCategory.animals,
    ),
    AvatarChoice.character(
      value: '🌻',
      label: 'Sunflower',
      category: AvatarCategory.animals,
    ),
    AvatarChoice.character(
      value: '🐧',
      label: 'Penguin',
      category: AvatarCategory.animals,
    ),
    AvatarChoice.character(
      value: '🐨',
      label: 'Koala',
      category: AvatarCategory.animals,
    ),
    AvatarChoice.character(
      value: '🐢',
      label: 'Turtle',
      category: AvatarCategory.animals,
    ),
    AvatarChoice.character(
      value: '🐙',
      label: 'Octopus',
      category: AvatarCategory.animals,
    ),
    AvatarChoice.character(
      value: '🐝',
      label: 'Bee',
      category: AvatarCategory.animals,
    ),

    // Wizards & Fictional Characters
    AvatarChoice.character(
      value: '🧙',
      label: 'Wizard',
      category: AvatarCategory.characters,
    ),
    AvatarChoice.character(
      value: '🧝',
      label: 'Elf',
      category: AvatarCategory.characters,
    ),
    AvatarChoice.character(
      value: '🧚',
      label: 'Fairy',
      category: AvatarCategory.characters,
    ),
    AvatarChoice.character(
      value: '🦄',
      label: 'Unicorn',
      category: AvatarCategory.characters,
    ),
    AvatarChoice.character(
      value: '🐉',
      label: 'Dragon',
      category: AvatarCategory.characters,
    ),
    AvatarChoice.character(
      value: '🦸',
      label: 'Hero',
      category: AvatarCategory.characters,
    ),
    AvatarChoice.character(
      value: '🥷',
      label: 'Ninja',
      category: AvatarCategory.characters,
    ),
    AvatarChoice.character(
      value: '🧑‍🚀',
      label: 'Astronaut',
      category: AvatarCategory.characters,
    ),
    AvatarChoice.character(
      value: '🤖',
      label: 'Robot',
      category: AvatarCategory.characters,
    ),
    AvatarChoice.character(
      value: '👽',
      label: 'Alien',
      category: AvatarCategory.characters,
    ),
    AvatarChoice.character(
      value: '👻',
      label: 'Ghost',
      category: AvatarCategory.characters,
    ),
    AvatarChoice.character(
      value: '🧛',
      label: 'Vampire',
      category: AvatarCategory.characters,
    ),

    // All 10 Existing Flutter Vector Focus Badges (web-safe symbol stored in Supabase)
    AvatarChoice.badge(
      value: '🧭',
      legacyKey: 'compass',
      label: 'Compass',
      icon: Icons.explore_rounded,
    ),
    AvatarChoice.badge(
      value: '🌿',
      legacyKey: 'sprout',
      label: 'Sprout',
      icon: Icons.eco_rounded,
    ),
    AvatarChoice.badge(
      value: '🎯',
      legacyKey: 'target',
      label: 'Target',
      icon: Icons.track_changes_rounded,
    ),
    AvatarChoice.badge(
      value: '✨',
      legacyKey: 'star',
      label: 'Spark',
      icon: Icons.star_rounded,
    ),
    AvatarChoice.badge(
      value: '⚡',
      legacyKey: 'bolt',
      label: 'Energy',
      icon: Icons.bolt_rounded,
    ),
    AvatarChoice.badge(
      value: '🛡️',
      legacyKey: 'shield',
      label: 'Shield',
      icon: Icons.shield_rounded,
    ),
    AvatarChoice.badge(
      value: '⛰️',
      legacyKey: 'mountain',
      label: 'Summit',
      icon: Icons.landscape_rounded,
    ),
    AvatarChoice.badge(
      value: '📘',
      legacyKey: 'book',
      label: 'Learner',
      icon: Icons.menu_book_rounded,
    ),
    AvatarChoice.badge(
      value: '🔥',
      legacyKey: 'flame',
      label: 'Streak',
      icon: Icons.local_fire_department_rounded,
    ),
    AvatarChoice.badge(
      value: '🪷',
      legacyKey: 'spa',
      label: 'Calm',
      icon: Icons.spa_rounded,
    ),
  ];

  static List<AvatarChoice> choicesForCategory(AvatarCategory category) =>
      choices.where((c) => c.category == category).toList();

  static AvatarChoice? resolveChoice(String rawKey) {
    final trimmed = rawKey.trim();
    if (trimmed.isEmpty) return null;
    for (final choice in choices) {
      if (choice.matches(trimmed)) return choice;
    }
    return null;
  }

  /// Normalizes any legacy Flutter key (e.g. `'compass'`) into its web-safe
  /// Supabase value (`'🧭'`), while preserving exact character avatars as-is.
  static String normalizeForStorage(String rawKey) {
    final trimmed = rawKey.trim();
    if (trimmed.isEmpty) return '🦊';
    final matched = resolveChoice(trimmed);
    return matched?.value ?? trimmed;
  }

  /// Resolves the vector icon for Focus Badge avatars (or fallback `person`).
  static IconData? resolveVectorIcon(String rawKey) {
    final trimmed = rawKey.trim();
    if (trimmed.isEmpty || trimmed == '👤' || trimmed == 'person') {
      return Icons.person_rounded;
    }
    final matched = resolveChoice(trimmed);
    if (matched != null) return matched.icon;
    // Unknown ASCII identifier (not a character avatar): fall back cleanly to vector person.
    final isAsciiWord = RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(trimmed);
    return isAsciiWord ? Icons.person_rounded : null;
  }

  @override
  Widget build(BuildContext context) {
    final fp = context.fp;
    if (customAvatar != null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: fp.isDark ? FocusPathColors.darkCardSurface : Colors.white,
            width: 2.5,
          ),
          boxShadow: [
            BoxShadow(
              color: fp.border,
              spreadRadius: 1.5,
              blurRadius: 0,
            ),
          ],
        ),
        alignment: Alignment.center,
        child: CustomAvatarRenderer(
          config: customAvatar!,
          size: size - 5,
        ),
      );
    }

    final vectorIcon = resolveVectorIcon(avatarKey);
    final characterValue = normalizeForStorage(avatarKey);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: fp.isDark
              ? const [
                  FocusPathColors.darkPaleSage,
                  FocusPathColors.darkStreakBg,
                ]
              : const [
                  FocusPathColors.weekDotActiveBg,
                  FocusPathColors.highlightAmberRing,
                ],
        ),
        border: Border.all(
          color: fp.isDark ? FocusPathColors.darkCardSurface : Colors.white,
          width: 2.5,
        ),
        boxShadow: [
          BoxShadow(
            color: fp.border,
            spreadRadius: 1.5,
            blurRadius: 0,
          ),
        ],
      ),
      alignment: Alignment.center,
      child: vectorIcon != null
          ? Icon(
              vectorIcon,
              size: size * 0.48,
              color: fp.isDark
                  ? FocusPathColors.darkAccentGreen
                  : FocusPathColors.deepForestGreen,
            )
          : Text(
              characterValue,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: size * 0.50,
                height: 1.05,
              ),
            ),
    );
  }
}

/// Categorized Profile avatar picker displayed in a tidy grid inside FocusPath's
/// styled circular frames (Animals & Nature, Wizards & Characters, Focus Badges,
/// and the interactive Create Custom Avatar editor).
class FocusPathAvatarPicker extends StatefulWidget {
  const FocusPathAvatarPicker({
    super.key,
    required this.selectedAvatar,
    required this.onSelected,
    this.customAvatar,
    this.onCustomAvatarChanged,
  });

  final String selectedAvatar;
  final ValueChanged<String> onSelected;
  final CustomAvatarConfig? customAvatar;
  final ValueChanged<CustomAvatarConfig?>? onCustomAvatarChanged;

  @override
  State<FocusPathAvatarPicker> createState() => _FocusPathAvatarPickerState();
}

class _FocusPathAvatarPickerState extends State<FocusPathAvatarPicker> {
  late AvatarCategory _activeCategory;

  @override
  void initState() {
    super.initState();
    _activeCategory = widget.customAvatar != null
        ? AvatarCategory.custom
        : (FocusPathAvatar.resolveChoice(widget.selectedAvatar)?.category ??
            AvatarCategory.animals);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fp = context.fp;
    final items = FocusPathAvatar.choicesForCategory(_activeCategory);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Choose an avatar',
          style: theme.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final category in AvatarCategory.values)
              InkWell(
                onTap: () {
                  setState(() => _activeCategory = category);
                  if (category == AvatarCategory.custom &&
                      widget.customAvatar == null) {
                    widget.onCustomAvatarChanged?.call(
                      const CustomAvatarConfig(),
                    );
                  }
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: _activeCategory == category ? fp.paleSage : fp.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _activeCategory == category
                          ? FocusPathColors.freshLeafGreen
                          : fp.border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        category.icon,
                        size: 15,
                        color: _activeCategory == category
                            ? fp.accentGreen
                            : fp.mutedInk,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        category.label,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 11.5,
                          letterSpacing: 0.1,
                          color: _activeCategory == category
                              ? fp.accentGreen
                              : fp.ink,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (_activeCategory == AvatarCategory.custom)
          CustomAvatarEditor(
            initialConfig: widget.customAvatar ?? const CustomAvatarConfig(),
            onChanged: (config) => widget.onCustomAvatarChanged?.call(config),
          )
        else
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: fp.readonlySurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: fp.border),
            ),
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 64,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.86,
              ),
              itemBuilder: (context, index) {
                final choice = items[index];
                final isSelected = widget.customAvatar == null &&
                    choice.matches(widget.selectedAvatar);
                return Semantics(
                  button: true,
                  selected: isSelected,
                  label: '${choice.label} avatar',
                  child: InkWell(
                    onTap: () {
                      widget.onCustomAvatarChanged?.call(null);
                      widget.onSelected(choice.value);
                    },
                    borderRadius: BorderRadius.circular(14),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: isSelected
                                ? LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: fp.isDark
                                        ? const [
                                            FocusPathColors.darkPaleSage,
                                            FocusPathColors.darkStreakBg,
                                          ]
                                        : const [
                                            FocusPathColors.weekDotActiveBg,
                                            FocusPathColors.highlightAmberRing,
                                          ],
                                  )
                                : null,
                            color: isSelected ? null : fp.card,
                            border: Border.all(
                              color: isSelected
                                  ? FocusPathColors.freshLeafGreen
                                  : fp.border,
                              width: isSelected ? 2.2 : 1,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: choice.isVectorBadge
                              ? Icon(
                                  choice.icon,
                                  size: 21,
                                  color: fp.accentGreen,
                                )
                              : Text(
                                  choice.value,
                                  style: const TextStyle(
                                    fontSize: 22,
                                    height: 1.05,
                                  ),
                                ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          choice.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 10,
                            fontWeight:
                                isSelected ? FontWeight.w800 : FontWeight.w600,
                            color: isSelected ? fp.accentGreen : fp.mutedInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
