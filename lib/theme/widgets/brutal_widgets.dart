import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../brutal_theme.dart';
import '../tokens.dart';

/// A flat block with an ink border and a hard offset shadow.
///
/// Every other widget in this file is built on top of it, which is what makes
/// the app feel like one object rather than a pile of components.
class BrutalSurface extends StatelessWidget {
  const BrutalSurface({
    super.key,
    required this.child,
    this.color,
    this.padding = const EdgeInsets.all(16),
    this.offset = BrutalTokens.shadow,
    this.borderWidth = BrutalTokens.border,
    this.width,
    this.height,
    this.alignment,
  });

  final Widget child;
  final Color? color;
  final EdgeInsetsGeometry padding;
  final double offset;
  final double borderWidth;
  final double? width;
  final double? height;
  final AlignmentGeometry? alignment;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    return Container(
      width: width,
      height: height,
      alignment: alignment,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? t.surface,
        border: Border.all(color: t.ink, width: borderWidth),
        borderRadius: BorderRadius.circular(BrutalTokens.radius),
        boxShadow: offset > 0 ? t.shadowAt(offset) : null,
      ),
      child: child,
    );
  }
}

/// Carries the haptics setting down to every pressable, so the theme layer does
/// not need to know where settings are stored.
class BrutalHaptics extends InheritedWidget {
  const BrutalHaptics({super.key, required this.enabled, required super.child});

  final bool enabled;

  /// The tick every button gives, unless the player turned haptics off.
  static void tick(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<BrutalHaptics>();
    if (scope?.enabled ?? true) HapticFeedback.selectionClick();
  }

  @override
  bool updateShouldNotify(BrutalHaptics old) => old.enabled != enabled;
}

/// Pressing collapses the shadow and slides the block into it — a physical
/// click, not a ripple.
class BrutalPressable extends StatefulWidget {
  const BrutalPressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.color,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    this.offset = BrutalTokens.shadow,
    this.borderWidth = BrutalTokens.border,
    this.enabled = true,
    this.haptic = true,
    this.width,
    this.height,
    this.alignment = Alignment.center,
    this.semanticLabel,
    this.toggled,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Color? color;
  final EdgeInsetsGeometry padding;
  final double offset;
  final double borderWidth;
  final bool enabled;
  final bool haptic;
  final double? width;
  final double? height;
  final AlignmentGeometry alignment;

  /// Spoken name for screen readers. Needed when the child is only an icon.
  final String? semanticLabel;

  /// On/off state for screen readers, when the block is a switch.
  final bool? toggled;

  @override
  State<BrutalPressable> createState() => _BrutalPressableState();
}

class _BrutalPressableState extends State<BrutalPressable> {
  bool _down = false;

  bool get _live => widget.enabled && widget.onTap != null;

  void _set(bool value) {
    if (_down == value) return;
    setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    final pressed = _down && _live;
    final slide = pressed ? widget.offset : 0.0;

    final gesture = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: _live ? (_) => _set(true) : null,
      onTapUp: _live ? (_) => _set(false) : null,
      onTapCancel: _live ? () => _set(false) : null,
      onTap: _live
          ? () {
              if (widget.haptic) BrutalHaptics.tick(context);
              widget.onTap!();
            }
          : null,
      onLongPress: widget.enabled ? widget.onLongPress : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 70),
        curve: Curves.easeOut,
        width: widget.width,
        height: widget.height,
        alignment: widget.alignment,
        padding: widget.padding,
        transform: Matrix4.translationValues(slide, slide, 0),
        decoration: BoxDecoration(
          color: widget.enabled
              ? (widget.color ?? t.surface)
              : Color.alphaBlend(t.muted, t.surface),
          border: Border.all(color: t.ink, width: widget.borderWidth),
          borderRadius: BorderRadius.circular(BrutalTokens.radius),
          boxShadow: pressed || widget.offset == 0
              ? null
              : t.shadowAt(widget.offset),
        ),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: t.ink),
          child: widget.child,
        ),
      ),
    );

    return Semantics(
      container: true,
      button: true,
      enabled: _live,
      toggled: widget.toggled,
      label: widget.semanticLabel,
      child: gesture,
    );
  }
}

/// Primary action block: uppercase label, optional icon.
class BrutalButton extends StatelessWidget {
  const BrutalButton({
    super.key,
    required this.label,
    this.onTap,
    this.icon,
    this.color,
    this.expand = false,
    this.dense = false,
    this.enabled = true,
    this.textSize,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color? color;
  final bool expand;
  final bool dense;
  final bool enabled;
  final double? textSize;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    final onColor = t.on(color);
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, size: dense ? 16 : 18, color: onColor),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: BrutalType.label(
              enabled ? onColor : t.ink.withValues(alpha: 0.35),
              size: textSize ?? (dense ? 11 : 13),
            ),
          ),
        ),
      ],
    );

    return BrutalPressable(
      onTap: onTap,
      enabled: enabled,
      color: color,
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 12 : 18,
        vertical: dense ? 10 : 16,
      ),
      child: content,
    );
  }
}

