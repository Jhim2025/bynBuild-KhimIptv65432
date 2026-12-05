// قراءة ملفات M3U. لا تحتوي هذه الشيفرة على أي قنوات أو روابط، والمحتوى يأتي من المستخدم فقط.

const int maxPlaylistBytes = 5 * 1024 * 1024;
const int maxChannels = 10000;
const String noGroup = 'بدون مجموعة';

class Channel {
  const Channel({
    required this.name,
    required this.url,
    required this.group,
    this.logo = '',
    this.userAgent = '',
    this.referer = '',
  });

  final String name;
  final String url;
  final String group;
  final String logo;
  final String userAgent;
  final String referer;

  Map<String, dynamic> toJson() => {
        'name': name,
        'url': url,
        'group': group,
        'logo': logo,
        'ua': userAgent,
        'ref': referer,
      };

  factory Channel.fromJson(Map<String, dynamic> j) => Channel(
        name: (j['name'] ?? '') as String,
        url: (j['url'] ?? '') as String,
        group: (j['group'] ?? noGroup) as String,
        logo: (j['logo'] ?? '') as String,
        userAgent: (j['ua'] ?? '') as String,
        referer: (j['ref'] ?? '') as String,
      );
}

final RegExp _httpScheme = RegExp(r'^https?://', caseSensitive: false);

// يُستدعى داخل isolate عبر compute حتى لا تتجمّد الواجهة مع القوائم الكبيرة
List<Channel> parseM3u(String content) {
  final channels = <Channel>[];
  String? name, group, logo, ua, ref;

  void reset() {
    name = null;
    group = null;
    logo = null;
    ua = null;
    ref = null;
  }

  for (final raw in content.split(RegExp(r'\r?\n'))) {
    final line = raw.replaceAll('\uFEFF', '').trim();
    if (line.isEmpty) continue;

    if (line.startsWith('#EXTINF')) {
      final lastQuote = line.lastIndexOf('"');
      final comma = line.indexOf(',', lastQuote < 0 ? 0 : lastQuote);
      name = comma >= 0 ? line.substring(comma + 1).trim() : null;
      group = _attribute(line, 'group-title') ?? group;
      logo = _attribute(line, 'tvg-logo');
    } else if (line.startsWith('#EXTGRP:')) {
      group ??= line.substring(8).trim();
    } else if (line.toUpperCase().startsWith('#EXTVLCOPT:')) {
      final body = line.substring(11);
      final eq = body.indexOf('=');
      if (eq > 0) {
        final key = body.substring(0, eq).trim().toLowerCase();
        final value = body.substring(eq + 1).trim();
        if (key == 'http-user-agent') ua = value;
        if (key == 'http-referrer' || key == 'http-referer') ref = value;
      }
    } else if (!line.startsWith('#')) {
      // صيغة الترويسات المضمّنة: الرابط|User-Agent=...&Referer=...
      var urlPart = line;
      final pipe = line.indexOf('|');
      if (pipe > 0) {
        urlPart = line.substring(0, pipe);
        for (final pair in line.substring(pipe + 1).split('&')) {
          final eq = pair.indexOf('=');
          if (eq <= 0) continue;
          final key = pair.substring(0, eq).trim().toLowerCase();
          final value = pair.substring(eq + 1).trim();
          if (key == 'user-agent') ua = value;
          if (key == 'referer' || key == 'referrer') ref = value;
        }
      }
      if (_httpScheme.hasMatch(urlPart) && Uri.tryParse(urlPart) != null) {
        final n = name;
        final g = group;
        channels.add(Channel(
          name: (n == null || n.isEmpty) ? urlPart : n,
          url: urlPart,
          group: (g == null || g.isEmpty) ? noGroup : g,
          logo: logo ?? '',
          userAgent: ua ?? '',
          referer: ref ?? '',
        ));
        if (channels.length >= maxChannels) break;
      }
      reset();
    }
  }
  return channels;
}

String? _attribute(String line, String key) {
  final match = RegExp('$key="([^"]*)"', caseSensitive: false).firstMatch(line);
  final v = match?.group(1)?.trim();
  return (v == null || v.isEmpty) ? null : v;
}
