import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum PlayerMode { builtIn, chooser, vlc, mx }

enum UaPreset { app, vlc, custom }

class AppSettings extends ChangeNotifier {
  AppSettings._();
  static final AppSettings instance = AppSettings._();

  static const String appUa = 'Jhim_Iptv/1.1';
  static const String vlcUa = 'VLC/3.0.20 LibVLC/3.0.20';

  ThemeMode themeMode = ThemeMode.dark;
  PlayerMode playerMode = PlayerMode.builtIn;
  bool keepScreenOn = true;
  bool zoomToFill = false;
  UaPreset uaPreset = UaPreset.app;
  String customUa = '';

  String get userAgent {
    switch (uaPreset) {
      case UaPreset.app:
        return appUa;
      case UaPreset.vlc:
        return vlcUa;
      case UaPreset.custom:
        return customUa.trim().isEmpty ? appUa : customUa.trim();
    }
  }

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    themeMode = ThemeMode.values[(p.getInt('theme') ?? ThemeMode.dark.index).clamp(0, ThemeMode.values.length - 1)];
    playerMode = PlayerMode.values[(p.getInt('player') ?? 0).clamp(0, PlayerMode.values.length - 1)];
    keepScreenOn = p.getBool('keepOn') ?? true;
    zoomToFill = p.getBool('zoom') ?? false;
    uaPreset = UaPreset.values[(p.getInt('ua') ?? 0).clamp(0, UaPreset.values.length - 1)];
    customUa = p.getString('customUa') ?? '';
  }

  Future<void> update(void Function() change) async {
    change();
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setInt('theme', themeMode.index);
    await p.setInt('player', playerMode.index);
    await p.setBool('keepOn', keepScreenOn);
    await p.setBool('zoom', zoomToFill);
    await p.setInt('ua', uaPreset.index);
    await p.setString('customUa', customUa);
  }
}
