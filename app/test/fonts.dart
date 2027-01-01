// The real fonts, because the test font has other widths.
import 'dart:io';


import 'package:flutter/services.dart';

Future<void> fonts() async {
  final f = FontLoader('Vazirmatn');
  for (final w in ['Regular', 'Medium', 'Bold', 'Black']) { f.addFont(rootBundle.load('assets/fonts/Vazirmatn-$w.ttf')); }
  await f.load();
  final root = Platform.environment['FLUTTER_ROOT'];
  await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytesSync())))).load();
}
