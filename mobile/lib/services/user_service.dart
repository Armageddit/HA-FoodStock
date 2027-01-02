import '../models/user.dart';
import 'auth_service.dart';
import 'foodstock_api_client.dart';

/// Benutzer verwalten, nur für Administratoren.
class UserService {
  final FoodStockApiClient _api = FoodStockApiClient();
  final AuthService _auth = AuthService();

  Future<List<User>> getUsers() => _auth.asAdmin(() async {
        final list = await _api.getJson('/users') as List<dynamic>;
        return list.map((e) => User.fromJson(e as Map<String, dynamic>)).toList();
      });

  Future<void> create({required String username, required String password, required bool admin}) =>
      _auth.asAdmin(() => _api.postJson('/users', {
            'username': username,
            'password': password,
            'role': _role(admin),
          }));

  Future<void> setAdmin(int id, bool admin) => _change(id, {'role': _role(admin)});

  /// Gesperrte Benutzer kommen sofort nicht mehr hinein, auch nicht mit einer
  /// laufenden Anmeldung.
  Future<void> setActive(int id, bool active) => _change(id, {'active': active});

  Future<void> setPassword(int id, String password) => _change(id, {'password': password});

  Future<void> _change(int id, Map<String, dynamic> change) =>
      _auth.asAdmin(() => _api.patchJson('/users/$id', change));

  static String _role(bool admin) => admin ? 'admin' : 'user';
}
