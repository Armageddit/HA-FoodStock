import 'api_config.dart';
import 'network.dart';
import 'offline_cache.dart';
import 'product_images.dart';
import 'server_version.dart';

/// Lädt zu Hause die Produktbilder vorab, damit sie auch unterwegs zu sehen sind.
abstract final class ImagePreload {
  static Future<void>? _running;

  /// Nach [OfflineCache.refresh]. Läuft nie zweimal gleichzeitig und wirft nie.
  static Future<void> run() => _running ??= _run().whenComplete(() => _running = null);

  static Future<void> _run() async {
    if (!ServerVersion.isRecent || !await Network.isUnmetered()) return;
    final server = ApiConfig.baseUrl;
    final versions = await OfflineCache.readImageVersions();
    final active = await OfflineCache.readImageVersions(onlyActive: true);
    final needed = {
      ...?(await OfflineCache.readInventory())?.$1.map((e) => e.productId),
      ...?(await OfflineCache.readShopping())?.$1.map((i) => i.productId),
    };
    await ProductImages.preload(
      server,
      first: {for (final id in needed) id: ?versions[id]},
      then: {for (final MapEntry(:key, :value) in active.entries) if (!needed.contains(key)) key: value},
      mayLoad: Network.isUnmetered,
    );
  }
}
