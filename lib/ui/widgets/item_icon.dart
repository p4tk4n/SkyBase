import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/item.dart';
import '../../services/app_state.dart';
import '../../services/format.dart';
import '../../services/skin_cache.dart';
import '../theme.dart';

/// Item picture with a rarity-coloured frame. Looks the item up by [id].
class ItemIcon extends StatelessWidget {
  final String id;
  final double size;
  final bool frame;
  final num? qty;
  const ItemIcon(
    this.id, {
    super.key,
    this.size = 48,
    this.frame = true,
    this.qty,
  });

  @override
  Widget build(BuildContext context) {
    final db = context.read<AppState>().db;
    final item = db.byId(id);
    final color = item == null ? context.pal.textDim : rarityColor(context, item.rarity);
    final pad = frame ? size * 0.14 : 0.0;
    final inner = size - pad * 2;

    Widget pic = _picture(item, inner, db.nameOf(id));
    if (item != null && item.glint) {
      pic = Stack(
        fit: StackFit.expand,
        children: [
          pic,
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    const Color(0x00FFFFFF),
                    const Color(0x40B26BFF),
                    const Color(0x00FFFFFF),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    Widget box = Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(pad),
      decoration: frame
          ? BoxDecoration(
              color: color.withAlpha(26),
              borderRadius: BorderRadius.circular(size * 0.18),
              border: Border.all(color: color.withAlpha(200), width: 1.5),
            )
          : null,
      child: pic,
    );

    if (qty != null) {
      box = Stack(
        clipBehavior: Clip.none,
        children: [
          box,
          Positioned(
            right: 2,
            bottom: 0,
            child: Text(
              fmtNum(qty!),
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: (size * 0.26).clamp(9.0, 13.0),
                shadows: const [
                  Shadow(color: Colors.black, blurRadius: 3),
                  Shadow(color: Colors.black, blurRadius: 3),
                ],
              ),
            ),
          ),
        ],
      );
    }
    return box;
  }

  Widget _picture(Item? item, double s, String name) {
    Widget tile() => _LetterTile(name, s);
    if (item?.icon != null) {
      return Image.asset(
        'assets/${item!.icon}',
        width: s,
        height: s,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.none,
        errorBuilder: (_, __, ___) => tile(),
      );
    }
    if (item?.skin != null) {
      return SkinHead(item!.skin!, s, tile());
    }
    if (id == 'SKYBLOCK_COIN') {
      return Image.asset(
        'assets/vanilla/gold_nugget.png',
        width: s,
        height: s,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.none,
        errorBuilder: (_, __, ___) => tile(),
      );
    }
    return tile();
  }
}

class _LetterTile extends StatelessWidget {
  final String name;
  final double size;
  const _LetterTile(this.name, this.size);
  @override
  Widget build(BuildContext context) {
    final words = name.split(' ').where((w) => w.isNotEmpty).toList();
    final letters = words.isEmpty
        ? '?'
        : (words.length == 1 ? words[0][0] : words[0][0] + words[1][0]);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.pal.surface2,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        letters.toUpperCase(),
        style: TextStyle(
          color: context.pal.textDim,
          fontWeight: FontWeight.w800,
          fontSize: size * 0.4,
        ),
      ),
    );
  }
}

/// Draws the face (plus hat layer) of a Minecraft skin as a pixel-art head.
class SkinHead extends StatefulWidget {
  final String hash;
  final double size;
  final Widget placeholder;
  const SkinHead(this.hash, this.size, this.placeholder, {super.key});
  @override
  State<SkinHead> createState() => _SkinHeadState();
}

class _SkinHeadState extends State<SkinHead> {
  late Future<ui.Image?> _future;
  @override
  void initState() {
    super.initState();
    _future = SkinCache.load(widget.hash);
  }

  @override
  void didUpdateWidget(covariant SkinHead old) {
    super.didUpdateWidget(old);
    if (old.hash != widget.hash) _future = SkinCache.load(widget.hash);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ui.Image?>(
      future: _future,
      builder: (context, snap) {
        final img = snap.data;
        if (img == null) return widget.placeholder;
        return CustomPaint(
          size: Size(widget.size, widget.size),
          painter: _HeadPainter(img),
        );
      },
    );
  }
}

class _HeadPainter extends CustomPainter {
  final ui.Image img;
  _HeadPainter(this.img);
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..filterQuality = FilterQuality.none
      ..isAntiAlias = false;
    final dst = Offset.zero & size;
    canvas.drawImageRect(img, const Rect.fromLTWH(8, 8, 8, 8), dst, paint);
    if (img.width >= 64 && img.height >= 16) {
      canvas.drawImageRect(img, const Rect.fromLTWH(40, 8, 8, 8), dst, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _HeadPainter old) => old.img != img;
}
