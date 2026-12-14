// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:convert' show base64;
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_graphics/src/listener.dart';
import 'package:vector_graphics/vector_graphics_compat.dart';
import 'package:vector_graphics_compiler/vector_graphics_compiler.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  const svgString = '''
<svg width="10" height="10">
  <rect x="0" y="0" height="15" width="15" fill="black" />
</svg>
''';

  const bluePngPixel =
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPj/HwADBwIAMCbHYQAAAABJRU5ErkJggg==';

  late ByteData vectorGraphicBuffer;

  setUpAll(() async {
    final Uint8List bytes = encodeSvg(
      xml: svgString,
      debugName: 'test',
      enableClippingOptimizer: false,
      enableMaskingOptimizer: false,
      enableOverdrawOptimizer: false,
    );
    vectorGraphicBuffer = bytes.buffer.asByteData();
  });

  setUp(() {
    imageCache.clear();
    imageCache.clearLiveImages();
  });

  test('decode without clip', () async {
    final PictureInfo info = await decodeVectorGraphics(
      vectorGraphicBuffer,
      locale: ui.PlatformDispatcher.instance.locale,
      textDirection: ui.TextDirection.ltr,
      clipViewbox: true,
      loader: const AssetBytesLoader('test'),
    );
    final ui.Image image = info.picture.toImageSync(15, 15);
    final Uint32List imageBytes = (await image.toByteData())!.buffer.asUint32List();
    expect(imageBytes.first, 0xFF000000);
    expect(imageBytes.last, 0x00000000);
  }, skip: kIsWeb);

  test('decode with clip', () async {
    final PictureInfo info = await decodeVectorGraphics(
      vectorGraphicBuffer,
      locale: ui.PlatformDispatcher.instance.locale,
      textDirection: ui.TextDirection.ltr,
      clipViewbox: false,
      loader: const AssetBytesLoader('test'),
    );
    final ui.Image image = info.picture.toImageSync(15, 15);
    final Uint32List imageBytes = (await image.toByteData())!.buffer.asUint32List();
    expect(imageBytes.first, 0xFF000000);
    expect(imageBytes.last, 0xFF000000);
  }, skip: kIsWeb);

  for (final ui.TextDirection direction in ui.TextDirection.values) {
    test('Text is drawn under ${direction.name}', () async {
      final Uint8List bytes = encodeSvg(
        xml: '<svg width="100" height="40"><text x="10" y="30" font-size="20">AB</text></svg>',
        debugName: 'text',
        enableClippingOptimizer: false,
        enableMaskingOptimizer: false,
        enableOverdrawOptimizer: false,
      );
      final PictureInfo info = await decodeVectorGraphics(
        bytes.buffer.asByteData(),
        locale: ui.PlatformDispatcher.instance.locale,
        textDirection: direction,
        clipViewbox: true,
        loader: const AssetBytesLoader('test'),
      );
      final ui.Image image = info.picture.toImageSync(100, 40);
      final Uint32List pixels = (await image.toByteData())!.buffer.asUint32List();
      final int firstPainted = pixels.indexWhere((int p) => p != 0);
      expect(firstPainted, isNot(-1), reason: 'no text was drawn');
      // The test font's glyphs are filled squares, so ink starts at x.
      final int leftmostColumn = Iterable<int>.generate(
        pixels.length,
      ).where((int i) => pixels[i] != 0).map((int i) => i % 100).reduce(math.min);
      expect(leftmostColumn, closeTo(10, 1));
    }, skip: kIsWeb);
  }

  test('Scales image correctly', () async {
    final factory = TestPictureFactory();
    final listener = FlutterVectorGraphicsListener(pictureFactory: factory);
    listener.onImage(0, 0, base64.decode(bluePngPixel));
    await listener.waitForImageDecode();
    listener.onDrawImage(0, 10, 10, 30, 30, null);
    final Invocation drawRect = factory.fakeCanvases.first.invocations.single;
    expect(drawRect.isMethod, true);
    expect(drawRect.memberName, #drawImageRect);
    expect(drawRect.positionalArguments[1], const ui.Rect.fromLTRB(0, 0, 1, 1));
    expect(drawRect.positionalArguments[2], const ui.Rect.fromLTRB(10, 10, 40, 40));
  });

  test('Pattern start clips the new canvas', () async {
    final factory = TestPictureFactory();
    final listener = FlutterVectorGraphicsListener(pictureFactory: factory);
    listener.onPatternStart(0, 0, 0, 100, 100, Matrix4.identity().storage);
    final Invocation clipRect = factory.fakeCanvases.last.invocations.single;
    expect(clipRect.isMethod, true);
    expect(clipRect.memberName, #clipRect);
    expect(clipRect.positionalArguments.single, const ui.Rect.fromLTRB(0, 0, 100, 100));
  });

  // A pattern fill whose paint (opaque white) a later white draw shares.
  const patternThenWhite = '''
