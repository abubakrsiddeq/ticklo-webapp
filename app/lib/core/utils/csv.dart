import 'dart:convert';
import 'dart:typed_data';

/// RFC 4180 CSV with a BOM so Excel opens Urdu names correctly, guarded
/// against formula injection (same as the website's lib/csv.ts).
String toCsv(List<String> headers, List<List<Object?>> rows) {
  String cell(Object? v) {
    var s = v == null ? '' : '$v';
    if (RegExp(r'^[=+\-@\t\r]').hasMatch(s)) s = "'$s";
    return RegExp(r'[",\n\r]').hasMatch(s) ? '"${s.replaceAll('"', '""')}"' : s;
  }

  return '﻿${[headers, ...rows].map((r) => r.map(cell).join(',')).join('\r\n')}\r\n';
}

Uint8List csvBytes(String csv) => Uint8List.fromList(utf8.encode(csv));
