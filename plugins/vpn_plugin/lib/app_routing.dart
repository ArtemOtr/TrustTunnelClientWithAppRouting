import 'package:flutter/services.dart';

/// Android application filtering happens before domain/IP routing in the tunnel.
enum AppRoutingMode { bypass, only }

class AppRoutingSettings {
  final AppRoutingMode mode;
  final Set<String> packages;

  const AppRoutingSettings({this.mode = AppRoutingMode.bypass, this.packages = const {}});

  factory AppRoutingSettings.fromMap(Map<Object?, Object?> map) => AppRoutingSettings(
    mode: AppRoutingMode.values.byName(map['mode']! as String),
    packages: (map['packages']! as List<Object?>).cast<String>().toSet(),
  );

  Map<String, Object> toMap() => {'mode': mode.name, 'packages': packages.toList()..sort()};
}

class RoutingApp {
  final String packageName;
  final String name;
  final bool system;

  const RoutingApp({required this.packageName, required this.name, this.system = false});

  factory RoutingApp.fromMap(Map<Object?, Object?> map) => RoutingApp(
    packageName: map['packageName']! as String,
    name: map['name']! as String,
    system: map['system']! as bool,
  );

  bool matches(String query) {
    final normalized = query.trim().toLowerCase();
    return name.toLowerCase().contains(normalized) || packageName.toLowerCase().contains(normalized);
  }
}

/// Separate channel keeps the existing cross-platform VPN API unchanged.
class AppRoutingApi {
  final MethodChannel channel;

  const AppRoutingApi({this.channel = const MethodChannel('vpn_plugin/app_routing')});

  Future<AppRoutingSettings> load() async =>
      AppRoutingSettings.fromMap((await channel.invokeMapMethod<Object?, Object?>('getSettings'))!);

  Future<List<RoutingApp>> apps() async {
    final values = await channel.invokeListMethod<Object?>('getApps');
    return values!.map((value) => RoutingApp.fromMap(value! as Map<Object?, Object?>)).toList();
  }

  Future<void> save(AppRoutingSettings settings) {
    if (settings.mode == AppRoutingMode.only && settings.packages.isEmpty) {
      throw ArgumentError('Select at least one app for VPN');
    }
    return channel.invokeMethod<void>('saveSettings', settings.toMap());
  }
}
