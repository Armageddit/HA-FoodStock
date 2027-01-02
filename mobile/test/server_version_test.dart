import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/services/api_config.dart';
import 'package:foodstockmobile/services/foodstock_api_client.dart';
import 'package:foodstockmobile/services/server_version.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_backend.dart';

void main() {
  late FakeBackend backend;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    await ApiConfig.setBaseUrl('http://zuhause:8002');
    backend = FakeBackend();
  });

  test('vergleicht nach Zahlen und glaubt nichts Unlesbarem', () {
    for (final v in ['1.0.4', '1.0.10', '1.1.0', '2.0.0', '1.0.4-beta']) {
      expect(ServerVersion.isAtLeast(v, '1.0.4'), isTrue, reason: v);
    }
    for (final v in ['1.0.3', '0.9.9', '1.0', 'neu', '', null]) {
      expect(ServerVersion.isAtLeast(v, '1.0.4'), isFalse, reason: '$v');
    }
  });

  test('bleibt ohne Verbindung und nach einem Neustart bekannt, aber nur für diesen Server', () async {
    expect(ServerVersion.isRecent, isFalse, reason: 'noch nie gefragt');
    backend.version = '1.0.4';
    await ServerVersion.refresh();
    expect(ServerVersion.isRecent, isTrue);

    backend.offline = true;
    SharedPreferences.resetStatic();
    ServerVersion.restart();
    await ServerVersion.refresh();
    expect(ServerVersion.isRecent, isTrue);
    await expectLater(ServerVersion.require(),
        throwsA(isA<FoodStockApiException>().having((e) => e.isOffline, 'ohne Verbindung', isTrue)));

    await ApiConfig.setBaseUrl('http://woanders:8002');
    expect(ServerVersion.isRecent, isFalse);
    await ServerVersion.load();
    expect(ServerVersion.isRecent, isFalse);
    await ApiConfig.setBaseUrl('http://zuhause:8002');
    expect(ServerVersion.isRecent, isTrue);
  });

  test('nach einem Serverwechsel während der Frage geht es nicht weiter', () async {
    const other = 'http://woanders:8002';
    FoodStockApiClient().httpClient = MockClient((r) async {
      await ApiConfig.setBaseUrl(other);
      return http.Response(jsonEncode({'application': 'FoodStock', 'version': '1.0.4'}), 200);
    });
    await expectLater(ServerVersion.require(),
        throwsA(isA<FoodStockApiException>().having((e) => e.message, 'Grund', 'Die Serveradresse wurde geändert.')));
    expect(ServerVersion.isRecent, isFalse, reason: 'vom neuen Server ist die Version unbekannt');
  });

  test('ein älterer Server wird sofort bemerkt', () async {
    backend.version = '1.0.4';
    await ServerVersion.require();
    backend.version = '1.0.3';
    await expectLater(
        ServerVersion.require('Für Bilder'),
        throwsA(isA<FoodStockApiException>()
            .having((e) => e.message, 'Meldung', 'Für Bilder braucht der Server FoodStock 1.0.4 oder neuer.')));
    expect(ServerVersion.isRecent, isFalse);
  });

  test('ein anderes Programm unter der Adresse gilt nicht als FoodStock', () async {
    FoodStockApiClient().httpClient =
        MockClient((_) async => http.Response(jsonEncode({'application': 'Router', 'version': '9.0.0'}), 200));
    await expectLater(ServerVersion.require(), throwsA(isA<FoodStockApiException>()));
    expect(ServerVersion.isRecent, isFalse);
  });
}
