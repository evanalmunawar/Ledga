/// Pembaca teks PDF sederhana, murni Dart (tanpa paket tambahan).
///
/// Cukup untuk PDF mutasi bank yang berisi teks asli: membaca objek PDF,
/// aliran terkompresi Flate, peta font ToUnicode, lalu menyusun teks per
/// baris berdasarkan posisinya di halaman. Tidak mendukung PDF terenkripsi
/// (berpassword) atau hasil pindai berupa gambar; untuk keduanya hasilnya
/// dilaporkan apa adanya supaya pemanggil bisa menyarankan cara lain.
library;

import 'dart:convert';
import 'dart:io' show zlib;
import 'dart:math' as math;
import 'dart:typed_data';

class PdfTextResult {
  /// Teks semua halaman, dipisah penanda halaman.
  final String text;
  final int pages;

  /// PDF memakai enkripsi (mis. berpassword); isinya tidak bisa dibaca.
  final bool encrypted;

  const PdfTextResult({
    required this.text,
    required this.pages,
    required this.encrypted,
  });
}

/// Ekstrak teks dari [bytes] PDF. Tidak melempar: PDF rusak menghasilkan teks
/// kosong.
PdfTextResult extractPdfText(Uint8List bytes) {
  try {
    return _PdfReader(bytes).read();
  } catch (_) {
    return const PdfTextResult(text: '', pages: 0, encrypted: false);
  }
}

// ---------------------------------------------------------------- objek PDF

class _Name {
  final String v;

  const _Name(this.v);
}

class _Ref {
  final int num;

  const _Ref(this.num);
}

class _Str {
  final Uint8List bytes;

  const _Str(this.bytes);
}

class _Stream {
  final Map<String, Object?> dict;
  final Uint8List raw;

  const _Stream(this.dict, this.raw);
}

class _Op {
  final String v;

  const _Op(this.v);
}

bool _isWs(int c) =>
    c == 0 || c == 9 || c == 10 || c == 12 || c == 13 || c == 32;

bool _isDelim(int c) =>
    c == 0x28 ||
    c == 0x29 ||
    c == 0x3C ||
    c == 0x3E ||
    c == 0x5B ||
    c == 0x5D ||
    c == 0x7B ||
    c == 0x7D ||
    c == 0x2F ||
    c == 0x25;

class _Lexer {
  final Uint8List b;
  int pos;

  _Lexer(this.b, [this.pos = 0]);

  bool get eof => pos >= b.length;

  void skipWs() {
    while (pos < b.length) {
      final c = b[pos];
      if (_isWs(c)) {
        pos++;
      } else if (c == 0x25) {
        while (pos < b.length && b[pos] != 10 && b[pos] != 13) {
          pos++;
        }
      } else {
        break;
      }
    }
  }

  /// Baca satu token/objek. Operator dikembalikan sebagai [_Op].
  /// [allowRef] mengenali pola "n g R".
  Object? next({bool allowRef = true}) {
    skipWs();
    if (eof) return null;
    final c = b[pos];
    if (c == 0x2F) return _name();
    if (c == 0x28) return _literal();
    if (c == 0x3C) {
      if (pos + 1 < b.length && b[pos + 1] == 0x3C) {
        pos += 2;
        return _dict(allowRef);
      }
      return _hex();
    }
    if (c == 0x5B) {
      pos++;
      final out = <Object?>[];
      while (true) {
        skipWs();
        if (eof) break;
        if (b[pos] == 0x5D) {
          pos++;
          break;
        }
        final v = next(allowRef: allowRef);
        if (v is _Op && v.v == '\u0000eof') break;
        out.add(v);
      }
      return out;
    }
    if (c == 0x5D || c == 0x3E || c == 0x29 || c == 0x7B || c == 0x7D) {
      // Penutup liar: lewati.
      pos++;
      if (c == 0x3E && pos < b.length && b[pos] == 0x3E) pos++;
      return const _Op('');
    }
    final start = pos;
    while (pos < b.length && !_isWs(b[pos]) && !_isDelim(b[pos])) {
      pos++;
    }
    final word = String.fromCharCodes(b, start, pos);
    final n = _number(word);
    if (n != null) {
      if (allowRef && n is int && n >= 0) {
        final save = pos;
        skipWs();
        final s2 = pos;
        while (pos < b.length && b[pos] >= 0x30 && b[pos] <= 0x39) {
          pos++;
        }
        if (pos > s2) {
          skipWs();
          if (pos < b.length &&
              b[pos] == 0x52 &&
              (pos + 1 >= b.length ||
                  _isWs(b[pos + 1]) ||
                  _isDelim(b[pos + 1]))) {
            pos++;
            return _Ref(n);
          }
        }
        pos = save;
      }
      return n;
    }
    switch (word) {
      case 'true':
        return true;
      case 'false':
        return false;
      case 'null':
        return null;
    }
    return _Op(word);
  }

