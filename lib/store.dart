import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'playlist.dart';

const int maxSavedPlaylists = 30;
const int maxRecents = 20;

class SavedPlaylist {
  const SavedPlaylist({required this.name, required this.content, this.count = 0, this.source});

  final String name;
  final String content;
  final int count;
  final String? source; // رابط القائمة إن أُضيفت من رابط (للتحديث)

  SavedPlaylist copyWith({String? name, String? content, int? count}) => SavedPlaylist(
        name: name ?? this.name,
        content: content ?? this.content,
        count: count ?? this.count,
        source: source,
      );

  Map<String, dynamic> toJson() => {'name': name, 'content': content, 'count': count, 'source': source};

  factory SavedPlaylist.fromJson(Map<String, dynamic> json) => SavedPlaylist(
        name: json['name'] as String,
        content: json['content'] as String,
        count: (json['count'] as num?)?.toInt() ?? 0,
        source: json['source'] as String?,
      );
}

List<T> _decode<T>(String? raw, T Function(Map<String, dynamic>) build) {
  if (raw == null) return [];
  try {
    final list = jsonDecode(raw) as List<dynamic>;
    return list.map((e) => build(e as Map<String, dynamic>)).toList();
  } catch (_) {
    return [];
  }
}

// كل شيء يُحفظ على الجهاز فقط، ولا يُرسل إلى أي خادم
class Library extends ChangeNotifier {
  Library._();
  static final Library instance = Library._();

  List<SavedPlaylist> playlists = [];
  List<Channel> favorites = [];
  List<Channel> recents = [];
  Set<String> _favUrls = {};

  int get totalChannels => playlists.fold(0, (a, b) => a + b.count);
  bool isFav(String url) => _favUrls.contains(url);

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    playlists = _decode(p.getString('playlists'), SavedPlaylist.fromJson);
    favorites = _decode(p.getString('favorites'), Channel.fromJson);
    recents = _decode(p.getString('recents'), Channel.fromJson);
    _favUrls = favorites.map((c) => c.url).toSet();

    // القوائم المحفوظة بالإصدار السابق لا تحمل عدد القنوات
    var changed = false;
    for (var i = 0; i < playlists.length; i++) {
      if (playlists[i].count == 0) {
        final n = (await compute(parseM3u, playlists[i].content)).length;
        playlists[i] = playlists[i].copyWith(count: n);
        changed = true;
      }
    }
    if (changed) await _savePlaylists();
    notifyListeners();
  }

  Future<void> _savePlaylists() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('playlists', jsonEncode(playlists.map((e) => e.toJson()).toList()));
  }

  Future<void> setPlaylists(List<SavedPlaylist> list) async {
    playlists = list;
    notifyListeners();
    await _savePlaylists();
  }

  Future<void> toggleFav(Channel c) async {
    if (_favUrls.contains(c.url)) {
      favorites = favorites.where((e) => e.url != c.url).toList();
    } else {
      favorites = [c, ...favorites];
    }
    _favUrls = favorites.map((e) => e.url).toSet();
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString('favorites', jsonEncode(favorites.map((e) => e.toJson()).toList()));
  }

  Future<void> addRecent(Channel c) async {
    recents = [c, ...recents.where((e) => e.url != c.url)].take(maxRecents).toList();
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString('recents', jsonEncode(recents.map((e) => e.toJson()).toList()));
  }

  Future<void> clearRecents() async {
    recents = [];
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.remove('recents');
  }

  Future<void> clearFavorites() async {
    favorites = [];
    _favUrls = {};
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.remove('favorites');
  }

  Future<void> clearAll() async {
    playlists = [];
    await clearFavorites();
    await clearRecents();
    await _savePlaylists();
    notifyListeners();
  }
}
