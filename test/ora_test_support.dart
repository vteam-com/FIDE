import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fpaint/fpaint.dart';

/// Width and height of the image [layeredOra] makes.
const int oraSide = 8;

/// Where the top layer of [layeredOra] starts, across and down; it covers
/// the rest of the image.
const int oraTopLayerStart = 4;

/// An ORA file of [oraSide] by [oraSide] pixels no fPaint wrote: an opaque
/// red layer, under a blue one of opacity 0.5 from [oraTopLayerStart] on.
final Uint8List halfOpaqueOra = base64Decode(
  'UEsDBAoAAAAAALRmnV3HmvCMEAAAABAAAAAIAAAAbWltZXR5cGVpbWFnZS9vcGVucmFzdGVy'
  'UEsDBBQAAgAIALRmnV3te2YAtgAAABwBAAAJAAAAc3RhY2sueG1sXY/BCsIwEETvfsUy97YR'
  'FUSa9uYX6AfEGGqwyYYmVPv3thFUvCy7wzBvp26frqfRDNGyl1iXAmS85qv1ncT5dCz2aJtV'
  'bZ3qzNcnSlFuQA+JPei2zKaOSen7bO3VZAbyyhmJxAEUBy1xVUlV81kG34GeElvQlCcHpW2a'
  'ltAdaLTRXmyfhbz3BqTZBY42mYKDRBy7w5xZ8PwOqj/ihVNi9wt9Kx+uyFzxw11KLzHVu0Fd'
  '5bLN6gVQSwMEFAACAAgAw2adXU2ddhdKAAAATwAAAA8AAABkYXRhL2JvdHRvbS5wbmfrDPBz'
  '5+WS4mJgYOD19HAJAtIcIMzBBiSP8O/rBlJini6OIRKXk/+cP/BhPiN/QpICQ1s7E4NQNBNf'
  'p7yGGFAFg6ern8s6p4QmAFBLAwQUAAIACADDZp1d8bqzzUoAAABOAAAADAAAAGRhdGEvdG9w'
  'LnBuZ+sM8HPn5ZLiYmBg4PX0cAkC0iwgzMEGJFd+nFcHpEQ9XRxDOK4npyT8+D+fkdPAcAHj'
  'ISaGxstMbNPflpYCFTB4uvq5rHNKaAIAUEsBAh4DCgAAAAAAtGadXcea8IwQAAAAEAAAAAgA'
  'AAAAAAAAAAAAAKSBAAAAAG1pbWV0eXBlUEsBAh4DFAACAAgAtGadXe17ZgC2AAAAHAEAAAkA'
  'AAAAAAAAAQAAAKSBNgAAAHN0YWNrLnhtbFBLAQIeAxQAAgAIAMNmnV1NnXYXSgAAAE8AAAAP'
  'AAAAAAAAAAAAAACkgRMBAABkYXRhL2JvdHRvbS5wbmdQSwECHgMUAAIACADDZp1d8bqzzUoA'
  'AABOAAAADAAAAAAAAAAAAAAApIGKAQAAZGF0YS90b3AucG5nUEsFBgAAAAAEAAQA5AAAAP4B'
  'AAAAAA==',
);

/// An ORA file of [oraSide] by [oraSide] pixels: a [bottom] layer, a [top]
/// one from [oraTopLayerStart] on, and over both a hidden green one. Calls
/// the engine: inside `runAsync` in a widget test.
Future<Uint8List> layeredOra({
  ui.Color bottom = const ui.Color(0xFFFF0000),
  ui.Color top = const ui.Color(0xFF0000FF),
}) => _oraOf((document) {
  document
      .addTop(name: 'Bottom')
      .addImage(imageToAdd: _square(oraSide, bottom));
  document
      .addTop(name: 'Top')
      .addImage(
        imageToAdd: _square(oraSide - oraTopLayerStart, top),
        offset: _topLayerOffset,
      );
  document.addTop(name: 'Hidden')
    ..addImage(imageToAdd: _square(oraSide, const ui.Color(0xFF00FF00)))
    ..isVisible = false;
});

/// An ORA file of [oraSide] by [oraSide] pixels: a red layer from
/// [oraTopLayerStart] on, and clipped to it a blue one covering the image.
/// Calls the engine, as [layeredOra] does.
Future<Uint8List> clippedOra() => _oraOf((document) {
  document
      .addTop(name: 'Base')
      .addImage(
        imageToAdd: _square(
          oraSide - oraTopLayerStart,
          const ui.Color(0xFFFF0000),
        ),
        offset: _topLayerOffset,
      );
  document.addTop(name: 'Clipped')
    ..addImage(imageToAdd: _square(oraSide, const ui.Color(0xFF0000FF)))
    ..isClippedToBelow = true;
});

/// Where a layer starting at [oraTopLayerStart] is placed.
final ui.Offset _topLayerOffset = ui.Offset(
  oraTopLayerStart.toDouble(),
  oraTopLayerStart.toDouble(),
);

/// The ORA file of [oraSide] by [oraSide] pixels holding the layers
/// [addLayers] adds.
Future<Uint8List> _oraOf(void Function(LayersProvider) addLayers) async {
  final document = LayersProvider();
  await document.replaceAll(
    canvasSize: ui.Size.square(oraSide.toDouble()),
    addLayers: () async => addLayers(document),
  );
  final bytes = await prepareOraBytes(document);
  document.dispose();
  return bytes;
}

/// A square of [side] pixels filled with [color].
ui.Image _square(int side, ui.Color color) {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(color, ui.BlendMode.src);
  return recorder.endRecording().toImageSync(side, side);
}
