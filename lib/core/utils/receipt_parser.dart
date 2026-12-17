/// Hasil penguraian teks struk/bukti transaksi hasil OCR.
///
/// Semua field opsional: yang tidak ditemukan dibiarkan null supaya form
/// tidak menimpa isian pengguna dengan tebakan kosong.
class ParsedReceipt {
  final double? amount;

  /// True bila jumlah tidak ditemukan lewat kata kunci (TOTAL, dll.) dan
  /// hanya ditebak dari angka terbesar. UI menandainya agar dicek ulang.
  final bool amountGuessed;

  /// Tanggal (tanpa jam). Jam ada di [hour]/[minute] bila terbaca.
  final DateTime? date;
  final int? hour;
  final int? minute;

  final String? merchant;
  final String? externalId;
  final String? referenceNumber;
  final String? terminalId;
  final String? acquirer;
  final String? fromName;
  final String? fundSource;
  final String? merchantPan;
  final String? customerPan;
  final double? fee;
  final List<MapEntry<String, String>> extra;

  const ParsedReceipt({
    this.amount,
    this.amountGuessed = false,
    this.date,
    this.hour,
    this.minute,
    this.merchant,
    this.externalId,
    this.referenceNumber,
    this.terminalId,
    this.acquirer,
    this.fromName,
    this.fundSource,
    this.merchantPan,
    this.customerPan,
    this.fee,
    this.extra = const [],
  });

  /// Jumlah field yang berhasil diisi; dipakai untuk memilih hasil terbaik.
  int get filledCount =>
      [
        amount,
        date,
        merchant,
        externalId,
        referenceNumber,
        terminalId,
        acquirer,
        fromName,
        fundSource,
        merchantPan,
        customerPan,
        fee,
      ].where((e) => e != null).length +
      extra.length;

  bool get isEmpty => filledCount == 0;

  /// True bila ada field detail (selain jumlah/tanggal/merchant).
  bool get hasDetail =>
      externalId != null ||
      referenceNumber != null ||
      terminalId != null ||
      acquirer != null ||
      fromName != null ||
      fundSource != null ||
      merchantPan != null ||
      customerPan != null ||
      fee != null ||
      extra.isNotEmpty;
}

/// Mengurai teks mentah struk (kasir minimarket, restoran, slip EDC, QRIS,
/// screenshot m-banking/e-wallet) menjadi [ParsedReceipt].
///
/// Murni heuristik berbasis kata kunci Indonesia/Inggris, tanpa jaringan.
/// Hasilnya selalu perlu dicek pengguna: OCR bisa salah baca.
class ReceiptParser {
  ReceiptParser._();

  // ---------------------------------------------------------------- Angka

  /// Satu angka uang: "1.234.567", "1.234.567,00", "1,234.50", "25000".
  static final RegExp _money = RegExp(
    r'(?<![\d.,])(?:\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{1,2})?|\d+(?:[.,]\d{1,2})?)(?!\d)',
  );

  static final RegExp _numericOnly = RegExp(
    r'^[^A-Za-z0-9]*(?:rp\.?\s*)?[\d.,\s]+[^A-Za-z0-9]*$',
    caseSensitive: false,
  );

  /// Mengubah teks angka gaya Indonesia/Inggris menjadi double.
  /// Satu pemisah diikuti tepat 3 digit dianggap pemisah ribuan
  /// ("2.500" = 2500), karena itu yang lazim di struk rupiah.
  static double? parseAmount(String raw) {
    var s = raw.replaceAll(RegExp(r'[^0-9.,]'), '');
    if (s.isEmpty) return null;
    final lastDot = s.lastIndexOf('.');
    final lastComma = s.lastIndexOf(',');
    String intPart = s;
    String frac = '';
    if (lastDot >= 0 && lastComma >= 0) {
      final last = lastDot > lastComma ? lastDot : lastComma;
      final tail = s.substring(last + 1);
      if (tail.length <= 2) {
        intPart = s.substring(0, last);
        frac = tail;
      }
    } else if (lastDot >= 0 || lastComma >= 0) {
      final sep = lastDot >= 0 ? '.' : ',';
      final count = sep.allMatches(s).length;
      final last = s.lastIndexOf(sep);
      final tail = s.substring(last + 1);
      if (count == 1 && tail.length <= 2) {
        intPart = s.substring(0, last);
        frac = tail;
      }
    }
    intPart = intPart.replaceAll(RegExp(r'[.,]'), '');
    if (intPart.isEmpty) intPart = '0';
    final v = double.tryParse(frac.isEmpty ? intPart : '$intPart.$frac');
    if (v == null || v <= 0 || v >= 1e12) return null;
    return v;
  }

