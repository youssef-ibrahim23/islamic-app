import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:islamic_app/models/dua.dart';

class DuaService {
  static Future<Map<String, List<Dua>>> loadDuas() async {
    final response = await rootBundle.loadString('assets/data/Duas.JSON');
    final data = json.decode(response) as Map<String, dynamic>;

    final categories = <String, List<Dua>>{};
    data.forEach((key, value) {
      if (value is List) {
        categories[key] = value
            .whereType<Map<String, dynamic>>()
            .map(Dua.fromJson)
            .toList();
      }
    });
    return categories;
  }
}
