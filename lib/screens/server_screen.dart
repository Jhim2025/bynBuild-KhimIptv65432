import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../actions.dart';
import '../playlist.dart';
import '../settings.dart';
import '../theme.dart';

// يجلب ملف M3U من خادم يملكه المستخدم عبر http أو https، بمصادقة Basic اختيارية.
// لا تُحفظ كلمة المرور على الجهاز، وتُحفظ القائمة التي تُجلب فقط.
class ServerScreen extends StatefulWidget {
  const ServerScreen({super.key, required this.onFetched});

  final Future<void> Function(String name, String content) onFetched;

  @override
  State<ServerScreen> createState() => _ServerScreenState();
}

class _ServerScreenState extends State<ServerScreen> {
  final TextEditingController _host = TextEditingController();
  final TextEditingController _port = TextEditingController(text: '443');
  final TextEditingController _path = TextEditingController(text: '/playlist.m3u');
  final TextEditingController _user = TextEditingController();
  final TextEditingController _pass = TextEditingController();
  String _scheme = 'https';
  bool _busy = false;
  bool _showPass = false;
  String? _error;

  @override
  void dispose() {
    _host.dispose();
    _port.dispose();
    _path.dispose();
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  void _setScheme(String scheme) {
    setState(() {
      // نغيّر المنفذ تلقائيًا فقط إن كان ما زال على قيمته الافتراضية
      if (_port.text.trim() == '443' && scheme == 'http') _port.text = '80';
      if (_port.text.trim() == '80' && scheme == 'https') _port.text = '443';
      _scheme = scheme;
    });
  }

  Future<void> _fetch() async {
    final host = _host.text.trim().toLowerCase();
    final port = int.tryParse(_port.text.trim());
    var path = _path.text.trim();
    if (!path.startsWith('/')) path = '/$path';

    if (!RegExp(r'^[a-z0-9.-]+$').hasMatch(host)) {
      setState(() => _error = 'اكتب اسم الخادم أو عنوانه فقط، بدون http:// ولا مسار.');
      return;
    }
    if (port == null || port < 1 || port > 65535) {
      setState(() => _error = 'المنفذ يجب أن يكون رقمًا بين 1 و 65535.');
      return;
    }

    // المسار قد يحمل استعلامًا مثل /get.php?username=...
    final q = path.indexOf('?');
    final uri = Uri(
      scheme: _scheme,
      host: host,
      port: port,
      path: q >= 0 ? path.substring(0, q) : path,
      query: q >= 0 && q < path.length - 1 ? path.substring(q + 1) : null,
    );

    final headers = <String, String>{'User-Agent': AppSettings.instance.userAgent};
    if (_user.text.isNotEmpty) {
      headers['Authorization'] = 'Basic ${base64Encode(utf8.encode('${_user.text}:${_pass.text}'))}';
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await http.get(uri, headers: headers).timeout(const Duration(seconds: 40));
      if (res.statusCode == 401 || res.statusCode == 403) {
        throw Exception('اسم المستخدم أو كلمة المرور غير صحيحة.');
      }
      if (res.statusCode != 200) throw Exception('الخادم رد برمز ${res.statusCode}.');
      if (res.bodyBytes.length > maxPlaylistBytes) throw Exception('الملف أكبر من 5 ميغابايت.');

      final content = utf8.decode(res.bodyBytes, allowMalformed: true);
      final channels = await compute(parseM3u, content);
      if (channels.isEmpty) throw Exception('الملف لا يحتوي روابط بث صالحة.');

      await widget.onFetched(host, content);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = 'تعذّر الجلب: ${friendlyError(e)}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        surfaceTintColor: Colors.transparent,
        title: const Text('خادمي', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Text('أدخل بيانات خادمك الذي تملكه لجلب ملف M3U منه.', style: TextStyle(color: context.muted)),
          const SizedBox(height: 16),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'https', label: Text('HTTPS'), icon: Icon(Icons.lock_rounded)),
              ButtonSegment(value: 'http', label: Text('HTTP'), icon: Icon(Icons.lock_open_rounded)),
            ],
            selected: {_scheme},
            onSelectionChanged: (v) => _setScheme(v.first),
          ),
          if (_scheme == 'http')
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('تنبيه: اتصال HTTP غير مشفّر، وقد تمرّ بيانات الدخول بدون حماية.',
                  style: TextStyle(color: theme.colorScheme.error, fontSize: 12.5)),
            ),
          const SizedBox(height: 14),
          TextField(
            controller: _host,
            keyboardType: TextInputType.url,
            textDirection: TextDirection.ltr,
            autocorrect: false,
            decoration: fieldDecoration(context, 'العنوان (host)', hint: 'my-server.example.com'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              SizedBox(
                width: 110,
                child: TextField(
                  controller: _port,
                  keyboardType: TextInputType.number,
                  textDirection: TextDirection.ltr,
                  decoration: fieldDecoration(context, 'المنفذ'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _path,
                  textDirection: TextDirection.ltr,
                  autocorrect: false,
                  decoration: fieldDecoration(context, 'المسار', hint: '/playlist.m3u'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _user,
            textDirection: TextDirection.ltr,
            autocorrect: false,
            decoration: fieldDecoration(context, 'اسم المستخدم (اختياري)'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _pass,
            obscureText: !_showPass,
            textDirection: TextDirection.ltr,
            decoration: fieldDecoration(
              context,
              'كلمة المرور',
              suffix: IconButton(
                icon: Icon(_showPass ? Icons.visibility_off_rounded : Icons.visibility_rounded),
                onPressed: () => setState(() => _showPass = !_showPass),
              ),
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _busy ? null : _fetch,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: const Icon(Icons.cloud_download_rounded),
            label: Text(_busy ? 'جارٍ الجلب…' : 'اجلب القائمة', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          ),
          if (_busy) ...[
            const SizedBox(height: 12),
            ClipRRect(borderRadius: BorderRadius.circular(8), child: const LinearProgressIndicator(minHeight: 5)),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: 16),
          Text(
            'تُحفظ القائمة على الهاتف، ولا تُحفظ كلمة المرور. يمكنك وضع الاستعلام في المسار مثل /get.php?username=...',
            style: TextStyle(color: context.muted, fontSize: 12.5, height: 1.5),
          ),
        ],
      ),
    );
  }
}
