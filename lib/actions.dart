import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'external.dart';
import 'playlist.dart';
import 'screens/player_screen.dart';
import 'settings.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';

void snack(BuildContext context, String text, {String? actionLabel, VoidCallback? onAction}) {
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(
    content: Text(text),
    behavior: SnackBarBehavior.floating,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    action: actionLabel == null ? null : SnackBarAction(label: actionLabel, onPressed: onAction ?? () {}),
  ));
}

/// يقبل http و https فقط. إن لم يكتب المستخدم البروتوكول يُضاف http://
String? normalizeUrl(String input) {
  var s = input.trim().replaceAll(RegExp(r'[\u200B-\u200F\uFEFF]'), '');
  if (s.isEmpty) return null;
  if (!RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*://').hasMatch(s)) s = 'http://$s';
  final uri = Uri.tryParse(s);
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https') || uri.host.isEmpty) return null;
  return s;
}

String friendlyError(Object e) {
  if (e is TimeoutException) return 'انتهت مهلة الاتصال.';
  if (e is HandshakeException || e is TlsException) {
    return 'شهادة الأمان (SSL) غير صالحة. إن كان الخادم يدعم http فجرّب الرابط بـ http://';
  }
  if (e is SocketException) return 'تعذّر الاتصال بالخادم. تحقق من الرابط والإنترنت.';
  if (e is FormatException) return 'الرابط غير صالح.';
  return e.toString().replaceFirst('Exception: ', '');
}

/// يشغّل القناة حسب خيار المشغّل في الإعدادات (داخلي أو خارجي)
Future<void> playChannel(BuildContext context, List<Channel> list, int index) async {
  final mode = AppSettings.instance.playerMode;
  if (mode == PlayerMode.builtIn) {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PlayerScreen(channels: list, index: index)),
    );
    return;
  }
  await playExternal(context, list[index], list: list, index: index);
}

Future<void> playExternal(BuildContext context, Channel c,
    {List<Channel>? list, int index = 0, PlayerMode? mode}) async {
  var m = mode ?? AppSettings.instance.playerMode;
  if (m == PlayerMode.builtIn) m = PlayerMode.chooser;
  final ok = await openExternal(c, mode: m);
  if (ok) {
    Library.instance.addRecent(c);
    return;
  }
  if (!context.mounted) return;
  snack(
    context,
    m == PlayerMode.vlc
        ? 'VLC غير مثبّت على هذا الجهاز.'
        : m == PlayerMode.mx
            ? 'MX Player غير مثبّت على هذا الجهاز.'
            : 'لا يوجد مشغّل خارجي مثبّت.',
    actionLabel: 'تشغيل داخلي',
    onAction: () {
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => PlayerScreen(channels: list ?? [c], index: list == null ? 0 : index),
      ));
    },
  );
}

/// قائمة خيارات القناة (ضغطة مطوّلة)
Future<void> showChannelActions(BuildContext context, List<Channel> list, int index) {
  final c = list[index];
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (ctx) {
      Widget item(IconData icon, String label, VoidCallback onTap) => ListTile(
            leading: Icon(icon),
            title: Text(label),
            onTap: () {
              Navigator.pop(ctx);
              onTap();
            },
          );
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Row(
                children: [
                  ChannelLogo(channel: c, size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(c.name,
                        maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  ),
                ],
              ),
            ),
            item(Icons.play_circle_rounded, 'تشغيل في مشغّل التطبيق', () {
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => PlayerScreen(channels: list, index: index)));
            }),
            item(Icons.open_in_new_rounded, 'تشغيل في مشغّل خارجي', () {
              final mode = AppSettings.instance.playerMode;
              playExternal(context, c, list: list, index: index, mode: mode == PlayerMode.builtIn ? PlayerMode.chooser : mode);
            }),
            item(
              Library.instance.isFav(c.url) ? Icons.star_rounded : Icons.star_border_rounded,
              Library.instance.isFav(c.url) ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة',
              () => Library.instance.toggleFav(c),
            ),
            item(Icons.copy_rounded, 'نسخ رابط البث', () async {
              await Clipboard.setData(ClipboardData(text: c.url));
              if (context.mounted) snack(context, 'تم نسخ الرابط.');
            }),
            const SizedBox(height: 8),
          ],
        ),
      );
    },
  );
}

class FieldSpec {
  const FieldSpec(this.label, {this.hint, this.maxLines = 1, this.ltr = false, this.initial = '', this.optional = false});
  final String label;
  final String? hint;
  final int maxLines;
  final bool ltr;
  final String initial;
  final bool optional;
}

/// نموذج إدخال في ورقة سفلية. يعيد قيم الحقول بالترتيب أو null عند الإلغاء.
Future<List<String>?> showFormSheet(
  BuildContext context, {
  required String title,
  String? subtitle,
  required String action,
  required List<FieldSpec> fields,
}) {
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (ctx) => _FormSheet(title: title, subtitle: subtitle, action: action, fields: fields),
  );
}

class _FormSheet extends StatefulWidget {
  const _FormSheet({required this.title, this.subtitle, required this.action, required this.fields});
  final String title;
  final String? subtitle;
  final String action;
  final List<FieldSpec> fields;

  @override
  State<_FormSheet> createState() => _FormSheetState();
}

class _FormSheetState extends State<_FormSheet> {
  late final List<TextEditingController> _controllers =
      widget.fields.map((f) => TextEditingController(text: f.initial)).toList();
  String? _error;

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    final values = _controllers.map((c) => c.text.trim()).toList();
    for (var i = 0; i < widget.fields.length; i++) {
      if (!widget.fields[i].optional && values[i].isEmpty) {
        setState(() => _error = 'أكمل الحقول المطلوبة.');
        return;
      }
    }
    Navigator.pop(context, values);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            if (widget.subtitle != null) ...[
              const SizedBox(height: 4),
              Text(widget.subtitle!, style: TextStyle(color: context.muted)),
            ],
            const SizedBox(height: 16),
            for (var i = 0; i < widget.fields.length; i++) ...[
              TextField(
                controller: _controllers[i],
                autofocus: i == 0,
                maxLines: widget.fields[i].maxLines,
                minLines: widget.fields[i].maxLines > 1 ? 4 : 1,
                textDirection: widget.fields[i].ltr ? TextDirection.ltr : null,
                keyboardType: widget.fields[i].ltr ? TextInputType.url : TextInputType.text,
                decoration: fieldDecoration(
                  context,
                  widget.fields[i].optional ? '${widget.fields[i].label} (اختياري)' : widget.fields[i].label,
                  hint: widget.fields[i].hint,
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            FilledButton(
              onPressed: _submit,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(widget.action, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }
}

Future<bool> confirm(BuildContext context, String title, String message, {String action = 'حذف'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
      ],
    ),
  );
  return r == true;
}
