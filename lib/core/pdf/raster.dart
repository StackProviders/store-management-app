import 'dart:typed_data';

import 'package:printing/printing.dart';

/// The pages of [pdf] as pictures, for a preview on the screen.
Future<List<Uint8List>> rasterPages(Future<Uint8List> pdf, {double dpi = 110, List<int>? pages}) async => [
      await for (final page in Printing.raster(await pdf, dpi: dpi, pages: pages)) await page.toPng(),
    ];
