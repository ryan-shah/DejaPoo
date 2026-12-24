import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Rasterises the [RepaintBoundary] with [key] to PNG bytes.
///
/// `RenderRepaintBoundary.toImage` rasterises its own layer at its own logical
/// size and ignores ancestor transforms, so an on-screen preview scaled by a
/// [FittedBox] still exports at full resolution. The default [pixelRatio]
/// keeps text crisp when the PNG is viewed full-screen.
Future<Uint8List> capturePng(GlobalKey key, {double pixelRatio = 3}) async {
  final RenderRepaintBoundary boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final ui.Image image = await boundary.toImage(pixelRatio: pixelRatio);
  try {
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    if (data == null) {
      throw StateError('Could not encode the image');
    }
    return data.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}
