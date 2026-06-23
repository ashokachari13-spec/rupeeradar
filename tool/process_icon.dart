import 'dart:io';

import 'package:image/image.dart' as img;

const brandR = 0;
const brandG = 102;
const brandB = 255;

bool isNearWhite(img.Pixel p) => p.r > 230 && p.g > 230 && p.b > 230;

bool isBackgroundBlue(img.Pixel p) =>
    p.b >= 120 && p.b > p.r + 15 && p.b > p.g - 15 && !isNearWhite(p);

void process(String path) {
  final bytes = File(path).readAsBytesSync();
  final image = img.decodeImage(bytes);
  if (image == null) {
    stderr.writeln('Failed to decode $path');
    exit(1);
  }

  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      final p = image.getPixel(x, y);
      if (isBackgroundBlue(p)) {
        image.setPixelRgba(x, y, brandR, brandG, brandB, 255);
      }
    }
  }

  final w = image.width;
  final h = image.height;
  final visited = List.generate(w, (_) => List<bool>.filled(h, false));
  final queue = <(int, int)>[];

  for (var x = 0; x < w; x++) {
    queue.add((x, 0));
    queue.add((x, h - 1));
  }
  for (var y = 0; y < h; y++) {
    queue.add((0, y));
    queue.add((w - 1, y));
  }

  while (queue.isNotEmpty) {
    final (x, y) = queue.removeLast();
    if (x < 0 || y < 0 || x >= w || y >= h || visited[x][y]) continue;
    visited[x][y] = true;
    final p = image.getPixel(x, y);
    if (!isNearWhite(p)) continue;
    image.setPixelRgba(x, y, brandR, brandG, brandB, 255);
    queue.add((x - 1, y));
    queue.add((x + 1, y));
    queue.add((x, y - 1));
    queue.add((x, y + 1));
  }

  final out = img.encodePng(image);
  final file = File(path);
  final temp = File('$path.tmp');
  temp.writeAsBytesSync(out);
  try {
    if (file.existsSync()) file.deleteSync();
    temp.renameSync(path);
    stdout.writeln('Processed $path');
  } on FileSystemException {
    final fallback = File(path.replaceAll('.png', '_processed.png'));
    temp.renameSync(fallback.path);
    stdout.writeln('Wrote ${fallback.path} ($path locked)');
  }
}

void main(List<String> args) {
  final root = Directory.current.path;
  final assets = '$root${Platform.pathSeparator}assets${Platform.pathSeparator}images';
  final names = ['rupeeradar_logo.png', 'app_icon.png'];
  for (final name in names) {
    process('$assets${Platform.pathSeparator}$name');
  }
  final logo = File('$assets${Platform.pathSeparator}rupeeradar_logo.png');
  final icon = File('$assets${Platform.pathSeparator}app_icon.png');
  final processed = File('$assets${Platform.pathSeparator}app_icon_processed.png');
  if (processed.existsSync()) {
    try {
      if (icon.existsSync()) icon.deleteSync();
      processed.renameSync(icon.path);
      stdout.writeln('Replaced app_icon.png from processed fallback');
    } on FileSystemException {
      stdout.writeln('app_icon.png still locked; launcher uses rupeeradar_logo.png');
    }
  } else if (logo.existsSync()) {
    try {
      logo.copySync(icon.path);
    } on FileSystemException {
      // Flutter may hold app_icon open during hot reload.
    }
  }
}
