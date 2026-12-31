// Nur vorübergehend: Gerätetest auf dem Rechner, ohne Kamera.
import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:foodstockmobile/services/product_images.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../integration_test/device_test.dart' as device;

void main() {
  FlutterSecureStorage.setMockInitialValues({});
  SharedPreferences.setMockInitialValues({});
  ProductImages.root = Directory(Platform.environment['BILDER_ORT']!);
  device.main();
  setUp(() {
    for (final name in ['google_mlkit_barcode_scanning', 'google_mlkit_text_recognizer']) {
      TestWidgetsFlutterBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(MethodChannel(name), (_) async => null);
    }
  });
}