  static final RegExp _tier3 = RegExp(
    r'grand\s*total|total\s*(bayar|tagihan|pembayaran|akhir|transaksi|pembelian|belanja|amount)|jumlah\s*(bayar|tagihan|transfer|pembayaran)|nominal\s*(transfer|pembayaran|transaksi)|amount\s*due|harus\s*dibayar|net\s*total|netto',
    caseSensitive: false,
  );
  static final RegExp _tier2 = RegExp(
    r'\b(total|nominal|jumlah|amount|sale|tagihan)\b',
    caseSensitive: false,
  );
  static final RegExp _excluded = RegExp(
    r'sub\s*-?\s*total|item|qty|diskon|discount|hemat|potongan|kembali|change|tunai|cash|ppn|pajak|\btax\b|dpp|service|servis|point|poin|saldo|balance|bonus|biaya|fee|admin',
    caseSensitive: false,
  );
  static final RegExp _fallbackExcluded = RegExp(
    r'kembali|change|tunai|cash|saldo|balance|diskon|discount|hemat|potongan|ppn|pajak|\btax\b|poin|point|biaya|fee|admin|npwp|telp|tlp|phone|\bhp\b',
    caseSensitive: false,
  );

  static List<String> _lines(String text) => text
      .split(RegExp(r'\r?\n'))
      .map((l) => l.replaceAll(RegExp(r'[ \t]+'), ' ').trim())
      .where((l) => l.isNotEmpty)
      .toList();

  static String _labelOf(String line) => line
      .replaceAll(RegExp(r'\([^)]*\)'), ' ')
      .replaceAll(_money, ' ')
      .replaceAll(RegExp(r'\brp\b\.?', caseSensitive: false), ' ');

  /// Angka terakhir pada sebuah baris (jumlah biasanya paling kanan).
  static double? _lastAmountIn(String line) {
    double? found;
    for (final m in _money.allMatches(line)) {
      final v = parseAmount(m.group(0)!);
      if (v != null) found = v;
    }
    return found;
  }

  static bool _hasDigit(String s) => RegExp(r'\d').hasMatch(s);

  /// Nilai untuk baris label tanpa angka. OCR kadang memisahkan kolom label
  /// dan kolom nilai: label berurutan dulu, lalu angka berurutan. Label ke-n
  /// dalam deretan label dipasangkan dengan angka ke-n.
  static double? _valueForLabelOnly(List<String> lines, int i) {
    var start = i;
    while (start > 0 && !_hasDigit(lines[start - 1])) {
      start--;
    }
    var end = i;
    while (end < lines.length && !_hasDigit(lines[end])) {
      end++;
    }
    var nums = 0;
    while (end + nums < lines.length &&
        _numericOnly.hasMatch(lines[end + nums])) {
      nums++;
    }
    if (nums == 0) return null;
    // Label lebih banyak dari angka berarti ada judul/header di awal deretan
    // (mis. nama toko): rapatkan ke akhir. Selain itu rapatkan ke awal.
    final labels = end - start;
    final offset = labels > nums ? labels - nums : 0;
    final k = (i - start) - offset;
    if (k < 0 || k >= nums) return null;
    return _lastAmountIn(lines[end + k]);
  }

