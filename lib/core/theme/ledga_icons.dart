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
  static const eyeOff =
      '<path d="M3 3l18 18M10.6 5.1A10 10 0 0 1 12 5c6.5 0 10 7 10 7a17 17 0 0 1-3.2 4.1M6.1 6.1C3.6 7.9 2 12 2 12s3.5 7 10 7c1.7 0 3.2-.4 4.5-1.1M9.9 9.9a3 3 0 0 0 4.2 4.2"/>';
  static const card =
      '<rect x="3" y="6" width="18" height="13" rx="3"/><path d="M3 10.5h18M7 15h3"/>';
  static const pie =
      '<path d="M21 12a9 9 0 1 1-9-9v9z"/><path d="M15 3.6A9 9 0 0 1 20.4 9H15z"/>';
  static const receipt = '<path d="M6 3h12v18l-3-2-3 2-3-2-3 2zM9 8h6M9 12h6"/>';
  static const car =
      '<path d="M5 17v-6l2-5h10l2 5v6M3 17h18M5 11h14M8 14h.01M16 14h.01"/>';
  static const medical =
      '<path d="M4 8h16v11H4zM9 8V5h6v3M12 11v5M9.5 13.5h5"/>';
  static const movie =
      '<path d="M4 6h16v12H4zM8 6v12M16 6v12M4 10h4M16 10h4M4 14h4M16 14h4"/>';
  static const school =
      '<path d="M2 9l10-5 10 5-10 5zM6 11.5V16c0 1.5 3 3 6 3s6-1.5 6-3v-4.5M22 9v6"/>';
  static const category = '<path d="M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z"/>';
  static const work =
      '<path d="M4 8h16v11H4zM9 8V6a1 1 0 0 1 1-1h4a1 1 0 0 1 1 1v2M4 13h16"/>';
  static const gift =
      '<path d="M4 11h16v9H4zM3 8h18v3H3zM12 8v12M12 8c-1-3-4-3-4-1s2 1 4 1zM12 8c1-3 4-3 4-1s-2 1-4 1z"/>';
  static const store =
      '<path d="M4 9l1-5h14l1 5M4 9v11h16V9M4 9a2.7 2.7 0 0 0 5.3 0 2.7 2.7 0 0 0 5.4 0A2.7 2.7 0 0 0 20 9M10 20v-5h4v5"/>';
  static const bank =
      '<path d="M3 10l9-6 9 6M5 10v8M9.5 10v8M14.5 10v8M19 10v8M3 20h18"/>';
  static const payments =
      '<rect x="3" y="7" width="18" height="10" rx="2"/><path d="M12 9.5a2.5 2.5 0 1 0 0 5 2.5 2.5 0 0 0 0-5zM6 12h.01M18 12h.01"/>';
  static const coins =
      '<path d="M12 5c4.4 0 8 1.3 8 3s-3.6 3-8 3-8-1.3-8-3 3.6-3 8-3zM4 8v4c0 1.7 3.6 3 8 3s8-1.3 8-3V8M4 12v4c0 1.7 3.6 3 8 3s8-1.3 8-3v-4"/>';
  static const clock = '<path d="M12 7v5l3 2M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18z"/>';
  static const copy = '<path d="M9 9h10v10H9zM5 15V5h10"/>';
  static const chevronDown = '<path d="M6 9l6 6 6-6"/>';
  static const chevronUp = '<path d="M6 15l6-6 6 6"/>';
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
