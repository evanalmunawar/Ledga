import 'package:flutter/material.dart';

/// Papan angka PIN. [onSubmit] dipanggil saat digit terakhir dimasukkan dan
/// mengembalikan pesan kesalahan (atau null jika berhasil/lanjut).
/// Jika [disabledMessage] terisi, input diblokir dan pesan itu ditampilkan.
class PinPad extends StatefulWidget {
  final int length;
  final Future<String?> Function(String pin) onSubmit;
  final String? disabledMessage;

  /// Tombol di kiri-bawah (mis. ikon sidik jari); kosong jika null.
  final Widget? bottomLeft;

  const PinPad({
    super.key,
    this.length = 6,
    required this.onSubmit,
    this.disabledMessage,
    this.bottomLeft,
  });

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  String _pin = '';
  String? _error;
  bool _busy = false;

  bool get _blocked => _busy || widget.disabledMessage != null;

  Future<void> _digit(String d) async {
    if (_blocked || _pin.length >= widget.length) return;
    setState(() {
      _pin += d;
      _error = null;
    });
    if (_pin.length == widget.length) {
      _busy = true;
      final error = await widget.onSubmit(_pin);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _pin = '';
        _error = error;
      });
    }
  }

  void _backspace() {
    if (_blocked || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Widget _key(Widget child, VoidCallback? onTap) {
    return SizedBox(
      width: 80,
      height: 64,
      child: Center(
        child: InkResponse(
          onTap: onTap,
          radius: 36,
          child: SizedBox(width: 72, height: 56, child: Center(child: child)),
        ),
      ),
    );
  }

  Widget _digitKey(String d) => _key(
        Container(
          width: 68,
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            d,
            style: const TextStyle(
              fontFamily: 'BricolageGrotesque',
              fontSize: 26,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        _blocked ? null : () => _digit(d),
      );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final message = widget.disabledMessage ?? _error;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < widget.length; i++)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 8),
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < _pin.length ? scheme.primary : Colors.transparent,
                  border: Border.all(color: scheme.primary, width: 1.5),
                ),
              ),
          ],
        ),
        SizedBox(
          height: 44,
          child: Center(
            child: Text(
              message ?? '',
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.error, fontSize: 13),
            ),
          ),
        ),
        Opacity(
          opacity: widget.disabledMessage != null ? 0.4 : 1,
          child: Column(
            children: [
              for (final row in const [
                ['1', '2', '3'],
                ['4', '5', '6'],
                ['7', '8', '9'],
              ])
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [for (final d in row) _digitKey(d)],
                ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _key(widget.bottomLeft ?? const SizedBox.shrink(), null),
                  _digitKey('0'),
                  _key(
                    const Icon(Icons.backspace_outlined),
                    _blocked ? null : _backspace,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
