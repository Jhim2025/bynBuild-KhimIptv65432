import 'package:flutter/material.dart';
import '../actions.dart';
import '../store.dart';
import '../widgets.dart';

class FavoritesTab extends StatelessWidget {
  const FavoritesTab({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: Library.instance,
        builder: (context, _) {
          final favs = Library.instance.favorites;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 18, 20, 8),
                child: Text('المفضلة', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
              ),
              Expanded(
                child: favs.isEmpty
                    ? const EmptyState(
                        icon: Icons.star_border_rounded,
                        title: 'لا توجد قنوات مفضلة',
                        message: 'اضغط على النجمة بجانب أي قناة لتظهر هنا.',
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 20),
                        itemCount: favs.length,
                        itemBuilder: (context, i) => ChannelTile(
                          channel: favs[i],
                          onTap: () => playChannel(context, favs, i),
                          onLongPress: () => showChannelActions(context, favs, i),
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
