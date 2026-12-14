// lib/core/utils/video_color_math.dart
import '../../model/video_editor_models.dart';

class VideoColorMath {
  /// Identity color matrix (20 elements)
  static const List<double> identityMatrix = [
    1,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];

  /// Interpolates between identity matrix and target matrix based on intensity (0.0 - 1.0)
  static List<double> interpolateMatrix(
    List<double>? target,
    double intensity,
  ) {
    final base = target ?? identityMatrix;
    if (intensity >= 1.0) return List<double>.from(base);
    if (intensity <= 0.0) return List<double>.from(identityMatrix);

    List<double> result = List.filled(20, 0.0);
    for (int i = 0; i < 20; i++) {
      result[i] = identityMatrix[i] + (base[i] - identityMatrix[i]) * intensity;
    }
    return result;
  }

  /// Combines filter (with intensity), brightness (-0.4 to 0.4), contrast (0.6 to 1.4), and saturation (0.0 to 2.0).
  /// Returns null if no adjustments are active (identity) to prevent unnecessary ColorFiltered widget overhead & flicker.
  static List<double>? combined({
    required VideoFilterPreset filter,
    required double intensity,
    required double brightness,
    required double contrast,
    required double saturation,
  }) {
    final isNormal =
        (filter.id == 'normal' || filter.matrix == null) &&
        intensity == 1.0 &&
        brightness == 0.0 &&
        contrast == 1.0 &&
        saturation == 1.0;
    if (isNormal) return null;

    List<double> mat = interpolateMatrix(filter.matrix, intensity);

    final sr = (1.0 - saturation) * 0.3086;
    final sg = (1.0 - saturation) * 0.6094;
    final sb = (1.0 - saturation) * 0.0820;

    final c = contrast;
    final r0 = (sr + saturation) * c;
    final r1 = sg * c;
    final r2 = sb * c;

    final g0 = sr * c;
    final g1 = (sg + saturation) * c;
    final g2 = sb * c;

    final b0 = sr * c;
    final b1 = sg * c;
    final b2 = (sb + saturation) * c;

    final bOffset = brightness * 255.0;

    List<double> result = List.filled(20, 0.0);
    result[0] = mat[0] * r0 + mat[1] * g0 + mat[2] * b0;
    result[1] = mat[0] * r1 + mat[1] * g1 + mat[2] * b1;
    result[2] = mat[0] * r2 + mat[1] * g2 + mat[2] * b2;
    result[3] = mat[3];
    result[4] = mat[4] + bOffset;

    result[5] = mat[5] * r0 + mat[6] * g0 + mat[7] * b0;
    result[6] = mat[5] * r1 + mat[6] * g1 + mat[7] * b1;
    result[7] = mat[5] * r2 + mat[6] * g2 + mat[7] * b2;
    result[8] = mat[8];
    result[9] = mat[9] + bOffset;

    result[10] = mat[10] * r0 + mat[11] * g0 + mat[12] * b0;
    result[11] = mat[10] * r1 + mat[11] * g1 + mat[12] * b1;
    result[12] = mat[10] * r2 + mat[11] * g2 + mat[12] * b2;
    result[13] = mat[13];
    result[14] = mat[14] + bOffset;

    result[15] = mat[15];
    result[16] = mat[16];
    result[17] = mat[17];
    result[18] = mat[18];
    result[19] = mat[19];

    return result;
  }

  /// Generates FFmpeg eq & colormatrix filter string corresponding to adjustments
  static String toFFmpegFilterString({
    required double brightness,
    required double contrast,
    required double saturation,
  }) {
    final ffBrightness = brightness * 0.5;
    final ffContrast = contrast;
    final ffSaturation = saturation;
    return 'eq=brightness=$ffBrightness:contrast=$ffContrast:saturation=$ffSaturation';
  }
}
