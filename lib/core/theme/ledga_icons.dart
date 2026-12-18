import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Set ikon Ledga: garis 2px dengan ujung bulat pada kanvas 24x24.
///
/// Isi tiap konstanta adalah elemen SVG-nya saja; [LedgaIcon] yang
/// membungkus dan mewarnainya sesuai tema.
class LedgaIcons {
  LedgaIcons._();

  static const home =
      '<path d="M4 11l8-7 8 7v8a1 1 0 0 1-1 1h-4v-6h-6v6H5a1 1 0 0 1-1-1z"/>';
  static const swap =
      '<path d="M7 4L3 8l4 4M3 8h14M17 20l4-4-4-4M21 16H7"/>';
  static const wallet =
      '<path d="M4 7a2 2 0 0 1 2-2h11v4M4 7v10a2 2 0 0 0 2 2h13a1 1 0 0 0 1-1v-8a1 1 0 0 0-1-1H6a2 2 0 0 1-2-2zM16 14h2"/>';
  static const trend = '<path d="M3 17l6-6 4 4 8-8M15 7h6v6"/>';
  static const settings = '<path d="M4 7h9M17 7h3M4 17h3M11 17h9M15 4v6M9 14v6"/>';
  static const plus = '<path d="M12 5v14M5 12h14"/>';
  static const eye =
      '<path d="M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7S2 12 2 12zM12 9.5a2.5 2.5 0 1 0 0 5 2.5 2.5 0 0 0 0-5z"/>';
  static const bell = '<path d="M6 16V11a6 6 0 0 1 12 0v5l1.5 2h-15zM10 21h4"/>';
  static const cup =
      '<path d="M5 8h12v6a5 5 0 0 1-5 5h-2a5 5 0 0 1-5-5zM17 10h1.5a2 2 0 0 1 0 4H17M8 3v2M12 3v2"/>';
  static const fuel =
      '<path d="M5 20V6a2 2 0 0 1 2-2h5a2 2 0 0 1 2 2v14M4 20h11M14 10h2a2 2 0 0 1 2 2v4a1.5 1.5 0 0 0 3 0V9l-3-3"/>';
  static const bowl =
      '<path d="M3 12h18a8 8 0 0 1-8 8h-2a8 8 0 0 1-8-8zM8 8c0-2 2-2 2-4M13 8c0-2 2-2 2-4"/>';
  static const bag = '<path d="M5 8h14l-1 12H6zM9 8V6a3 3 0 0 1 6 0v2"/>';
  static const down = '<path d="M12 5v14M6 13l6 6 6-6"/>';
  static const up = '<path d="M12 19V5M6 11l6-6 6 6"/>';
  static const minimize = '<path d="M6 12h12"/>';
  static const maximize = '<rect x="6" y="6" width="12" height="12" rx="3"/>';
  static const close = '<path d="M7 7l10 10M17 7L7 17"/>';
}

/// Menampilkan salah satu ikon dari [LedgaIcons].
class LedgaIcon extends StatelessWidget {
  final String markup;
  final double size;
  final Color? color;

  const LedgaIcon(this.markup, {super.key, this.size = 22, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ??
        IconTheme.of(context).color ??
        Theme.of(context).colorScheme.onSurface;
    return SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" '
      'fill="none" stroke="#000000" stroke-width="2" '
      'stroke-linecap="round" stroke-linejoin="round">$markup</svg>',
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(c, BlendMode.srcIn),
    );
  }
}
