import 'dart:io';
import 'package:flutter/foundation.dart';

class Config {
  static String get baseUrl {
    if (kIsWeb) {
      // Web: Chrome ou outra plataforma
      return 'http://127.0.0.1:8000/';
    } else if (Platform.isAndroid || Platform.isIOS) {
      // Mobile
      return 'http://192.168.0.5:8000/';
    } else {
      // Desktop (Windows, Mac, Linux)
      return 'http://127.0.0.1:8000/';
    }
  }
}
