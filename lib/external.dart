import 'package:android_intent_plus/android_intent.dart';
import 'playlist.dart';
import 'settings.dart';

const String vlcPackage = 'org.videolan.vlc';
const List<String> mxPackages = ['com.mxtech.videoplayer.ad', 'com.mxtech.videoplayer.pro'];

AndroidIntent _intent(Channel c, {String? package}) => AndroidIntent(
      action: 'action_view',
      data: c.url,
      type: 'video/*',
      package: package,
      arguments: {'title': c.name},
    );

Future<bool> _canOpen(Channel c, {String? package}) async {
  try {
    return (await _intent(c, package: package).canResolveActivity()) == true;
  } catch (_) {
    return false;
  }
}

/// هل التطبيق ذو الحزمة المعطاة مثبّت ويقبل فتح روابط الفيديو؟
Future<bool> isPlayerInstalled(List<String> packages) async {
  const probe = Channel(name: '', url: 'http://example.com/live.m3u8', group: '');
  for (final p in packages) {
    if (await _canOpen(probe, package: p)) return true;
  }
  return false;
}

/// يفتح القناة في مشغّل خارجي حسب الاختيار. يعيد false إن لم يوجد مشغّل.
Future<bool> openExternal(Channel c, {PlayerMode mode = PlayerMode.chooser}) async {
  final packages = switch (mode) {
    PlayerMode.vlc => [vlcPackage],
    PlayerMode.mx => mxPackages,
    _ => <String>[],
  };

  for (final p in packages) {
    if (await _canOpen(c, package: p)) {
      try {
        await _intent(c, package: p).launch();
        return true;
      } catch (_) {}
    }
  }

  // اختيار المشغّل من قائمة التطبيقات المثبّتة
  if (!await _canOpen(c)) return false;
  try {
    await _intent(c).launchChooser('اختر المشغّل');
    return true;
  } catch (_) {
    return false;
  }
}