  num? _number(String w) {
    if (w.isEmpty) return null;
    final c = w.codeUnitAt(0);
    if (!((c >= 0x30 && c <= 0x39) || c == 0x2B || c == 0x2D || c == 0x2E)) {
      return null;
    }
    return int.tryParse(w) ?? double.tryParse(w);
  }

  _Name _name() {
    pos++;
    final sb = StringBuffer();
    while (pos < b.length && !_isWs(b[pos]) && !_isDelim(b[pos])) {
      if (b[pos] == 0x23 && pos + 2 < b.length) {
        final v = int.tryParse(String.fromCharCodes(b, pos + 1, pos + 3), radix: 16);
        if (v != null) {
          sb.writeCharCode(v);
          pos += 3;
          continue;
        }
      }
      sb.writeCharCode(b[pos]);
      pos++;
    }
    return _Name(sb.toString());
  }

  _Str _literal() {
    pos++;
    final out = <int>[];
    var depth = 1;
    while (pos < b.length) {
      final c = b[pos++];
      if (c == 0x5C) {
        if (pos >= b.length) break;
        final e = b[pos++];
        switch (e) {
          case 0x6E:
            out.add(10);
          case 0x72:
            out.add(13);
          case 0x74:
            out.add(9);
          case 0x62:
            out.add(8);
          case 0x66:
            out.add(12);
          case 10:
            break;
          case 13:
            if (pos < b.length && b[pos] == 10) pos++;
          default:
            if (e >= 0x30 && e <= 0x37) {
              var v = e - 0x30;
              for (var i = 0; i < 2; i++) {
                if (pos < b.length && b[pos] >= 0x30 && b[pos] <= 0x37) {
                  v = v * 8 + (b[pos++] - 0x30);
                } else {
                  break;
                }
              }
              out.add(v & 0xFF);
            } else {
              out.add(e);
            }
        }
      } else if (c == 0x28) {
        depth++;
        out.add(c);
      } else if (c == 0x29) {
        depth--;
        if (depth == 0) break;
        out.add(c);
      } else {
        out.add(c);
      }
    }
    return _Str(Uint8List.fromList(out));
  }

  _Str _hex() {
    pos++;
    final out = <int>[];
    int? hi;
    while (pos < b.length) {
      final c = b[pos++];
      if (c == 0x3E) break;
      final v = _hexVal(c);
      if (v < 0) continue;
      if (hi == null) {
        hi = v;
      } else {
        out.add(hi * 16 + v);
        hi = null;
      }
    }
    if (hi != null) out.add(hi * 16);
    return _Str(Uint8List.fromList(out));
  }

  int _hexVal(int c) {
    if (c >= 0x30 && c <= 0x39) return c - 0x30;
    if (c >= 0x41 && c <= 0x46) return c - 0x41 + 10;
    if (c >= 0x61 && c <= 0x66) return c - 0x61 + 10;
    return -1;
  }

  Map<String, Object?> _dict(bool allowRef) {
    final out = <String, Object?>{};
    while (true) {
      skipWs();
      if (eof) break;
      if (b[pos] == 0x3E) {
        pos++;
        if (pos < b.length && b[pos] == 0x3E) pos++;
        break;
      }
      final k = next(allowRef: false);
      if (k is! _Name) {
        continue;
      }
      out[k.v] = next(allowRef: allowRef);
    }
    return out;
  }
}

