import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Der einzige Zugang zum sicheren Speicher.
///
/// Alle Einträge brauchen dieselben Optionen: Beim ersten Zugriff mit
/// `encryptedSharedPreferences` verschiebt das Plugin alles in den
/// verschlüsselten Speicher. Wer dann ohne diese Option liest, findet nichts.
const secureStorage = FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true));
