import 'package:flutter/material.dart';
import 'playlist.dart';
import 'store.dart';
import 'theme.dart';

class GradientIcon extends StatelessWidget {
  const GradientIcon({super.key, required this.icon, this.size = 48, this.iconSize = 24});
  final IconData icon;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: Brand.gradient,
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(icon, color: Colors.white, size: iconSize),
    );
  }
}

class ChannelLogo extends StatelessWidget {
  const ChannelLogo({super.key, required this.channel, this.size = 52});
  final Channel channel;
  final double size;

  Widget _fallback(BuildContext context) {
    final letter = channel.name.trim().isEmpty ? '?' : String.fromCharCode(channel.name.trim().runes.first).toUpperCase();
    return Container(
      alignment: Alignment.center,
      decoration: const BoxDecoration(gradient: Brand.gradient),
      child: Text(letter, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: size * 0.42)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.28),
      child: SizedBox(
        width: size,
        height: size,
        child: channel.logo.isEmpty
            ? _fallback(context)
            : Container(
                color: context.isDark ? const Color(0xFF1E2430) : const Color(0xFFF0F1F6),
                padding: EdgeInsets.all(size * 0.08),
                child: Image.network(
                  channel.logo,
                  fit: BoxFit.contain,
                  cacheWidth: (size * 3).round(),
                  errorBuilder: (context, error, stack) => _fallback(context),
                ),
              ),
      ),
    );
  }
}

class ChannelTile extends StatelessWidget {
  const ChannelTile({super.key, required this.channel, required this.onTap, this.onLongPress});
  final Channel channel;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Container(
        decoration: BoxDecoration(
          color: context.cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: context.borderCol),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            onLongPress: onLongPress,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
              child: Row(
                children: [
                  ChannelLogo(channel: channel),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(channel.name,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                        const SizedBox(height: 2),
                        Text(channel.group, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: context.muted, fontSize: 12.5)),
                      ],
                    ),
                  ),
                  ListenableBuilder(
                    listenable: Library.instance,
                    builder: (context, _) {
                      final fav = Library.instance.isFav(channel.url);
                      return IconButton(
                        tooltip: fav ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة',
                        icon: Icon(fav ? Icons.star_rounded : Icons.star_border_rounded, color: fav ? Colors.amber : context.muted),
                        onPressed: () => Library.instance.toggleFav(channel),
                      );
                    },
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

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
      child: Row(
        children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.message});
  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(color: context.cardBg, shape: BoxShape.circle, border: Border.all(color: context.borderCol)),
              child: Icon(icon, size: 38, color: context.muted),
            ),
            const SizedBox(height: 16),
            Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center, style: TextStyle(color: context.muted, height: 1.5)),
          ],
        ),
      ),
    );
  }
}