<svg width="40" height="20">
  <defs>
    <pattern id="p" width="10" height="10" patternUnits="userSpaceOnUse">
      <rect width="5" height="5" fill="#ff0000"/>
    </pattern>
  </defs>
  <rect width="10" height="10" fill="url(#p)"/>
  %s
</svg>
''';

  Future<Uint32List> renderPixels(String svg) async {
    final Uint8List bytes = encodeSvg(
      xml: svg,
      debugName: 'pattern',
      enableClippingOptimizer: false,
      enableMaskingOptimizer: false,
      enableOverdrawOptimizer: false,
    );
    final PictureInfo info = await decodeVectorGraphics(
      bytes.buffer.asByteData(),
      locale: ui.PlatformDispatcher.instance.locale,
      textDirection: ui.TextDirection.ltr,
      clipViewbox: true,
      loader: const AssetBytesLoader('test'),
    );
    final ui.Image image = info.picture.toImageSync(40, 20);
    return (await image.toByteData())!.buffer.asUint32List();
  }

  test('A pattern fill does not carry over to a later path with the same paint', () async {
    final Uint32List pixels = await renderPixels(
      patternThenWhite.replaceFirst('%s', '<rect x="20" width="10" height="10" fill="#ffffff"/>'),
    );
    expect(pixels[2 * 40 + 2], 0xFF0000FF, reason: 'the pattern draws');
    expect(pixels[2 * 40 + 22], 0xFFFFFFFF);
    expect(pixels[7 * 40 + 27], 0xFFFFFFFF);
  }, skip: kIsWeb);

  test('A pattern fill does not carry over to later text with the same paint', () async {
    final Uint32List pixels = await renderPixels(
      patternThenWhite.replaceFirst(
        '%s',
        '<text x="20" y="15" font-size="10" fill="#ffffff">A</text>',
      ),
    );
    // The test font's glyphs are filled squares.
    expect(pixels[12 * 40 + 24], 0xFFFFFFFF);
  }, skip: kIsWeb);

  test('A pattern fill on text does not carry over to a later path with the same paint', () async {
    final Uint32List pixels = await renderPixels('''
<svg width="40" height="20">
  <defs>
    <pattern id="p" width="10" height="10" patternUnits="userSpaceOnUse">
      <rect width="5" height="5" fill="#ff0000"/>
    </pattern>
  </defs>
  <text x="0" y="15" font-size="10" fill="url(#p)">A</text>
  <rect x="20" width="10" height="10" fill="#ffffff"/>