// -------------------------------------------------------------- pembaca PDF

class _Font {
  final bool twoByte;
  final Map<int, String>? toUnicode;

  /// Lebar glyph per kode, dalam seperseribu em.
  final Map<int, double> widths;
  final double defaultWidth;

  const _Font(
    this.twoByte,
    this.toUnicode, {
    this.widths = const {},
    this.defaultWidth = 500,
  });

  /// False bila teks font ini tidak bisa diterjemahkan (kode glyph mentah).
  bool get readable => toUnicode != null || !twoByte;

  /// Lebar teks [s] dalam satuan em.
  double advance(Uint8List s) {
    var sum = 0.0;
    if (twoByte) {
      for (var i = 0; i + 1 < s.length; i += 2) {
        sum += widths[(s[i] << 8) | s[i + 1]] ?? defaultWidth;
      }
    } else {
      for (final c in s) {
        sum += widths[c] ?? defaultWidth;
      }
    }
    return sum / 1000;
  }

  String decode(Uint8List s) {
    final sb = StringBuffer();
    final map = toUnicode;
    if (map == null) {
      if (twoByte) return '';
      for (final c in s) {
        sb.write(_cp1252(c));
      }
      return sb.toString();
    }
    if (twoByte) {
      for (var i = 0; i + 1 < s.length; i += 2) {
        sb.write(map[(s[i] << 8) | s[i + 1]] ?? '');
      }
    } else {
      for (final c in s) {
        sb.write(map[c] ?? (c >= 32 && c < 127 ? String.fromCharCode(c) : ''));
      }
    }
    return sb.toString();
  }
}

const _cp1252High = <int, String>{
  0x80: '€', 0x82: '‚', 0x83: 'ƒ', 0x84: '„', 0x85: '…', 0x86: '†', //
  0x87: '‡', 0x88: 'ˆ', 0x89: '‰', 0x8A: 'Š', 0x8B: '‹', 0x8C: 'Œ',
  0x8E: 'Ž', 0x91: '‘', 0x92: '’', 0x93: '“', 0x94: '”', 0x95: '•',
  0x96: '–', 0x97: '—', 0x98: '˜', 0x99: '™', 0x9A: 'š', 0x9B: '›',
  0x9C: 'œ', 0x9E: 'ž', 0x9F: 'Ÿ',
};

String _cp1252(int c) {
  if (c >= 0x80 && c <= 0x9F) return _cp1252High[c] ?? '';
  if (c < 32 && c != 9) return '';
  return String.fromCharCode(c);
}

class _Run {
  final double x;
  final double y;
  final double size;
  final double width;
  final String text;
  final int seq;

  const _Run(this.x, this.y, this.size, this.width, this.text, this.seq);
}

class _PdfReader {
  final Uint8List bytes;
  final Map<int, Object?> objs = {};
  final List<Map<String, Object?>> trailers = [];
  final Map<int, _Font?> _fontCache = {};
  int _seq = 0;

  _PdfReader(this.bytes);

  PdfTextResult read() {
    _scanObjects();
    _readObjectStreams();
    final encrypted = trailers.any((t) => t.containsKey('Encrypt'));
    if (encrypted) {
      return const PdfTextResult(text: '', pages: 0, encrypted: true);
    }
    final pages = _pages();
    final sb = StringBuffer();
    var n = 0;
    for (final page in pages) {
      n++;
      final text = _pageText(page);
      if (text.trim().isEmpty) continue;
      if (sb.isNotEmpty) sb.write('\n\n');
      sb.write('--- halaman $n ---\n');
      sb.write(text.trim());
    }
    return PdfTextResult(text: sb.toString(), pages: pages.length, encrypted: false);
  }

  // ---- membaca objek ----

