import 'package:flutter/material.dart';

import 'ledga_tile.dart';
import '../../core/l10n/l10n.dart';
import '../../core/theme/ledga_icons.dart';

/// Permukaan yang bisa disentuh dengan hover dan tekan yang halus: warna latar
/// bergeser lembut saat kursor lewat, sedikit mengecil saat ditekan, dan
/// sorotannya mengikuti sudut membulat (bukan persegi penuh).
class HoverSurface extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double radius;

  /// Bila diisi, menggantikan [radius] (untuk sudut tidak seragam).
  final BorderRadius? borderRadius;

  /// Warna dasar; transparan (bawaan) berarti hanya terlihat saat hover.
  final Color color;
  final Color? hoverColor;

  const HoverSurface({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.radius = 20,
    this.borderRadius,
    this.color = Colors.transparent,
    this.hoverColor,
  });

  @override
  State<HoverSurface> createState() => _HoverSurfaceState();
}

class _HoverSurfaceState extends State<HoverSurface> {
  bool _hover = false;
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final enabled = widget.onTap != null || widget.onLongPress != null;
    final hover = widget.hoverColor ??
        Color.alphaBlend(s.primary.withOpacity(0.09), widget.color);
    // Dasar transparan memakai warna hover tanpa alfa agar transisinya tidak
    // melewati abu-abu.
    final base = widget.color.alpha == 0 ? hover.withOpacity(0) : widget.color;
    final radius = widget.borderRadius ?? BorderRadius.circular(widget.radius);
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedScale(
        scale: _down ? 0.985 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: _hover && enabled ? hover : base,
            borderRadius: radius,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: radius,
              hoverColor: Colors.transparent,
              onHighlightChanged: (v) => setState(() => _down = v),
              onTap: widget.onTap,
              onLongPress: widget.onLongPress,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Pil kecil berikon untuk pintasan (mis. Laporan, Arus kas).
class LedgaPill extends StatelessWidget {
  final String markup;
  final String label;
  final VoidCallback onTap;

  const LedgaPill({
    super.key,
    required this.markup,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return HoverSurface(
      radius: 20,
      color: Theme.of(context).colorScheme.surfaceContainer,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            LedgaTile(
              markup: markup,
              colors: TileColors.primary(context),
              size: 32,
              radius: 12,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pilihan (pengganti dropdown) berbentuk pil selebar isinya, bukan kotak
/// penuh. Menu terbuka sebagai panel membulat dengan item berbentuk pil.
/// API-nya sengaja mirip [DropdownButtonFormField] supaya mudah dipasang.
class LedgaSelect<T> extends StatefulWidget {
  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final InputDecoration? decoration;
  final bool isExpanded;
  final String? Function(T?)? validator;
  final String? hint;

  const LedgaSelect({
    super.key,
    this.value,
    required this.items,
    required this.onChanged,
    this.decoration,
    this.isExpanded = false,
    this.validator,
    this.hint,
  });

  @override
  State<LedgaSelect<T>> createState() => _LedgaSelectState<T>();
}

class _LedgaSelectState<T> extends State<LedgaSelect<T>> {
  // Pilihan disimpan di sini (seperti DropdownButtonFormField), sehingga
  // tampilan tetap berubah walau layar induk tidak memanggil setState.
  T? _value;

  @override
  void initState() {
    super.initState();
    _value = _value;
  }

  @override
  void didUpdateWidget(LedgaSelect<T> old) {
    super.didUpdateWidget(old);
    if (old.value != _value) _value = _value;
  }

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final label = widget.decoration?.labelText;
    final helper = widget.decoration?.helperText;
    final enabled = widget.onChanged != null;

    return FormField<T>(
      initialValue: _value,
      validator: (_) => widget.validator?.call(_value),
      builder: (state) {
        DropdownMenuItem<T>? selected;
        for (final i in widget.items) {
          if (i.value == _value) {
            selected = i;
            break;
          }
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (label != null)
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 6),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: s.onSurfaceVariant,
                  ),
                ),
              ),
            MenuAnchor(
              alignmentOffset: const Offset(0, 6),
              style: MenuStyle(
                backgroundColor: WidgetStatePropertyAll(s.surfaceContainerHigh),
                surfaceTintColor:
                    const WidgetStatePropertyAll(Colors.transparent),
                elevation: const WidgetStatePropertyAll(8),
                shadowColor:
                    WidgetStatePropertyAll(Colors.black.withOpacity(0.25)),
                shape: WidgetStatePropertyAll(RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24))),
                padding: const WidgetStatePropertyAll(EdgeInsets.all(8)),
                minimumSize: const WidgetStatePropertyAll(Size(200, 0)),
              ),
              menuChildren: [
                for (final i in widget.items)
                  MenuItemButton(
                    onPressed: i.enabled
                        ? () {
                            setState(() => _value = i.value);
                            widget.onChanged?.call(i.value);
                            state.didChange(i.value);
                          }
                        : null,
                    trailingIcon: i.value == _value
                        ? LedgaIcon(LedgaIcons.check,
                            size: 18, color: s.onPrimaryContainer)
                        : null,
                    style: ButtonStyle(
                      shape: WidgetStatePropertyAll(RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16))),
                      backgroundColor: WidgetStatePropertyAll(
                          i.value == _value
                              ? s.primaryContainer
                              : Colors.transparent),
                      foregroundColor: WidgetStatePropertyAll(
                          i.value == _value
                              ? s.onPrimaryContainer
                              : s.onSurface),
                      padding: const WidgetStatePropertyAll(
                          EdgeInsets.symmetric(horizontal: 16, vertical: 12)),
                      overlayColor: WidgetStateProperty.resolveWith((states) {
                        if (states.contains(WidgetState.pressed)) {
                          return s.primary.withOpacity(0.16);
                        }
                        if (states.contains(WidgetState.hovered) ||
                            states.contains(WidgetState.focused)) {
                          return s.primary.withOpacity(0.10);
                        }
                        return null;
                      }),
                    ),
                    child: DefaultTextStyle.merge(
                      style: const TextStyle(fontWeight: FontWeight.w600),
                      child: i.child,
                    ),
                  ),
              ],
              builder: (context, controller, _) => HoverSurface(
                radius: 20,
                color: s.surfaceContainerHighest,
                onTap: enabled
                    ? () => controller.isOpen
                        ? controller.close()
                        : controller.open()
                    : null,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: DefaultTextStyle.merge(
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: enabled
                                ? s.onSurface
                                : s.onSurface.withOpacity(0.5),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          child: selected?.child ??
                              Text(
                                widget.hint ??
                                    widget.decoration?.hintText ??
                                    tr('Pilih', 'Select'),
                                style: TextStyle(color: s.onSurfaceVariant),
                              ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      LedgaIcon(LedgaIcons.chevronDown,
                          size: 18, color: s.onSurfaceVariant),
                    ],
                  ),
                ),
              ),
            ),
            if (state.hasError)
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 6),
                child: Text(state.errorText!,
                    style: TextStyle(fontSize: 12, color: s.error)),
              )
            else if (helper != null)
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 6),
                child: Text(helper,
                    style: TextStyle(fontSize: 12, color: s.onSurfaceVariant)),
              ),
          ],
        );
      },
    );
  }
}
