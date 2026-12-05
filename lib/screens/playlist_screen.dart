import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../actions.dart';
import '../playlist.dart';
import '../theme.dart';
import '../widgets.dart';

class PlaylistScreen extends StatefulWidget {
  const PlaylistScreen({super.key, required this.name, required this.content});

  final String name;
  final String content;

  @override
  State<PlaylistScreen> createState() => _PlaylistScreenState();
}

class _PlaylistScreenState extends State<PlaylistScreen> {
  static const String _all = 'الكل';

  List<Channel> _channels = [];
  List<String> _groups = [_all];
  String _group = _all;
  String _query = '';
  bool _loading = true;
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    _parse();
  }

  Future<void> _parse() async {
    final list = await compute(parseM3u, widget.content);
    if (!mounted) return;
    setState(() {
      _channels = list;
      _groups = [_all, ...{for (final c in list) c.group}];
      _loading = false;
    });
  }

  List<Channel> get _visible {
    final q = _query.trim().toLowerCase();
    return _channels.where((c) => (_group == _all || c.group == _group) && (q.isEmpty || c.name.toLowerCase().contains(q))).toList();
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        surfaceTintColor: Colors.transparent,
        title: _searching
            ? TextField(
                autofocus: true,
                decoration: const InputDecoration(hintText: 'ابحث عن قناة…', border: InputBorder.none),
                style: const TextStyle(fontSize: 17),
                onChanged: (v) => setState(() => _query = v),
              )
            : Text(widget.name, style: const TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: _searching ? 'إغلاق البحث' : 'بحث',
            icon: Icon(_searching ? Icons.close_rounded : Icons.search_rounded),
            onPressed: () => setState(() {
              _searching = !_searching;
              if (!_searching) _query = '';
            }),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (_groups.length > 2)
                  SizedBox(
                    height: 50,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      itemCount: _groups.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, i) {
                        final g = _groups[i];
                        return ChoiceChip(
                          label: Text(g),
                          selected: _group == g,
                          showCheckmark: false,
                          shape: const StadiumBorder(),
                          selectedColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.2),
                          onSelected: (_) => setState(() => _group = g),
                        );
                      },
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text('${visible.length} قناة', style: TextStyle(color: context.muted, fontSize: 13)),
                  ),
                ),
                Expanded(
                  child: visible.isEmpty
                      ? const EmptyState(icon: Icons.search_off_rounded, title: 'لا نتائج', message: 'جرّب كلمة بحث أخرى أو مجموعة مختلفة.')
                      : ListView.builder(
                          padding: const EdgeInsets.only(bottom: 20),
                          itemCount: visible.length,
                          itemBuilder: (context, i) => ChannelTile(
                            channel: visible[i],
                            onTap: () => playChannel(context, visible, i),
                            onLongPress: () => showChannelActions(context, visible, i),
                          ),
                        ),
                ),
              ],
            ),
    );
  }
}