  void _scanObjects() {
    final src = latin1.decode(bytes);
    final re = RegExp(r'(\d+)[ \t\r\n]+(\d+)[ \t\r\n]+obj\b');
    var from = 0;
    while (from < src.length) {
      final it = re.allMatches(src, from).iterator;
      if (!it.moveNext()) break;
      final m = it.current;
      final num = int.parse(m.group(1)!);
      final lx = _Lexer(bytes, m.end);
      Object? value;
      try {
        value = lx.next();
      } catch (_) {
        from = m.end;
        continue;
      }
      var end = lx.pos;
      if (value is Map<String, Object?>) {
        lx.skipWs();
        if (_startsWith(lx.pos, 'stream')) {
          var s = lx.pos + 6;
          if (s < bytes.length && bytes[s] == 13) s++;
          if (s < bytes.length && bytes[s] == 10) s++;
          final len = value['Length'];
          int? exact;
          if (len is int && s + len <= bytes.length) {
            var t = s + len;
            while (t < bytes.length && _isWs(bytes[t])) {
              t++;
            }
            if (_startsWith(t, 'endstream')) exact = s + len;
          }
          int stop;
          if (exact != null) {
            stop = exact;
          } else {
            final k = src.indexOf('endstream', s);
            stop = k < 0 ? bytes.length : k;
            // Buang akhir baris sebelum endstream.
            while (stop > s && (bytes[stop - 1] == 10 || bytes[stop - 1] == 13)) {
              stop--;
            }
          }
          value = _Stream(value, Uint8List.sublistView(bytes, s, stop));
          end = stop;
        } else if (value.containsKey('Encrypt') || value['Type'] is _Name &&
            (value['Type'] as _Name).v == 'XRef') {
          trailers.add(value);
        }
      }
      objs[num] = value;
      from = end > m.end ? end : m.end;
    }
    // Kamus trailer klasik.
    var t = 0;
    final tre = RegExp(r'trailer\s*<<');
    while (true) {
      final it = tre.allMatches(src, t).iterator;
      if (!it.moveNext()) break;
      final m = it.current;
      final v = _Lexer(bytes, m.end - 2).next();
      if (v is Map<String, Object?>) trailers.add(v);
      t = m.end;
    }
    for (final v in objs.values) {
      if (v is _Stream && v.dict['Type'] is _Name) {
        if ((v.dict['Type'] as _Name).v == 'XRef') trailers.add(v.dict);
      }
    }
  }

  bool _startsWith(int at, String s) {
    if (at + s.length > bytes.length) return false;
    for (var i = 0; i < s.length; i++) {
      if (bytes[at + i] != s.codeUnitAt(i)) return false;
    }
    return true;
  }

  void _readObjectStreams() {
    final streams = <_Stream>[
      for (final v in objs.values)
        if (v is _Stream &&
            v.dict['Type'] is _Name &&
            (v.dict['Type'] as _Name).v == 'ObjStm')
          v,
    ];
    for (final st in streams) {
      final data = _decode(st);
      final n = st.dict['N'];
      final first = st.dict['First'];
      if (data == null || n is! int || first is! int) continue;
      final head = _Lexer(data);
      final nums = <int>[];
      final offs = <int>[];
      for (var i = 0; i < n; i++) {
        final a = head.next(allowRef: false);
        final o = head.next(allowRef: false);
        if (a is int && o is int) {
          nums.add(a);
          offs.add(o);
        }
      }
      for (var i = 0; i < nums.length; i++) {
        final lx = _Lexer(data, first + offs[i]);
        try {
          objs.putIfAbsent(nums[i], () => lx.next());
        } catch (_) {
          // Objek rusak dilewati.
        }
      }
    }
  }

  Uint8List? _decode(_Stream s) {
    var filters = _resolve(s.dict['Filter']);
    if (filters == null) return s.raw;
    final list = filters is List ? filters : [filters];
    var data = s.raw;
    for (final f in list) {
      final name = _resolve(f);
      if (name is! _Name) return null;
      if (name.v == 'FlateDecode' || name.v == 'Fl') {
        try {
          data = Uint8List.fromList(zlib.decode(data));
        } catch (_) {
          return null;
        }
      } else if (name.v == 'ASCII85Decode' || name.v == 'A85') {
        data = _ascii85(data);
      } else if (name.v == 'ASCIIHexDecode') {
        data = (_Lexer(Uint8List.fromList([0x3C, ...data, 0x3E])).next() as _Str).bytes;
      } else {
        return null;
      }
    }
    return data;
  }

