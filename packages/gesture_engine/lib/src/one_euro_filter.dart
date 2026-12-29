import 'dart:math' as math;

/// One Euro adaptive low-pass filter for jitter-free, low-latency pointer tracking.
class OneEuroFilter1D {
  OneEuroFilter1D({
    required this.minCutoff,
    required this.beta,
    required this.dCutoff,
  });

  final double minCutoff;
  final double beta;
  final double dCutoff;

  double? _prevValue;
  double _prevDerivative = 0;
  int? _prevTimestampMs;

  void reset() {
    _prevValue = null;
    _prevDerivative = 0;
    _prevTimestampMs = null;
  }

  double filter(double value, int timestampMs) {
    final prevVal = _prevValue;
    final prevTs = _prevTimestampMs;
    if (prevVal == null || prevTs == null) {
      _prevValue = value;
      _prevTimestampMs = timestampMs;
      _prevDerivative = 0;
      return value;
    }

    final dtSeconds = math.max(1, timestampMs - prevTs) / 1000.0;
    final rawDerivative = (value - prevVal) / dtSeconds;
    final aD = _alpha(dCutoff, dtSeconds);
    final smoothedDerivative = (aD * rawDerivative) + ((1 - aD) * _prevDerivative);

    final cutoff = minCutoff + (beta * smoothedDerivative.abs());
    final aX = _alpha(cutoff, dtSeconds);
    final filtered = (aX * value) + ((1 - aX) * prevVal);

    _prevValue = filtered;
    _prevDerivative = smoothedDerivative;
    _prevTimestampMs = timestampMs;
    return filtered;
  }

  static double _alpha(double cutoffHz, double dtSeconds) {
    final tau = 1.0 / (2.0 * math.pi * cutoffHz);
    return 1.0 / (1.0 + (tau / dtSeconds));
  }
}

/// Paired 2D One Euro filter for cursor X/Y coordinates.
class OneEuroFilter2D {
  OneEuroFilter2D({
    required double minCutoff,
    required double beta,
    required double dCutoff,
  })  : _x = OneEuroFilter1D(
          minCutoff: minCutoff,
          beta: beta,
          dCutoff: dCutoff,
        ),
        _y = OneEuroFilter1D(
          minCutoff: minCutoff,
          beta: beta,
          dCutoff: dCutoff,
        );

  final OneEuroFilter1D _x;
  final OneEuroFilter1D _y;

  void reset() {
    _x.reset();
    _y.reset();
  }

  (double, double) filter(double x, double y, int timestampMs) {
    return (
      _x.filter(x, timestampMs),
      _y.filter(y, timestampMs),
    );
  }
}
