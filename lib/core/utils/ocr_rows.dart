/// Satu baris teks hasil OCR beserta kotak pembatasnya (piksel gambar).
class OcrLine {
  final String text;
  final double left;
  final double top;
  final double right;
  final double bottom;

  const OcrLine(this.text, this.left, this.top, this.right, this.bottom);

  double get centerY => (top + bottom) / 2;
  double get height => bottom - top;
}

/// Menyusun ulang baris OCR menjadi baris visual: potongan teks yang sejajar
/// secara vertikal (mis. "TOTAL" di kiri dan "25.000" di kanan) digabung
/// menjadi satu baris, diurutkan dari kiri ke kanan. Ini membuat pasangan
/// label-nilai pada struk berkolom tetap satu baris.
String groupOcrRows(List<OcrLine> lines) {
  final sorted = [...lines.where((l) => l.text.trim().isNotEmpty)]
    ..sort((a, b) => a.centerY.compareTo(b.centerY));
  final rows = <List<OcrLine>>[];
  final rowCenters = <double>[];
  final rowHeights = <double>[];
  for (final l in sorted) {
    if (rows.isNotEmpty) {
      final i = rows.length - 1;
      final tolerance =
          (rowHeights[i] > l.height ? rowHeights[i] : l.height) * 0.5;
      if ((l.centerY - rowCenters[i]).abs() <= tolerance) {
        rows[i].add(l);
        rowCenters[i] =
            rows[i].map((e) => e.centerY).reduce((a, b) => a + b) /
            rows[i].length;
        if (l.height > rowHeights[i]) rowHeights[i] = l.height;
        continue;
      }
    }
    rows.add([l]);
    rowCenters.add(l.centerY);
    rowHeights.add(l.height);
  }
  return rows
      .map((r) {
        r.sort((a, b) => a.left.compareTo(b.left));
        return r.map((e) => e.text.trim()).join('  ');
      })
      .join('\n');
}