  Uint8List _ascii85(Uint8List src) {
    final out = <int>[];
    final group = <int>[];
    void flush(int n) {
      var v = 0;
      for (var i = 0; i < 5; i++) {
        v = v * 85 + (i < group.length ? group[i] : 84);
      }
      final bytes4 = [(v >> 24) & 255, (v >> 16) & 255, (v >> 8) & 255, v & 255];
      out.addAll(bytes4.sublist(0, n));
    }

    var i = 0;
    if (src.length >= 2 && src[0] == 0x3C && src[1] == 0x7E) i = 2;
    for (; i < src.length; i++) {
      final c = src[i];
      if (_isWs(c)) continue;
      if (c == 0x7E) break;
      if (c == 0x7A && group.isEmpty) {
        out.addAll(const [0, 0, 0, 0]);
        continue;
      }
      if (c < 0x21 || c > 0x75) continue;
      group.add(c - 0x21);
      if (group.length == 5) {
        flush(4);
        group.clear();
      }
    }
    if (group.length > 1) flush(group.length - 1);
    return Uint8List.fromList(out);
  }

  Object? _resolve(Object? v) {
    var x = v;
    for (var i = 0; i < 20 && x is _Ref; i++) {
      x = objs[x.num];
    }
    return x;
  }

  Map<String, Object?>? _dictOf(Object? v) {
    final r = _resolve(v);
    if (r is Map<String, Object?>) return r;
    if (r is _Stream) return r.dict;
    return null;
  }

  // ---- halaman ----

  List<Map<String, Object?>> _pages() {
    Map<String, Object?>? root;
    for (final t in trailers) {
      final r = _dictOf(t['Root']);
      if (r != null) root = r;
    }
    root ??= objs.values
        .whereType<Map<String, Object?>>()
        .where((d) => d['Type'] is _Name && (d['Type'] as _Name).v == 'Catalog')
        .firstOrNull;
    final out = <Map<String, Object?>>[];
    final seen = <Map<String, Object?>>{};
    void walk(Map<String, Object?> node, Map<String, Object?>? res, int depth) {
      if (depth > 30 || !seen.add(node)) return;
      final r = node['Resources'] ?? res;
      final type = node['Type'];
      final kids = _resolve(node['Kids']);
      if (kids is List) {
        for (final k in kids) {
          final d = _dictOf(k);
          if (d != null) walk(d, _dictOf(r) ?? res, depth + 1);
        }
      } else if (type is _Name && type.v == 'Page' || node.containsKey('Contents')) {
        out.add({...node, 'Resources': r});
      }
    }

    final pagesRoot = root == null ? null : _dictOf(root['Pages']);
    if (pagesRoot != null) walk(pagesRoot, null, 0);
    if (out.isEmpty) {
      final keys = objs.keys.toList()..sort();
      for (final k in keys) {
        final v = objs[k];
        if (v is Map<String, Object?> &&
            v['Type'] is _Name &&
            (v['Type'] as _Name).v == 'Page') {
          out.add(v);
        }
      }
    }
    return out;
  }

  String _pageText(Map<String, Object?> page) {
    final contents = _resolve(page['Contents']);
    final parts = contents is List ? contents : [contents];
    final buf = BytesBuilder();
    for (final p in parts) {
      final s = _resolve(p);
      if (s is _Stream) {
        final d = _decode(s);
        if (d != null) {
          buf.add(d);
          buf.addByte(10);
        }
      }
    }
    final runs = <_Run>[];
    _interpret(buf.toBytes(), _dictOf(page['Resources']), const [1, 0, 0, 1, 0, 0], runs, 0);
    return _layout(runs);
  }