/// Square icon-only block, used for the game toolbar.
class BrutalIconButton extends StatelessWidget {
  const BrutalIconButton({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.onLongPress,
    this.active = false,
    this.enabled = true,
    this.badge,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool active;
  final bool enabled;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    final fg = active ? t.onAccent : t.ink;
    return BrutalPressable(
      onTap: onTap,
      onLongPress: onLongPress,
      enabled: enabled,
      color: active ? t.accent : t.surface,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(
                icon,
                size: 22,
                color: enabled ? fg : fg.withValues(alpha: 0.35),
              ),
              if (badge != null)
                Positioned(
                  right: -10,
                  top: -6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: t.support,
                      border: Border.all(color: t.ink, width: 1.5),
                    ),
                    child: Text(
                      badge!,
                      style: BrutalType.digit(t.onSupport, size: 9),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          // The toolbar can hold five or six keys depending on settings, so the
          // label shrinks rather than wrapping to a second line.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: BrutalType.label(
                enabled ? fg : fg.withValues(alpha: 0.35),
                size: 9,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Small flat tag. No shadow — chips are labels, not buttons.
class BrutalChip extends StatelessWidget {
  const BrutalChip({
    super.key,
    required this.label,
    this.color,
    this.textColor,
    this.icon,
    this.dense = false,
  });

  final String label;
  final Color? color;
  final Color? textColor;
  final IconData? icon;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    final fg = textColor ?? t.on(color);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 6 : 10,
        vertical: dense ? 3 : 6,
      ),
      decoration: BoxDecoration(
        color: color ?? Colors.transparent,
        border: Border.all(color: t.ink, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: dense ? 11 : 13, color: fg),
            const SizedBox(width: 5),
          ],
          Text(label, style: BrutalType.label(fg, size: dense ? 9 : 11)),
        ],
      ),
    );
  }
}

/// Section heading: a rule, a word, a rule.
class BrutalSectionTitle extends StatelessWidget {
  const BrutalSectionTitle(this.label, {super.key, this.trailing});

  final String label;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, top: 4),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.8),
              child: Text(label, style: BrutalType.label(t.ink, size: 11)),
            ),
            const SizedBox(width: 10),
            Expanded(child: Container(height: 2, color: t.ink)),
            if (trailing != null) ...[const SizedBox(width: 10), trailing!],
          ],
        ),
      ),
    );
  }
}

/// Square checkbox-style switch.
class BrutalToggle extends StatelessWidget {
  const BrutalToggle({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    this.description,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String label;
  final String? description;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    return BrutalPressable(
      onTap: () => onChanged(!value),
      toggled: value,
      offset: 0,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: BrutalType.label(t.ink, size: 11)),
                if (description != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    description!,
                    style: BrutalType.body(
                      t.ink.withValues(alpha: 0.6),
                      size: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          AnimatedContainer(
            duration: const Duration(milliseconds: 90),
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: value ? t.accent : t.paper,
              border: Border.all(color: t.ink, width: BrutalTokens.border),
            ),
            child: value
                ? Icon(Icons.check, size: 20, color: t.onAccent)
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

/// Horizontal picker where the selected block is filled with the accent.
class BrutalSegmented<T> extends StatelessWidget {
  const BrutalSegmented({
    super.key,
    required this.values,
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  final List<T> values;
  final List<String> labels;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: t.ink, width: BrutalTokens.border),
        boxShadow: t.shadowAt(),
      ),
      child: Row(
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Semantics(
                container: true,
                button: true,
                selected: values[i] == selected,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    BrutalHaptics.tick(context);
                    onChanged(values[i]);
                  },
                  child: Container(
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: values[i] == selected ? t.accent : t.surface,
                      border: Border(
                        left: i == 0
                            ? BorderSide.none
                            : BorderSide(color: t.ink, width: 2),
                      ),
                    ),
                    child: Text(
                      labels[i],
                      textAlign: TextAlign.center,
                      style: BrutalType.label(
                        values[i] == selected ? t.onAccent : t.ink,
                        size: 10,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Blocky progress meter, filled in whole segments.
class BrutalMeter extends StatelessWidget {
  const BrutalMeter({
    super.key,
    required this.value,
    this.segments = 10,
    this.color,
    this.height = 14,
  });

  /// 0..1
  final double value;
  final int segments;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    final filled = (value.clamp(0, 1) * segments).round();
    return Container(
      height: height,
      decoration: BoxDecoration(border: Border.all(color: t.ink, width: 2)),
      child: Row(
        children: [
          for (var i = 0; i < segments; i++)
            Expanded(
              child: Container(
                margin: EdgeInsets.only(right: i == segments - 1 ? 0 : 2),
                color: i < filled ? (color ?? t.accent) : Colors.transparent,
              ),
            ),
        ],
      ),
    );
  }
}

/// Top bar: back block, title, optional action.
class BrutalTopBar extends StatelessWidget {
  const BrutalTopBar({
    super.key,
    required this.title,
    this.onBack,
    this.action,
  });

  final String title;
  final VoidCallback? onBack;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = context.brutal;
    return Row(
      children: [
        if (onBack != null) ...[
          BrutalPressable(
            onTap: onBack,
            padding: const EdgeInsets.all(10),
            semanticLabel: MaterialLocalizations.of(context).backButtonTooltip,
            child: Icon(Icons.arrow_back, size: 20, color: t.ink),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: BrutalType.title(t.ink, size: 24),
          ),
        ),
        ?action,
      ],
    );
  }
}

/// Modal in the same visual language: hard block, no rounded sheet.
Future<T?> showBrutalDialog<T>({
  required BuildContext context,
  required String title,
  String? body,
  required List<Widget> actions,
}) {
  final t = context.brutal;
  return showDialog<T>(
    context: context,
    // A fixed dark scrim: in dark mode "ink" is the light colour, and using it
    // here would wash the screen out instead of dimming it.
    barrierColor: const Color(0xCC000000),
    builder: (context) => Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Material(
          color: Colors.transparent,
          child: BrutalSurface(
            color: t.surface,
            offset: 6,
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: BrutalType.title(t.ink, size: 20)),
                if (body != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    body,
                    style: BrutalType.body(t.ink.withValues(alpha: 0.75)),
                  ),
                ],
                const SizedBox(height: 20),
                for (final action in actions) ...[
                  action,
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