  static (double?, bool) _findAmount(List<String> lines) {
    double? best3;
    double? best2;
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final label = _labelOf(line);
      final is3 = _tier3.hasMatch(label);
      final is2 = !is3 && _tier2.hasMatch(label);
      if (!is3 && !is2) continue;
      if (_excluded.hasMatch(label)) continue;
      final v = _hasDigit(line)
          ? _lastAmountIn(line)
          : _valueForLabelOnly(lines, i);
      if (v == null) continue;
      if (is3) {
        best3 = v;
      } else {
        best2 = v;
      }
    }
    final hit = best3 ?? best2;
    if (hit != null) return (hit, false);

    // Tanpa kata kunci: angka terbesar yang tampak seperti uang.
    double? withRp;
    double? withSep;
    for (final line in lines) {
      if (_fallbackExcluded.hasMatch(line)) continue;
      if (_dateRe.hasMatch(line) || _isoDateRe.hasMatch(line)) continue;
      final hasRp =
          RegExp(r'\brp\b\.?\s*\d', caseSensitive: false).hasMatch(line) ||
          RegExp(r'rp\.?\d', caseSensitive: false).hasMatch(line);
      for (final m in _money.allMatches(line)) {
        final raw = m.group(0)!;
        final v = parseAmount(raw);
        if (v == null) continue;
        if (hasRp) {
          if (withRp == null || v > withRp) withRp = v;
        } else if (RegExp(r'[.,]\d{3}').hasMatch(raw)) {
          if (withSep == null || v > withSep) withSep = v;
        }
      }
    }
    final guess = withRp ?? withSep;
    return (guess, guess != null);
  }

  // -------------------------------------------------------------- Tanggal

  static const _months = <String, int>{
    'jan': 1,
    'januari': 1,
    'january': 1,
    'feb': 2,
    'februari': 2,
    'february': 2,
    'pebruari': 2,
    'mar': 3,
    'maret': 3,
    'march': 3,
    'apr': 4,
    'april': 4,
    'mei': 5,
    'may': 5,
    'jun': 6,
    'juni': 6,
    'june': 6,
    'jul': 7,
    'juli': 7,
    'july': 7,
    'agu': 8,
    'agt': 8,
    'agus': 8,
    'agustus': 8,
    'aug': 8,
    'august': 8,
    'sep': 9,
    'sept': 9,
    'september': 9,
    'okt': 10,
    'oct': 10,
    'oktober': 10,
    'october': 10,
    'nov': 11,
    'nop': 11,
    'november': 11,
    'nopember': 11,
    'des': 12,
    'dec': 12,
    'desember': 12,
    'december': 12,
  };

  static final RegExp _dateRe = RegExp(
    r'(?<!\d)(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{4}|\d{2})(?!\d)',
  );
  static final RegExp _isoDateRe = RegExp(
    r'(?<!\d)(\d{4})[/\-.](\d{1,2})[/\-.](\d{1,2})(?!\d)',
  );
  static final RegExp _textDateRe = RegExp(
    r'(?<!\d)(\d{1,2})[\s\-]+([A-Za-z]{3,9})\.?,?[\s\-]+(\d{4}|\d{2})(?!\d)',
  );
  static final RegExp _timeRe = RegExp(
    r'(?<!\d)([01]?\d|2[0-3]):([0-5]\d)(?::[0-5]\d)?(?!\d)',
  );

  static DateTime? _validDate(int y, int m, int d, DateTime now) {
    if (y < 100) y += 2000;
    if (y < 2000 || y > now.year + 1) return null;
    if (m < 1 || m > 12 || d < 1 || d > 31) return null;
    final dt = DateTime(y, m, d);
    if (dt.year != y || dt.month != m || dt.day != d) return null;
    return dt;
  }

  /// Mengembalikan (tanggal, indeks baris tempat tanggal ditemukan).
  static (DateTime?, int) _findDate(List<String> lines, DateTime now) {
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      for (final m in _isoDateRe.allMatches(line)) {
        final d = _validDate(
          int.parse(m.group(1)!),
          int.parse(m.group(2)!),
          int.parse(m.group(3)!),
          now,
        );
        if (d != null) return (d, i);
      }
      for (final m in _textDateRe.allMatches(line)) {
        final mon = _months[m.group(2)!.toLowerCase()];
        if (mon == null) continue;
        final d = _validDate(
          int.parse(m.group(3)!),
          mon,
          int.parse(m.group(1)!),
          now,
        );
        if (d != null) return (d, i);
      }
      for (final m in _dateRe.allMatches(line)) {
        final d = _validDate(
          int.parse(m.group(3)!),
          int.parse(m.group(2)!),
          int.parse(m.group(1)!),
          now,
        );
        if (d != null) return (d, i);
      }
    }
    return (null, -1);
  }

  static (int, int)? _findTime(List<String> lines, int dateLine) {
    RegExpMatch? pick;
    if (dateLine >= 0) pick = _timeRe.firstMatch(lines[dateLine]);
    if (pick == null) {
      for (final l in lines) {
        pick = _timeRe.firstMatch(l);
        if (pick != null) break;
      }
    }
    if (pick == null) return null;
    return (int.parse(pick.group(1)!), int.parse(pick.group(2)!));
  }

  // ------------------------------------------------------- Field berlabel

  static final RegExp _label = RegExp(
    r'^\s*([A-Za-z][A-Za-z .\-/]{1,30}?)\s*[:：]\s*(.*)$',
  );

  /// Pasangan label→nilai dari baris "Label : nilai" atau "Label" lalu nilai
  /// di baris berikutnya. Kunci sudah huruf kecil dan dirapikan.
  static List<MapEntry<String, String>> _labelled(List<String> lines) {
    final out = <MapEntry<String, String>>[];
    for (var i = 0; i < lines.length; i++) {
      final m = _label.firstMatch(lines[i]);
      if (m == null) continue;
      final key = m
          .group(1)!
          .trim()
          .toLowerCase()
          .replaceAll(RegExp(r'\s+'), ' ');
      var value = m.group(2)!.trim();
      if (value.isEmpty &&
          i + 1 < lines.length &&
          !_label.hasMatch(lines[i + 1])) {
        value = lines[i + 1].trim();
      }
      if (value.isEmpty) continue;
      out.add(MapEntry(key, value));
    }
    return out;
  }

  static String? _pick(List<MapEntry<String, String>> f, List<String> keys) {
    for (final e in f) {
      for (final k in keys) {
        if (e.key == k) return e.value;
      }
    }
    return null;
  }

  static String? _cleanId(String? v) {
    if (v == null) return null;
    final s = v.trim().replaceAll(RegExp(r'^[\s:.\-]+|[\s:.\-]+$'), '');
    if (s.length < 3 || s.length > 40) return null;
    return s;
  }

  static final RegExp _skipMerchant = RegExp(
    r'npwp|telp|tlp|phone|\bhp\b|jl\.|\bjalan\b|\bjln\b|struk|receipt|invoice|kasir|cashier|tanggal|\bdate\b|\bno\b\.?|nomor|www\.|http|@|terima\s*kasih|thank|selamat\s*datang|welcome|berhasil|sukses|success|bukti|detail|\bqris\b|copy|customer|pelanggan|\bsale\b|\btotal\b',
    caseSensitive: false,
  );

  static String? _findMerchant(List<String> lines) {
    final cands = <String>[];
    final top = lines.length < 10 ? lines.length : 10;
    for (var i = 0; i < top; i++) {
      final l = lines[i];
      final letters = RegExp(r'[A-Za-z]').allMatches(l).length;
      if (letters < 3) continue;
      if (letters / l.length < 0.5) continue;
      if (_skipMerchant.hasMatch(l)) continue;
      if (_dateRe.hasMatch(l) || _timeRe.hasMatch(l)) continue;
      cands.add(l);
    }
    if (cands.isEmpty) return null;
    var pick = cands.first;
    if (RegExp(r'^(pt|cv|ud)\b\.?', caseSensitive: false).hasMatch(pick) &&
        cands.length > 1) {
      pick = cands[1];
    }
    return pick.length > 60 ? pick.substring(0, 60).trim() : pick;
  }

  // ----------------------------------------------------------------- API

  static ParsedReceipt parse(String text, {DateTime? now}) {
    final clock = now ?? DateTime.now();
    final lines = _lines(text);
    if (lines.isEmpty) return const ParsedReceipt();

    final (amount, guessed) = _findAmount(lines);
    final (date, dateLine) = _findDate(lines, clock);
    final time = date == null ? null : _findTime(lines, dateLine);
    final f = _labelled(lines);

    final merchant =
        _cleanMerchant(
          _pick(f, const [
            'nama merchant',
            'merchant',
            'merchant name',
            'toko',
            'nama toko',
            'penerima',
            'nama penerima',
            'tujuan',
            'kepada',
          ]),
        ) ??
        _findMerchant(lines);

    String? feeRaw = _pick(f, const [
      'biaya admin',
      'admin fee',
      'biaya transaksi',
      'biaya layanan',
      'biaya transfer',
      'fee',
    ]);
    final fee = feeRaw == null ? null : _lastAmountIn(feeRaw);

    final extra = <MapEntry<String, String>>[];
    final mid = _cleanId(_pick(f, const ['nmid', 'mid', 'merchant id']));
    if (mid != null) {
      extra.add(
        MapEntry(_pick(f, const ['nmid']) != null ? 'NMID' : 'MID', mid),
      );
    }

    return ParsedReceipt(
      amount: amount,
      amountGuessed: guessed,
      date: date,
      hour: time?.$1,
      minute: time?.$2,
      merchant: merchant,
      externalId: _cleanId(
        _pick(f, const [
          'id transaksi',
          'transaction id',
          'trx id',
          'no transaksi',
          'no. transaksi',
          'nomor transaksi',
          'order id',
          'no struk',
          'no. struk',
          'receipt no',
          'invoice',
          'invoice no',
        ]),
      ),
      referenceNumber: _cleanId(
        _pick(f, const [
          'no. ref',
          'no ref',
          'no referensi',
          'nomor referensi',
          'ref no',
          'ref. no',
          'reference no',
          'reference number',
          'reference',
          'referensi',
          'rrn',
          'ref',
        ]),
      ),
      terminalId: _cleanId(
        _pick(f, const ['terminal id', 'id terminal', 'term id', 'tid']),
      ),
      acquirer: _cleanMerchant(_pick(f, const ['acquirer', 'bank acquirer'])),
      fromName: _cleanMerchant(
        _pick(f, const ['dari', 'pengirim', 'nama pengirim', 'sumber']),
      ),
      fundSource: _cleanMerchant(
        _pick(f, const [
          'sumber dana',
          'rekening sumber',
          'source of fund',
          'metode pembayaran',
          'payment method',
        ]),
      ),
      merchantPan: _cleanId(_pick(f, const ['pan merchant', 'merchant pan'])),
      customerPan: _cleanId(
        _pick(f, const [
          'pan pelanggan',
          'customer pan',
          'no kartu',
          'no. kartu',
          'card no',
          'card number',
          'pan',
        ]),
      ),
      fee: fee,
      extra: extra,
    );
  }

  static String? _cleanMerchant(String? v) {
    if (v == null) return null;
    final s = v.trim();
    if (s.length < 2) return null;
    return s.length > 60 ? s.substring(0, 60).trim() : s;
  }

  /// Mengurai beberapa versi teks OCR (mis. per baris visual dan teks mentah)
  /// lalu memilih yang paling banyak menemukan field.
  static ParsedReceipt parseBest(List<String> texts, {DateTime? now}) {
    ParsedReceipt best = const ParsedReceipt();
    var bestScore = -1;
    for (final t in texts) {
      final p = parse(t, now: now);
      // Jumlah yang ditemukan lewat kata kunci lebih berharga dari tebakan.
      final score =
          p.filledCount * 2 + (p.amount != null && !p.amountGuessed ? 3 : 0);
      if (score > bestScore) {
        best = p;
        bestScore = score;
      }
    }
    return best;
  }
}