  _Font? _fontFor(Map<String, Object?>? res, String name) {
    final fonts = _dictOf(res?['Font']);
    if (fonts == null) return null;
    final ref = fonts[name];
    final key = ref is _Ref ? ref.num : ref.hashCode;
    if (_fontCache.containsKey(key)) return _fontCache[key];
    final d = _dictOf(ref);
    _Font? font;
    if (d != null) {
      final sub = d['Subtype'];
      final enc = _resolve(d['Encoding']);
      final two = (sub is _Name && sub.v == 'Type0') ||
          (enc is _Name && enc.v.startsWith('Identity'));
      Map<int, String>? map;
      final tu = _resolve(d['ToUnicode']);
      if (tu is _Stream) {
        final data = _decode(tu);
        if (data != null) map = _parseCMap(data);
      }
      final widths = <int, double>{};
      var dw = 500.0;
      if (sub is _Name && sub.v == 'Type0') {
        final desc = _resolve(d['DescendantFonts']);
        final first = desc is List && desc.isNotEmpty ? _dictOf(desc.first) : null;
        if (first != null) {
          final dwv = _resolve(first['DW']);
          dw = dwv is num ? dwv.toDouble() : 1000;
          final wa = _resolve(first['W']);
          if (wa is List) {
            var i = 0;
            while (i < wa.length) {
              final c = _resolve(wa[i]);
              final nx = i + 1 < wa.length ? _resolve(wa[i + 1]) : null;
              if (c is int && nx is List) {
                for (var k = 0; k < nx.length; k++) {
                  final v = _resolve(nx[k]);
                  if (v is num) widths[c + k] = v.toDouble();
                }
                i += 2;
              } else if (c is int && nx is int && i + 2 < wa.length) {
                final v = _resolve(wa[i + 2]);
                if (v is num && nx - c < 0x10000) {
                  for (var k = c; k <= nx; k++) {
                    widths[k] = v.toDouble();
                  }
                }
                i += 3;
              } else {
                i++;
              }
            }
          }
        }
      } else {
        final fc = _resolve(d['FirstChar']);
        final ws = _resolve(d['Widths']);
        if (fc is int && ws is List) {
          for (var k = 0; k < ws.length; k++) {
            final v = _resolve(ws[k]);
            if (v is num) widths[fc + k] = v.toDouble();
          }
        }
      }
      font = _Font(two, map, widths: widths, defaultWidth: dw);
    }
    _fontCache[key] = font;
    return font;
  }

  Map<int, String> _parseCMap(Uint8List data) {
    final text = latin1.decode(data);
    final map = <int, String>{};
    String uni(String hex) {
      final units = <int>[];
      for (var i = 0; i + 3 < hex.length + 1 && i + 4 <= hex.length; i += 4) {
        units.add(int.parse(hex.substring(i, i + 4), radix: 16));
      }
      if (hex.length == 2) return String.fromCharCode(int.parse(hex, radix: 16));
      return String.fromCharCodes(units);
    }

    final chars = RegExp(r'beginbfchar(.*?)endbfchar', dotAll: true);
    final pair = RegExp(r'<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]*)>');
    for (final b in chars.allMatches(text)) {
      for (final p in pair.allMatches(b.group(1)!)) {
        map[int.parse(p.group(1)!, radix: 16)] = uni(p.group(2)!);
      }
    }
    final ranges = RegExp(r'beginbfrange(.*?)endbfrange', dotAll: true);
    final one = RegExp(r'<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>\s*(<[0-9A-Fa-f]*>|\[[^\]]*\])');
    final hexes = RegExp(r'<([0-9A-Fa-f]*)>');
    for (final b in ranges.allMatches(text)) {
      for (final r in one.allMatches(b.group(1)!)) {
        final lo = int.parse(r.group(1)!, radix: 16);
        final hi = int.parse(r.group(2)!, radix: 16);
        final dst = r.group(3)!;
        if (hi < lo || hi - lo > 0xFFFF) continue;
        if (dst.startsWith('[')) {
          var i = lo;
          for (final h in hexes.allMatches(dst)) {
            if (i > hi) break;
            map[i++] = uni(h.group(1)!);
          }
        } else {
          final h = hexes.firstMatch(dst)!.group(1)!;
          final base = uni(h);
          if (base.isEmpty) continue;
          final last = base.codeUnitAt(base.length - 1);
          final prefix = base.substring(0, base.length - 1);
          for (var i = lo; i <= hi; i++) {
            map[i] = prefix + String.fromCharCode(last + (i - lo));
          }
        }
      }
    }
    return map;
  }

