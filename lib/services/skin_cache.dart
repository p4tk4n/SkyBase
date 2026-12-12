import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Downloads Minecraft head skins (from textures.minecraft.net) once and keeps them on disk.
/// In a browser there is no app folder, so skins are only kept in memory for the session.
class SkinCache {
  static final Map<String, Future<ui.Image?>> _mem = {};
  static Directory? _dir;

  static Future<ui.Image?> load(String hash) =>
      _mem.putIfAbsent(hash, () => _load(hash));

  static Future<ui.Image?> _load(String hash) async {
    try {
      if (kIsWeb) {
        final res = await http
            .get(Uri.parse('https://textures.minecraft.net/texture/$hash'))
            .timeout(const Duration(seconds: 15));
        if (res.statusCode != 200) {
          _mem.remove(hash);
          return null;
        }
        final codec = await ui.instantiateImageCodec(res.bodyBytes);
        return (await codec.getNextFrame()).image;
      }
      _dir ??= await _ensureDir();
      final file = File('${_dir!.path}/$hash.png');
      Uint8List bytes;
      if (await file.exists()) {
        bytes = await file.readAsBytes();
      } else {
        final res = await http
            .get(Uri.parse('https://textures.minecraft.net/texture/$hash'))
            .timeout(const Duration(seconds: 15));
        if (res.statusCode != 200) {
          _mem.remove(hash); // allow retry later
          return null;
        }
        bytes = res.bodyBytes;
        await file.writeAsBytes(bytes);
      }
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      return frame.image;
    } catch (_) {
      _mem.remove(hash); // offline etc: retry next time the widget builds
      return null;
    }
  }

  static Future<Directory> _ensureDir() async {
    final base = await getApplicationSupportDirectory();
    final d = Directory('${base.path}/skins');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }
}
