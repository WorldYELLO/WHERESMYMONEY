import 'dart:convert';

import 'package:charset/charset.dart';

class BillFileDecoder {
  const BillFileDecoder._();

  static String decodeCsvBytes(List<int> bytes) {
    try {
      return utf8.decode(bytes);
    } on FormatException {
      return gbk.decode(bytes);
    }
  }
}