  // ---- interpreter konten ----

  List<double> _mul(List<double> a, List<double> b) => [
        a[0] * b[0] + a[1] * b[2],
        a[0] * b[1] + a[1] * b[3],
        a[2] * b[0] + a[3] * b[2],
        a[2] * b[1] + a[3] * b[3],
        a[4] * b[0] + a[5] * b[2] + b[4],
        a[4] * b[1] + a[5] * b[3] + b[5],
      ];

  void _interpret(
    Uint8List data,
    Map<String, Object?>? res,
    List<num> base,
    List<_Run> out,
    int depth,
  ) {
    final lx = _Lexer(data);
    final stack = <Object?>[];
    var ctm = [for (final n in base) n.toDouble()];
    final saved = <List<double>>[];
    var tm = <double>[1, 0, 0, 1, 0, 0];
    var tlm = <double>[1, 0, 0, 1, 0, 0];
    double leading = 0;
    double size = 10;
    _Font? font;

    double d(int i) {
      final v = i < stack.length ? stack[i] : 0;
      return v is num ? v.toDouble() : 0;
    }

    void emitText(String text, double em) {
      final m = _mul(tm, ctm);
      final scale = m[0] * m[0] + m[1] * m[1];
      final unit = scale <= 0 ? 1.0 : math.sqrt(scale);
      final sz = size * unit;
      out.add(_Run(m[4], m[5], sz <= 0 ? 10 : sz, em * sz, text, _seq++));
      // Geser posisi teks agar potongan berikutnya tidak menumpuk.
      final adv = em * size;
      tm = [tm[0], tm[1], tm[2], tm[3], tm[4] + adv * tm[0], tm[5] + adv * tm[1]];
    }

    void show(Object? v) {
      final f = font;
      if (v is! _Str || f == null || !f.readable) return;
      final text = f.decode(v.bytes);
      if (text.isNotEmpty) emitText(text, f.advance(v.bytes));
    }

    var guard = 0;
    while (!lx.eof && guard++ < 2000000) {
      final t = lx.next();
      if (t is! _Op) {
        stack.add(t);
        if (stack.length > 64) stack.removeAt(0);
        continue;
      }
      switch (t.v) {
        case 'q':
          saved.add(List<double>.of(ctm));
        case 'Q':
          if (saved.isNotEmpty) ctm = saved.removeLast();
        case 'cm':
          if (stack.length >= 6) {
            final off = stack.length - 6;
            ctm = _mul([for (var i = 0; i < 6; i++) d(off + i)], ctm);
          }
        case 'BT':
          tm = [1, 0, 0, 1, 0, 0];
          tlm = [1, 0, 0, 1, 0, 0];
        case 'Tf':
          if (stack.length >= 2) {
            final n = stack[stack.length - 2];
            final s = stack[stack.length - 1];
            if (n is _Name) font = _fontFor(res, n.v);
            if (s is num) size = s.toDouble();
          }
        case 'TL':
          leading = d(stack.length - 1);
        case 'Td':
          if (stack.length >= 2) {
            tlm = _mul([1, 0, 0, 1, d(stack.length - 2), d(stack.length - 1)], tlm);
            tm = List<double>.of(tlm);
          }
        case 'TD':
          if (stack.length >= 2) {
            leading = -d(stack.length - 1);
            tlm = _mul([1, 0, 0, 1, d(stack.length - 2), d(stack.length - 1)], tlm);
            tm = List<double>.of(tlm);
          }
        case 'Tm':
          if (stack.length >= 6) {
            final off = stack.length - 6;
            tlm = [for (var i = 0; i < 6; i++) d(off + i)];
            tm = List<double>.of(tlm);
          }
        case 'T*':
          tlm = _mul([1, 0, 0, 1, 0, -leading], tlm);
          tm = List<double>.of(tlm);
        case 'Tj':
          if (stack.isNotEmpty) show(stack.last);
        case "'":
          tlm = _mul([1, 0, 0, 1, 0, -leading], tlm);
          tm = List<double>.of(tlm);
          if (stack.isNotEmpty) show(stack.last);
        case '"':
          tlm = _mul([1, 0, 0, 1, 0, -leading], tlm);
          tm = List<double>.of(tlm);
          if (stack.isNotEmpty) show(stack.last);
        case 'TJ':
          final f = font;
          if (stack.isNotEmpty && stack.last is List && f != null && f.readable) {
            // Gabungkan potongan dalam satu run; kerning besar jadi spasi.
            final text = StringBuffer();
            var em = 0.0;
            for (final e in stack.last as List) {
              if (e is _Str) {
                text.write(f.decode(e.bytes));
                em += f.advance(e.bytes);
              } else if (e is num) {
                em -= e / 1000;
                if (e < -250) text.write(' ');
              }
            }
            final joined = text.toString();
            if (joined.trim().isNotEmpty) emitText(joined, em);
          }
        case 'Do':
          if (depth < 4 && stack.isNotEmpty && stack.last is _Name) {
            final xo = _dictOf(res?['XObject']);
            final ref = xo?[(stack.last as _Name).v];
            final form = _resolve(ref);
            if (form is _Stream &&
                form.dict['Subtype'] is _Name &&
                (form.dict['Subtype'] as _Name).v == 'Form') {
              final fd = _decode(form);
              if (fd != null) {
                final mat = _resolve(form.dict['Matrix']);
                final fm = mat is List && mat.length == 6
                    ? [for (final x in mat) x is num ? x.toDouble() : 0.0]
                    : <double>[1, 0, 0, 1, 0, 0];
                _interpret(fd, _dictOf(form.dict['Resources']) ?? res,
                    _mul(fm, ctm), out, depth + 1);
              }
            }
          }
        case 'BI':
          // Gambar sebaris: lompat sampai EI.
          while (!lx.eof) {
            final k = lx.next(allowRef: false);
            if (k is _Op && k.v == 'ID') {
              while (lx.pos + 2 < data.length) {
                if (_isWs(data[lx.pos]) &&
                    data[lx.pos + 1] == 0x45 &&
                    data[lx.pos + 2] == 0x49 &&
                    (lx.pos + 3 >= data.length || _isWs(data[lx.pos + 3]))) {
                  lx.pos += 3;
                  break;
                }
                lx.pos++;
              }
              break;
            }
          }
      }
      stack.clear();
    }
  }

