import 'dart:convert';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../actions.dart';
import '../playlist.dart';
import '../settings.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'playlist_screen.dart';
import 'server_screen.dart';

class LibraryTab extends StatefulWidget {
  const LibraryTab({super.key});

  @override
  State<LibraryTab> createState() => _LibraryTabState();
}

class _LibraryTabState extends State<LibraryTab> {
  bool _busy = false;

  // ---------- الإضافة ----------

  Future<String> _download(String url) async {
    final res = await http
        .get(Uri.parse(url), headers: {'User-Agent': AppSettings.instance.userAgent, 'Accept': '*/*'})
        .timeout(const Duration(seconds: 40));
    if (res.statusCode != 200) throw Exception('الخادم رد برمز ${res.statusCode}.');
    if (res.bodyBytes.length > maxPlaylistBytes) throw Exception('الملف أكبر من 5 ميغابايت.');
    return utf8.decode(res.bodyBytes, allowMalformed: true);
  }

  /// يحفظ القائمة، وإن وُجدت قائمة بنفس الرابط يحدّثها بدل تكرارها.
  Future<void> _savePlaylist(String name, String content, {String? source}) async {
    if (content.length > maxPlaylistBytes) {
      snack(context, 'المحتوى أكبر من 5 ميغابايت.');
      return;
    }
    final lib = Library.instance;
    final existing = source == null ? -1 : lib.playlists.indexWhere((p) => p.source == source);
    if (existing < 0 && lib.playlists.length >= maxSavedPlaylists) {
      snack(context, 'وصلت إلى الحد الأقصى ($maxSavedPlaylists قائمة). احذف قائمة أولًا.');
      return;
    }
    setState(() => _busy = true);
    try {
      final channels = await compute(parseM3u, content);
      if (channels.isEmpty) {
        if (mounted) snack(context, 'لم أجد روابط بث صالحة (http أو https) في هذا المحتوى.');
        return;
      }
      final list = [...lib.playlists];
      if (existing >= 0) {
        list[existing] = list[existing].copyWith(content: content, count: channels.length);
      } else {
        list.insert(0, SavedPlaylist(name: name, content: content, count: channels.length, source: source));
      }
      await lib.setPlaylists(list);
      if (mounted) snack(context, existing >= 0 ? 'تم تحديث القائمة: ${channels.length} قناة.' : 'تمت إضافة القائمة: ${channels.length} قناة.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addFromUrl() async {
    final r = await showFormSheet(
      context,
      title: 'إضافة قائمة من رابط',
      subtitle: 'يدعم روابط http و https',
      action: 'إضافة',
      fields: const [
        FieldSpec('رابط القائمة M3U', hint: 'http://... أو https://...', ltr: true),
        FieldSpec('اسم القائمة', optional: true),
      ],
    );
    if (r == null || !mounted) return;
    final url = normalizeUrl(r[0]);
    if (url == null) {
      snack(context, 'الرابط غير صالح. يجب أن يبدأ بـ http:// أو https://');
      return;
    }
    final name = r[1].isEmpty ? Uri.parse(url).host : r[1];
    setState(() => _busy = true);
    try {
      final content = await _download(url);
      await _savePlaylist(name, content, source: url);
    } catch (e) {
      if (mounted) snack(context, 'تعذّر تحميل القائمة: ${friendlyError(e)}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addFromFile() async {
    final file = await openFile();
    if (file == null) return;
    if (await file.length() > maxPlaylistBytes) {
      if (mounted) snack(context, 'الملف أكبر من 5 ميغابايت.');
      return;
    }
    final content = utf8.decode(await file.readAsBytes(), allowMalformed: true);
    final base = file.name.replaceFirst(RegExp(r'\.[^.]+$'), '');
    await _savePlaylist(base.isEmpty ? 'قائمة من ملف' : base, content);
  }

  Future<void> _addFromText() async {
    final r = await showFormSheet(
      context,
      title: 'لصق محتوى M3U',
      action: 'إضافة',
      fields: const [
        FieldSpec('محتوى القائمة', hint: '#EXTM3U ...', maxLines: 8, ltr: true),
        FieldSpec('اسم القائمة', optional: true),
      ],
    );
    if (r == null) return;
    await _savePlaylist(r[1].isEmpty ? 'قائمة ملصوقة' : r[1], r[0]);
  }

  Future<void> _playDirect() async {
    final r = await showFormSheet(
      context,
      title: 'تشغيل رابط بث مباشر',
      subtitle: 'رابط http أو https (HLS أو MP4)',
      action: 'تشغيل',
      fields: const [FieldSpec('رابط البث', hint: 'http://... أو https://...', ltr: true)],
    );
    if (r == null || !mounted) return;
    final url = normalizeUrl(r[0]);
    if (url == null) {
      snack(context, 'الرابط غير صالح. يجب أن يبدأ بـ http:// أو https://');
      return;
    }
    await playChannel(context, [Channel(name: 'بث مباشر', url: url, group: '')], 0);
  }

  void _openServer() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ServerScreen(onFetched: (name, content) => _savePlaylist(name, content)),
      ),
    );
  }

  // ---------- إدارة القوائم ----------

  Future<void> _refresh(SavedPlaylist p) async {
    final source = p.source;
    if (source == null) return;
    setState(() => _busy = true);
    try {
      final content = await _download(source);
      await _savePlaylist(p.name, content, source: source);
    } catch (e) {
      if (mounted) snack(context, 'تعذّر التحديث: ${friendlyError(e)}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _rename(int i) async {
    final lib = Library.instance;
    final r = await showFormSheet(
      context,
      title: 'إعادة تسمية القائمة',
      action: 'حفظ',
      fields: [FieldSpec('الاسم', initial: lib.playlists[i].name)],
    );
    if (r == null) return;
    final list = [...lib.playlists];
    list[i] = list[i].copyWith(name: r[0]);
    await lib.setPlaylists(list);
  }

  Future<void> _delete(int i) async {
    final lib = Library.instance;
    final ok = await confirm(context, 'حذف القائمة', 'سيتم حذف «${lib.playlists[i].name}» من هذا الجهاز.');
    if (!ok) return;
    final list = [...lib.playlists]..removeAt(i);
    await lib.setPlaylists(list);
  }

  // ---------- الواجهة ----------

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: Library.instance,
        builder: (context, _) {
          final lib = Library.instance;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            children: [
              Row(
                children: [
                  const GradientIcon(icon: Icons.live_tv_rounded, size: 46),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text('Jhim_Iptv', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 0.3)),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _hero(lib),
              if (_busy) ...[
                const SizedBox(height: 12),
                ClipRRect(borderRadius: BorderRadius.circular(8), child: const LinearProgressIndicator(minHeight: 5)),
              ],
              const SectionTitle('إضافة'),
              SizedBox(
                height: 98,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _QuickAction(Icons.link_rounded, 'رابط M3U', _busy ? null : _addFromUrl),
                    _QuickAction(Icons.folder_open_rounded, 'ملف', _busy ? null : _addFromFile),
                    _QuickAction(Icons.content_paste_rounded, 'لصق نص', _busy ? null : _addFromText),
                    _QuickAction(Icons.dns_rounded, 'خادمي', _busy ? null : _openServer),
                    _QuickAction(Icons.play_circle_rounded, 'تشغيل رابط', _playDirect),
                  ],
                ),
              ),
              if (lib.recents.isNotEmpty) ...[
                SectionTitle('شوهد مؤخرًا', trailing: TextButton(onPressed: lib.clearRecents, child: const Text('مسح'))),
                SizedBox(
                  height: 112,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: lib.recents.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (context, i) => _RecentCard(
                      channel: lib.recents[i],
                      onTap: () => playChannel(context, lib.recents, i),
                    ),
                  ),
                ),
              ],
              const SectionTitle('قوائمي'),
              if (lib.playlists.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: EmptyState(
                    icon: Icons.playlist_add_rounded,
                    title: 'لا توجد قوائم بعد',
                    message: 'أضف قائمة M3U من رابط أو ملف أو نص.\nالتطبيق لا يحتوي على أي قنوات أو روابط.',
                  ),
                ),
              for (var i = 0; i < lib.playlists.length; i++) _playlistCard(lib.playlists[i], i),
            ],
          );
        },
      ),
    );
  }

  Widget _hero(Library lib) {
    Widget stat(String value, String label) => Expanded(
          child: Column(
            children: [
              Text(value, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
              const SizedBox(height: 2),
              Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
            ],
          ),
        );
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: Brand.gradient,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [BoxShadow(color: Brand.primary.withValues(alpha: 0.28), blurRadius: 24, offset: const Offset(0, 10))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('بثّك المباشر في مكان واحد', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          const Text('أضف قائمتك وشاهد قنواتك بسهولة', style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 18),
          Row(
            children: [
              stat('${lib.playlists.length}', 'قوائم'),
              stat('${lib.totalChannels}', 'قناة'),
              stat('${lib.favorites.length}', 'مفضلة'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _playlistCard(SavedPlaylist p, int i) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        decoration: BoxDecoration(
          color: context.cardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: context.borderCol),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => PlaylistScreen(name: p.name, content: p.content)),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
              child: Row(
                children: [
                  const GradientIcon(icon: Icons.playlist_play_rounded, size: 50, iconSize: 28),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                        const SizedBox(height: 3),
                        Text(
                          '${p.count} قناة${p.source != null ? ' • من رابط' : ''}',
                          style: TextStyle(color: context.muted, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    icon: Icon(Icons.more_vert_rounded, color: context.muted),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    onSelected: (v) {
                      if (v == 'refresh') _refresh(p);
                      if (v == 'rename') _rename(i);
                      if (v == 'delete') _delete(i);
                    },
                    itemBuilder: (_) => [
                      if (p.source != null)
                        const PopupMenuItem(value: 'refresh', child: ListTile(leading: Icon(Icons.refresh_rounded), title: Text('تحديث'), dense: true)),
                      const PopupMenuItem(value: 'rename', child: ListTile(leading: Icon(Icons.edit_rounded), title: Text('إعادة تسمية'), dense: true)),
                      const PopupMenuItem(value: 'delete', child: ListTile(leading: Icon(Icons.delete_outline_rounded), title: Text('حذف'), dense: true)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction(this.icon, this.label, this.onTap);
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 10),
      child: Container(
        width: 98,
        decoration: BoxDecoration(
          color: context.cardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: context.borderCol),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Opacity(
              opacity: onTap == null ? 0.5 : 1,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  GradientIcon(icon: icon, size: 42, iconSize: 22),
                  const SizedBox(height: 8),
                  Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RecentCard extends StatelessWidget {
  const _RecentCard({required this.channel, required this.onTap});
  final Channel channel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 96,
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.borderCol),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ChannelLogo(channel: channel, size: 52),
                const SizedBox(height: 6),
                Text(channel.name, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, height: 1.2)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