</svg>
''');
    expect(pixels[12 * 40 + 4], 0xFF0000FF, reason: 'the pattern draws');
    expect(pixels[2 * 40 + 22], 0xFFFFFFFF);
    expect(pixels[7 * 40 + 27], 0xFFFFFFFF);
  }, skip: kIsWeb);

  test('Text position is respected', () async {
    final factory = TestPictureFactory();
    final listener = FlutterVectorGraphicsListener(pictureFactory: factory);
    listener.onPaintObject(
      color: const ui.Color(0xff000000).toARGB32(),
      strokeCap: null,
      strokeJoin: null,
      blendMode: BlendMode.srcIn.index,
      strokeMiterLimit: null,
      strokeWidth: null,
      paintStyle: ui.PaintingStyle.fill.index,
      id: 0,
      shaderId: null,
    );
    listener.onTextPosition(0, 10, 10, null, null, true, null);
    listener.onUpdateTextPosition(0);
    listener.onTextConfig('foo', null, 0, 0, 16, 0, 0, 0, 0);
    await listener.onDrawText(0, 0, null, null);
    await listener.onDrawText(0, 0, null, null);
    // Force flush of the pending anchored chunk by starting a new one.
    listener.onTextPosition(1, 0, 0, null, null, true, null);
    listener.onUpdateTextPosition(1);

    final Invocation drawParagraph0 = factory.fakeCanvases.last.invocations[0];
    final Invocation drawParagraph1 = factory.fakeCanvases.last.invocations[1];

    expect(drawParagraph0.memberName, #drawParagraph);
    // Only checking the X because Y seems to vary a bit by platform within
    // acceptable range. X is what gets managed by the listener anyway.
    expect((drawParagraph0.positionalArguments[1] as Offset).dx, 10);

    expect(drawParagraph1.memberName, #drawParagraph);
    expect((drawParagraph1.positionalArguments[1] as Offset).dx, 58);
  });

  test('Text anchor middle centers the entire chunk across tspans', () async {
    // SVG: <text x="100" y="50" text-anchor="middle">
    //        <tspan>ABCDEFG</tspan><tspan>ABCDEFG</tspan>
    //      </text>
    // Per SVG spec, the concatenation of both tspans forms a single
    // anchored chunk that should be centered around x=100.
    final factory = TestPictureFactory();
    final listener = FlutterVectorGraphicsListener(pictureFactory: factory);
    listener.onPaintObject(
      color: const ui.Color(0xffff0000).toARGB32(),
      strokeCap: null,
      strokeJoin: null,
      blendMode: BlendMode.srcIn.index,
      strokeMiterLimit: null,
      strokeWidth: null,
      paintStyle: ui.PaintingStyle.fill.index,
      id: 0,
      shaderId: null,
    );
    listener.onTextPosition(0, 100, 50, null, null, true, null);
    listener.onUpdateTextPosition(0);
    // xAnchorMultiplier = 0.5 corresponds to text-anchor="middle".
    listener.onTextConfig('ABCDEFG', null, 0.5, 0, 16, 0, 0, 0, 0);
    await listener.onDrawText(0, 0, null, null);
    // The parser emits a TextPosition for every <tspan>, including those
    // with no x/y. That must NOT break the current anchored chunk.
    listener.onTextPosition(1, null, null, null, null, false, null);
    listener.onUpdateTextPosition(1);
    listener.onTextConfig('ABCDEFG', null, 0.5, 0, 16, 0, 0, 0, 1);
    await listener.onDrawText(1, 0, null, null);
    // Force flush of the pending anchored chunk by starting a new one.
    listener.onTextPosition(2, 0, 0, null, null, true, null);
    listener.onUpdateTextPosition(2);

    final Invocation drawParagraph0 = factory.fakeCanvases.last.invocations[0];
    final Invocation drawParagraph1 = factory.fakeCanvases.last.invocations[1];
    expect(drawParagraph0.memberName, #drawParagraph);
    expect(drawParagraph1.memberName, #drawParagraph);

    final double dx0 = (drawParagraph0.positionalArguments[1] as Offset).dx;
    final double dx1 = (drawParagraph1.positionalArguments[1] as Offset).dx;

    // The chunk is two equal tspans of width w. text-anchor="middle" centers
    // the whole chunk (total width 2w) around x=100, so:
    //   dx0 = 100 - w   (left tspan)
    //   dx1 = 100       (right tspan)
    // Therefore the second tspan should start exactly at the original x=100.
    expect(dx1, 100, reason: 'second tspan should start at the original x');
    final double w = 100 - dx0;
    expect(dx1 - dx0, w, reason: 'tspans should be contiguous within the chunk');
  });

  test('should assert when imageId is invalid', () async {
    final factory = TestPictureFactory();
    final listener = FlutterVectorGraphicsListener(pictureFactory: factory);
    listener.onImage(0, 0, base64.decode(bluePngPixel));
    await listener.waitForImageDecode();
    expect(() => listener.onDrawImage(2, 10, 10, 100, 100, null), throwsAssertionError);
  });

  group('parseFontFamilies', () {
    test('returns no families for a missing font-family', () {
      expect(parseFontFamilies(null), isEmpty);
      expect(parseFontFamilies(''), isEmpty);
    });

    test('returns a single family unchanged', () {
      expect(parseFontFamilies('Roboto'), <String>['Roboto']);
      expect(parseFontFamilies('Open Sans'), <String>['Open Sans']);
    });

    test('splits a list into the family and its fallbacks', () {
      expect(parseFontFamilies('Roboto, sans-serif'), <String>['Roboto', 'sans-serif']);
      expect(parseFontFamilies('NoSuchFont,Roboto ,  serif'), <String>[
        'NoSuchFont',
        'Roboto',
        'serif',
      ]);
    });

    test('removes quotes around family names', () {
      expect(parseFontFamilies("'Open Sans', sans-serif"), <String>['Open Sans', 'sans-serif']);
      expect(parseFontFamilies(' "Roboto" ,serif'), <String>['Roboto', 'serif']);
    });

    test('skips empty entries', () {
      expect(parseFontFamilies('Roboto, , sans-serif,'), <String>['Roboto', 'sans-serif']);
      expect(parseFontFamilies("''"), isEmpty);
    });
  });

  test('Paint blur is applied to paint', () async {
    final factory = TestPictureFactory();
    final listener = FlutterVectorGraphicsListener(pictureFactory: factory);

    listener.onPaintObject(
      color: const ui.Color(0xff000000).toARGB32(),
      strokeCap: null,
      strokeJoin: null,
      blendMode: BlendMode.srcIn.index,
      strokeMiterLimit: null,
      strokeWidth: null,
      paintStyle: ui.PaintingStyle.fill.index,
      id: 0,
      shaderId: null,
    );

    listener.onPaintBlur(0, 5.0, 10.0);

    listener.onPathStart(0, 0);
    listener.onPathMoveTo(0, 0);
    listener.onPathLineTo(10, 10);
    listener.onPathFinished();

    await listener.onDrawPath(0, 0, null);

    final Invocation drawPath = factory.fakeCanvases.single.invocations.single;
    expect(drawPath.isMethod, true);
    expect(drawPath.memberName, #drawPath);
    final paint = drawPath.positionalArguments[1] as ui.Paint;
    expect(paint.imageFilter, isNotNull);
    expect(paint.imageFilter, ui.ImageFilter.blur(sigmaX: 5.0, sigmaY: 10.0));
  });

  test('onPaintBlur with 0.0 standard deviations does not set imageFilter', () async {
    final factory = TestPictureFactory();
    final listener = FlutterVectorGraphicsListener(pictureFactory: factory);

    listener.onPaintObject(
      color: const ui.Color(0xff000000).toARGB32(),
      strokeCap: null,
      strokeJoin: null,
      blendMode: BlendMode.srcIn.index,
      strokeMiterLimit: null,
      strokeWidth: null,
      paintStyle: ui.PaintingStyle.fill.index,
      id: 0,
      shaderId: null,
    );

    listener.onPaintBlur(0, 0.0, 0.0);

    listener.onPathStart(0, 0);
    listener.onPathMoveTo(0, 0);
    listener.onPathLineTo(10, 10);
    listener.onPathFinished();

    await listener.onDrawPath(0, 0, null);

    final Invocation drawPath = factory.fakeCanvases.single.invocations.single;
    expect(drawPath.isMethod, true);
    expect(drawPath.memberName, #drawPath);
    final paint = drawPath.positionalArguments[1] as ui.Paint;
    expect(paint.imageFilter, isNull);
  });

  test('onPaintBlur with negative standard deviations clamps them to 0.0', () async {
    final factory = TestPictureFactory();
    final listener = FlutterVectorGraphicsListener(pictureFactory: factory);

    listener.onPaintObject(
      color: const ui.Color(0xff000000).toARGB32(),
      strokeCap: null,
      strokeJoin: null,
      blendMode: BlendMode.srcIn.index,
      strokeMiterLimit: null,
      strokeWidth: null,
      paintStyle: ui.PaintingStyle.fill.index,
      id: 0,
      shaderId: null,
    );

    // One negative, one positive -> positive preserved, negative clamped to 0.0
    listener.onPaintBlur(0, -5.0, 10.0);

    listener.onPathStart(0, 0);
    listener.onPathMoveTo(0, 0);
    listener.onPathLineTo(10, 10);
    listener.onPathFinished();

    await listener.onDrawPath(0, 0, null);

    final Invocation drawPath = factory.fakeCanvases.single.invocations.single;
    expect(drawPath.isMethod, true);
    expect(drawPath.memberName, #drawPath);
    final paint = drawPath.positionalArguments[1] as ui.Paint;
    expect(paint.imageFilter, isNotNull);
    expect(paint.imageFilter, ui.ImageFilter.blur(sigmaY: 10.0));
  });

  test('onPaintBlur with both negative standard deviations does not set imageFilter', () async {
    final factory = TestPictureFactory();
    final listener = FlutterVectorGraphicsListener(pictureFactory: factory);

    listener.onPaintObject(
      color: const ui.Color(0xff000000).toARGB32(),
      strokeCap: null,
      strokeJoin: null,
      blendMode: BlendMode.srcIn.index,
      strokeMiterLimit: null,
      strokeWidth: null,
      paintStyle: ui.PaintingStyle.fill.index,
      id: 0,
      shaderId: null,
    );

    // Both negative -> both clamped to 0.0 -> no filter
    listener.onPaintBlur(0, -5.0, -10.0);

    listener.onPathStart(0, 0);
    listener.onPathMoveTo(0, 0);
    listener.onPathLineTo(10, 10);
    listener.onPathFinished();

    await listener.onDrawPath(0, 0, null);

    final Invocation drawPath = factory.fakeCanvases.single.invocations.single;
    expect(drawPath.isMethod, true);
    expect(drawPath.memberName, #drawPath);
    final paint = drawPath.positionalArguments[1] as ui.Paint;
    expect(paint.imageFilter, isNull);
  });

  test('onPaintBlur with NaN sigmaX clamps sigmaX to 0.0', () async {
    final factory = TestPictureFactory();
    final listener = FlutterVectorGraphicsListener(pictureFactory: factory);

    listener.onPaintObject(
      color: const ui.Color(0xff000000).toARGB32(),
      strokeCap: null,
      strokeJoin: null,
      blendMode: BlendMode.srcIn.index,
      strokeMiterLimit: null,
      strokeWidth: null,
      paintStyle: ui.PaintingStyle.fill.index,
      id: 0,
      shaderId: null,
    );

    listener.onPaintBlur(0, double.nan, 10.0);

    listener.onPathStart(0, 0);
    listener.onPathMoveTo(0, 0);
    listener.onPathLineTo(10, 10);
    listener.onPathFinished();

    await listener.onDrawPath(0, 0, null);

    final Invocation drawPath = factory.fakeCanvases.single.invocations.single;
    expect(drawPath.isMethod, true);
    expect(drawPath.memberName, #drawPath);
    final paint = drawPath.positionalArguments[1] as ui.Paint;
    expect(paint.imageFilter, isNotNull);
    expect(paint.imageFilter, ui.ImageFilter.blur(sigmaY: 10.0));
  });

  test('onPaintBlur with NaN sigmaY clamps sigmaY to 0.0', () async {
    final factory = TestPictureFactory();
    final listener = FlutterVectorGraphicsListener(pictureFactory: factory);

    listener.onPaintObject(
      color: const ui.Color(0xff000000).toARGB32(),
      strokeCap: null,
      strokeJoin: null,
      blendMode: BlendMode.srcIn.index,
      strokeMiterLimit: null,
      strokeWidth: null,
      paintStyle: ui.PaintingStyle.fill.index,
      id: 0,
      shaderId: null,
    );

    listener.onPaintBlur(0, 5.0, double.nan);

    listener.onPathStart(0, 0);
    listener.onPathMoveTo(0, 0);
    listener.onPathLineTo(10, 10);
    listener.onPathFinished();

    await listener.onDrawPath(0, 0, null);

    final Invocation drawPath = factory.fakeCanvases.single.invocations.single;
    expect(drawPath.isMethod, true);
    expect(drawPath.memberName, #drawPath);
    final paint = drawPath.positionalArguments[1] as ui.Paint;
    expect(paint.imageFilter, isNotNull);
    expect(paint.imageFilter, ui.ImageFilter.blur(sigmaX: 5.0));
  });

  test('onPaintBlur with both NaN standard deviations does not set imageFilter', () async {
    final factory = TestPictureFactory();
    final listener = FlutterVectorGraphicsListener(pictureFactory: factory);

    listener.onPaintObject(
      color: const ui.Color(0xff000000).toARGB32(),
      strokeCap: null,
      strokeJoin: null,
      blendMode: BlendMode.srcIn.index,
      strokeMiterLimit: null,
      strokeWidth: null,
      paintStyle: ui.PaintingStyle.fill.index,
      id: 0,
      shaderId: null,
    );

    listener.onPaintBlur(0, double.nan, double.nan);

    listener.onPathStart(0, 0);
    listener.onPathMoveTo(0, 0);
    listener.onPathLineTo(10, 10);
    listener.onPathFinished();

    await listener.onDrawPath(0, 0, null);

    final Invocation drawPath = factory.fakeCanvases.single.invocations.single;
    expect(drawPath.isMethod, true);
    expect(drawPath.memberName, #drawPath);
    final paint = drawPath.positionalArguments[1] as ui.Paint;
    expect(paint.imageFilter, isNull);
  });
}

class TestPictureFactory implements PictureFactory {
  final List<FakeCanvas> fakeCanvases = <FakeCanvas>[];
  @override
  ui.Canvas createCanvas(ui.PictureRecorder recorder) {
    fakeCanvases.add(FakeCanvas());
    return fakeCanvases.last;
  }

  @override
  ui.PictureRecorder createPictureRecorder() => FakePictureRecorder();
}

class FakePictureRecorder extends Fake implements ui.PictureRecorder {}

class FakeCanvas implements ui.Canvas {
  final List<Invocation> invocations = <Invocation>[];

  @override
  dynamic noSuchMethod(Invocation invocation) {
    invocations.add(invocation);
  }
}