  // ---- susun baris ----

  String _layout(List<_Run> runs) {
    if (runs.isEmpty) return '';
    final sorted = List<_Run>.of(runs)
      ..sort((a, b) {
        final c = b.y.compareTo(a.y);
        return c != 0 ? c : a.seq.compareTo(b.seq);
      });
    final rows = <List<_Run>>[];
    for (final r in sorted) {
      if (rows.isNotEmpty) {
        final ref = rows.last.first;
        final tol = (ref.size < r.size ? ref.size : r.size) * 0.45;
        if ((ref.y - r.y).abs() <= (tol < 2 ? 2 : tol)) {
          rows.last.add(r);
          continue;
        }
      }
      rows.add([r]);
    }
    final lines = <String>[];
    for (final row in rows) {
      row.sort((a, b) {
        final c = a.x.compareTo(b.x);
        return c != 0 ? c : a.seq.compareTo(b.seq);
      });
      final sb = StringBuffer();
      _Run? prev;
      for (final r in row) {
        if (prev != null) {
          final gap = r.x - (prev.x + prev.width);
          if (gap > r.size * 0.5) {
            sb.write(' | ');
          } else if (gap > r.size * 0.08 &&
              !sb.toString().endsWith(' ') &&
              !r.text.startsWith(' ')) {
            sb.write(' ');
          }
        }
        sb.write(r.text);
        prev = r;
      }
      final line = sb.toString().replaceAll(RegExp(r'[ \t]+'), ' ').trim();
      if (line.isNotEmpty) lines.add(line);
    }
    return lines.join('\n');
  }
}
