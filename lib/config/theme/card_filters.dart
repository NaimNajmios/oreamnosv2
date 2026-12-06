import 'package:flutter/material.dart';

/// Colour-matrix helpers for card photo treatments.
abstract final class CardFilters {
  /// Grayscale matrix (luminance rows, zero offsets). Duotone strength 0.
  static const List<double> grayscale = [
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];

  /// Duotone matrix lerped from [grayscale] (strength 0) to the full
  /// gradient-map [duotone] (strength 1). Used by `SurfaceMode.duotone`
  /// strength steps: soft 0.5, medium 0.75, strong 1.0.
  static List<double> duotoneWithStrength(
    Color shadow,
    Color light,
    double strength,
  ) {
    final t = strength.clamp(0.0, 1.0);
    final full = duotone(shadow, light);
    return [
      for (var i = 0; i < full.length; i++)
        grayscale[i] + (full[i] - grayscale[i]) * t,
    ];
  }

  /// Builds a gradient-map style duotone matrix.
  ///
  /// Luminance is mapped linearly from [shadow] to [light] on each RGB channel
  /// while alpha is left untouched — the same operation as Photoshop's
  /// Gradient Map with two stops. Flutter applies `ColorFilter.matrix` in the
  /// 0–1 range, and the offset is the shadow colour's channel value.
  static List<double> duotone(Color shadow, Color light) {
    final sr = shadow.r;
    final sg = shadow.g;
    final sb = shadow.b;
    final lr = light.r;
    final lg = light.g;
    final lb = light.b;

    final dr = lr - sr;
    final dg = lg - sg;
    final db = lb - sb;

    return [
      dr * 0.2126,
      dr * 0.7152,
      dr * 0.0722,
      0,
      sr,
      dg * 0.2126,
      dg * 0.7152,
      dg * 0.0722,
      0,
      sg,
      db * 0.2126,
      db * 0.7152,
      db * 0.0722,
      0,
      sb,
      0,
      0,
      0,
      1,
      0,
    ];
  }
}
