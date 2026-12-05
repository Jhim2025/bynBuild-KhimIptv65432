import 'package:flutter/material.dart';
import '../actions.dart';
import '../external.dart';
import '../settings.dart';
import '../store.dart';
import '../theme.dart';

const String appVersion = '1.1.0';

class SettingsTab extends StatelessWidget {
  const SettingsTab({super.key});

  String _playerName(PlayerMode m) => switch (m) {
        PlayerMode.builtIn => 'مشغّل التطبيق',
        PlayerMode.chooser => 'مشغّل خارجي (اختيار التطبيق)',
        PlayerMode.vlc => 'VLC',
        PlayerMode.mx => 'MX Player',
      };

  String _uaName(AppSettings s) => switch (s.uaPreset) {
        UaPreset.app => 'افتراضي (${AppSettings.appUa})',
        UaPreset.vlc => 'VLC',
        UaPreset.custom => 'مخصص',
      };

  Future<void> _pickPlayer(BuildContext context) async {
    final s = AppSettings.instance;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) {
        Widget option(PlayerMode m, IconData icon, String subtitle, {Future<bool>? installed}) {
          final selected = s.playerMode == m;
          return ListTile(
            leading: Icon(icon),
            title: Text(_playerName(m), style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: installed == null
                ? Text(subtitle)
                : FutureBuilder<bool>(
                    future: installed,
                    builder: (context, snap) => Text(snap.data == null ? subtitle : (snap.data! ? 'مثبّت على جهازك' : 'غير مثبّت')),
                  ),
            trailing: selected ? Icon(Icons.check_circle_rounded, color: Theme.of(context).colorScheme.primary) : null,
            onTap: () {
              s.update(() => s.playerMode = m);
              Navigator.pop(ctx);
            },
          );
        }

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text('المشغّل الافتراضي', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                ),
              ),
              option(PlayerMode.builtIn, Icons.smart_display_rounded, 'يعمل داخل التطبيق'),
              option(PlayerMode.chooser, Icons.apps_rounded, 'تختار التطبيق في كل مرة'),
              option(PlayerMode.vlc, Icons.play_circle_outline_rounded, '', installed: isPlayerInstalled([vlcPackage])),
              option(PlayerMode.mx, Icons.movie_rounded, '', installed: isPlayerInstalled(mxPackages)),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickUa(BuildContext context) async {
    final s = AppSettings.instance;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) {
        Widget option(UaPreset p, String title, String subtitle) => ListTile(
              title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(subtitle, textDirection: TextDirection.ltr, textAlign: TextAlign.start),
              trailing: s.uaPreset == p ? Icon(Icons.check_circle_rounded, color: Theme.of(context).colorScheme.primary) : null,
              onTap: () async {
                Navigator.pop(ctx);
                if (p == UaPreset.custom) {
                  final r = await showFormSheet(
                    context,
                    title: 'User-Agent مخصص',
                    subtitle: 'بعض الخوادم تقبل تطبيقات محددة فقط',
                    action: 'حفظ',
                    fields: [FieldSpec('User-Agent', ltr: true, initial: s.customUa)],
                  );
                  if (r == null) return;
                  s.update(() {
                    s.uaPreset = UaPreset.custom;
                    s.customUa = r[0];
                  });
                } else {
                  s.update(() => s.uaPreset = p);
                }
              },
            );
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text('هوية الاتصال (User-Agent)', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                ),
              ),
              option(UaPreset.app, 'افتراضي', AppSettings.appUa),
              option(UaPreset.vlc, 'VLC', AppSettings.vlcUa),
              option(UaPreset.custom, 'مخصص', s.customUa.isEmpty ? 'اكتب قيمة خاصة بك' : s.customUa),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: AppSettings.instance,
        builder: (context, _) {
          final s = AppSettings.instance;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Text('الإعدادات', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
              ),
              _Group(title: 'المظهر', children: [
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: ThemeMode.system, label: Text('النظام'), icon: Icon(Icons.brightness_auto_rounded)),
                      ButtonSegment(value: ThemeMode.dark, label: Text('داكن'), icon: Icon(Icons.dark_mode_rounded)),
                      ButtonSegment(value: ThemeMode.light, label: Text('فاتح'), icon: Icon(Icons.light_mode_rounded)),
                    ],
                    selected: {s.themeMode},
                    onSelectionChanged: (v) => s.update(() => s.themeMode = v.first),
                  ),
                ),
              ]),
              _Group(title: 'التشغيل', children: [
                _Tile(
                  icon: Icons.open_in_new_rounded,
                  title: 'المشغّل الافتراضي',
                  subtitle: _playerName(s.playerMode),
                  onTap: () => _pickPlayer(context),
                ),
                _Tile(
                  icon: Icons.screen_lock_portrait_rounded,
                  title: 'إبقاء الشاشة مضاءة',
                  subtitle: 'أثناء التشغيل في مشغّل التطبيق',
                  trailing: Switch(value: s.keepScreenOn, onChanged: (v) => s.update(() => s.keepScreenOn = v)),
                  onTap: () => s.update(() => s.keepScreenOn = !s.keepScreenOn),
                ),
                _Tile(
                  icon: Icons.fit_screen_rounded,
                  title: 'ملء الشاشة بالفيديو',
                  subtitle: 'قصّ الأطراف بدل ظهور الأشرطة السوداء',
                  trailing: Switch(value: s.zoomToFill, onChanged: (v) => s.update(() => s.zoomToFill = v)),
                  onTap: () => s.update(() => s.zoomToFill = !s.zoomToFill),
                ),
                _Tile(
                  icon: Icons.badge_rounded,
                  title: 'هوية الاتصال (User-Agent)',
                  subtitle: _uaName(s),
                  onTap: () => _pickUa(context),
                ),
              ]),
              _Group(title: 'البيانات', children: [
                _Tile(
                  icon: Icons.history_rounded,
                  title: 'مسح سجل المشاهدة',
                  onTap: () async {
                    await Library.instance.clearRecents();
                    if (context.mounted) snack(context, 'تم مسح السجل.');
                  },
                ),
                _Tile(
                  icon: Icons.star_border_rounded,
                  title: 'مسح المفضلة',
                  onTap: () async {
                    if (await confirm(context, 'مسح المفضلة', 'سيتم حذف كل القنوات المفضلة.', action: 'مسح')) {
                      await Library.instance.clearFavorites();
                    }
                  },
                ),
                _Tile(
                  icon: Icons.delete_sweep_rounded,
                  title: 'حذف كل البيانات',
                  subtitle: 'القوائم والمفضلة والسجل',
                  danger: true,
                  onTap: () async {
                    if (await confirm(context, 'حذف كل البيانات', 'سيتم حذف جميع القوائم والمفضلة والسجل من هذا الجهاز.', action: 'حذف الكل')) {
                      await Library.instance.clearAll();
                    }
                  },
                ),
              ]),
              _Group(title: 'حول', children: [
                _Tile(
                  icon: Icons.info_outline_rounded,
                  title: 'Jhim_Iptv',
                  subtitle: 'الإصدار $appVersion',
                  onTap: () => showAboutDialog(
                    context: context,
                    applicationName: 'Jhim_Iptv',
                    applicationVersion: appVersion,
                    applicationLegalese:
                        'مشغّل يعمل بالقوائم والروابط التي يضيفها المستخدم بنفسه. لا يحتوي التطبيق على أي قنوات أو روابط، وتُحفظ بياناتك على هاتفك فقط.',
                  ),
                ),
              ]),
            ],
          );
        },
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 22, 6, 8),
          child: Text(title, style: TextStyle(color: context.muted, fontWeight: FontWeight.w800, fontSize: 13)),
        ),
        Container(
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: context.borderCol),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Column(children: children),
          ),
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.title, this.subtitle, this.trailing, this.onTap, this.danger = false});
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? Theme.of(context).colorScheme.error : Theme.of(context).colorScheme.primary;
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, color: color, size: 22),
      ),
      title: Text(title, style: TextStyle(fontWeight: FontWeight.w700, color: danger ? color : null)),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: trailing ?? (onTap != null ? Icon(Icons.chevron_left_rounded, color: context.muted) : null),
    );
  }
}
