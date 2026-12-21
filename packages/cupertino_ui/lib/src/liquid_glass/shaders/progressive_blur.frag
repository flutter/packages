// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// One axis of a SEPARABLE gaussian, used twice (horizontal then vertical) via
// ImageFilter.compose to build a full, clean 2-D gaussian in O(σ) work per pass
// instead of the O(σ²) a single-pass disk needs (a disk either streaks with too
// few taps or turns to noise with importance sampling — this avoids both).
//
// The blur radius follows a gradient (strong at one edge, easing to sharp at the
// other). The bound texture is the whole backdrop (screen), so the gradient is
// normalised over the widget's own device-pixel rectangle passed from Dart.

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;          // 0,1  bound-texture size, device px (engine)
uniform float uMaxSigma;     // 2    sigma at the strong edge, device px
uniform float uFalloff;      // 3    gradient gamma
uniform float uDirection;    // 4    strong edge: 0 top,1 bottom,2 left,3 right
uniform float uAxis;         // 5    blur axis: 0 = X (horizontal), 1 = Y (vertical)
uniform vec2 uRegionOriginPx;// 6,7  region top-left, device px
uniform vec2 uRegionSizePx;  // 8,9  region size, device px
uniform sampler2D uTexture;  //      input (backdrop for pass 1, pass-1 out for pass 2)

out vec4 fragColor;

// Most taps to either side of the fragment. They cover three sigma.
const float kTaps = 32.0;

// Up to this reach every pixel gets a tap of its own. Past it a tap sits between
// two pixels, where linear filtering reads both, so none is skipped.
const float kSingleReachPx = 16.0;

// Past a reach of two pixels per tap, the taps are too far apart to read every
// pixel. On a straight line they would skip whole rows and columns of the input.
// Both passes would skip the same ones for every tap, and text, rules and
// borders run along just those rows and columns, so they would show through as a
// faint grid (https://github.com/flutter/flutter/issues/197664).
//
// Instead, every tap is moved across the blur axis, each by a different part of
// the distance between two taps. What one pass skips along its axis, the other
// then reads across its own, and no row or column is left out.
//
// The taps go through those parts in steps of the golden ratio's fraction, which
// stays furthest from repeating itself.
const float kStagger = 0.381966;

// The sigma changes along the strip, so the taps of one pass are not as far
// apart as those of the other where they meet. Taps are staggered as far as it
// takes this many sigmas closer to the strong edge.
const float kStaggerLookahead = 1.5;

// The vertical pass does not read the backdrop but the result of the
// horizontal pass, and Impeller hands that over with this many transparent
// pixels around it (the default `coverage_expansion` of
// `Contents::RenderToSnapshot`). So in the vertical pass the texture is two
// pixels larger than the backdrop, and everything in it sits one pixel further
// right and down than the uniforms say.
const float kPassPadPx = 1.0;

// The sigma at the distance `g` from the strong edge, 0 to 1 within the region.
float sigmaAt(float g) {
  return uMaxSigma * pow(1.0 - clamp(g, 0.0, 1.0), uFalloff);
}

// Limits a tap to the backdrop, which goes from 0 to `end`. The tap stands for
// `size` pixels of the blur axis, x, and the part of them that is inside is
// returned. What is outside does not count (clamping would smear the edge
// pixel). Across the blur axis the tap is mirrored at the end. In the vertical
// pass the backdrop ends where the transparent border begins.
float limitTap(inout vec2 px, float size, vec2 end) {
  float from = max(px.x - 0.5 * size, 0.0);
  float to = min(px.x + 0.5 * size, end.x);
  px.x = 0.5 * (from + to);
  px.y = end.y - abs(end.y - abs(px.y));
  // Within half a pixel of the end, linear filtering would blend in what is
  // beyond it.
  px = clamp(px, vec2(0.5), end - vec2(0.5));
  return max(to - from, 0.0) / size;
}

void main() {
  // Backdrop pixels, as the uniforms count them, and the backdrop's size.
  float pad = uAxis < 0.5 ? 0.0 : kPassPadPx;
  vec2 fragPx = FlutterFragCoord().xy - vec2(pad);
  vec2 passSize = uSize - vec2(2.0 * pad);

  // Distance of the fragment from the strong edge.
  vec2 regionSize = max(uRegionSizePx, vec2(1.0));
  vec2 rn = (fragPx - uRegionOriginPx) / regionSize;
  float g;
  if (uDirection < 0.5)      g = rn.y;        // strong TOP
  else if (uDirection < 1.5) g = 1.0 - rn.y;  // strong BOTTOM
  else if (uDirection < 2.5) g = rn.x;        // strong LEFT
  else                       g = 1.0 - rn.x;  // strong RIGHT
  float sigma = sigmaAt(g);

  // The centre tap is all there is where nothing is blurred. main() has a single
  // exit: early returns next to texture samplers can break shader compilation on
  // Windows (https://github.com/flutter/flutter/issues/190809).
  fragColor = texture(uTexture, FlutterFragCoord().xy / uSize);

  if (sigma >= 0.5) {
    // From here on, x is the blur axis.
    bool horizontal = uAxis < 0.5;
    vec2 at = horizontal ? fragPx : fragPx.yx;
    vec2 end = horizontal ? passSize : passSize.yx;

    // Every tap stands for `stride` pixels of the blur axis, and the centre tap
    // for `middle` pixels.
    float reach = 3.0 * sigma;
    float stride = reach > kSingleReachPx ? 2.0 : 1.0;
    float middle = 1.0;
    if (reach > 2.0 * kTaps) {
      stride = reach / kTaps;
      middle = stride;
    }

    // How far the taps are staggered to either side. The two passes go in
    // opposite directions, so that together they sample a lattice that is turned
    // against the pixel grid, the way a rotated MSAA pattern is.
    float extent = uDirection < 1.5 ? regionSize.y : regionSize.x;
    float spread = 3.0 / kTaps * sigmaAt(g - kStaggerLookahead * sigma / extent);
    if (spread <= 2.0) {
      spread = 0.0;
    }
    if (!horizontal) {
      spread = -spread;
    }

    // The weight of a tap d pixels away is exp(-d² / 2σ²). From one tap to the
    // next, d grows by the stride, so the weight changes by a ratio that itself
    // changes by a constant ratio. That takes two multiplies per tap instead of
    // one exp(), which costs several times as much on mobile GPUs.
    float inv2s2 = 1.0 / (2.0 * sigma * sigma);
    float d = 0.5 * (middle + stride);
    float w = exp(-d * d * inv2s2);
    float ratio = exp(-(2.0 * d + stride) * stride * inv2s2);
    float ratioStep = exp(-2.0 * stride * stride * inv2s2);

    // Away from the ends of the backdrop, no tap has to be limited to it.
    vec2 margin = vec2(reach + 0.5 * stride, abs(spread) + 0.5);
    bool limited = any(lessThan(at, margin)) || any(greaterThan(at, end - margin));

    float wsum = middle / stride;
    vec4 acc = fragColor * wsum;
    float stagger = 0.5;
    for (int i = 1; i <= int(kTaps); i++) {
      if (d - 0.5 * stride > reach) {
        break;
      }
      // From -1 to 1, and more often near the middle than near the ends, as in a
      // tent filter.
      stagger = fract(stagger + kStagger);
      float across = stagger < 0.5 ? sqrt(2.0 * stagger) - 1.0 : 1.0 - sqrt(2.0 - 2.0 * stagger);

      // The tap on the other side is moved the opposite way, which keeps the
      // blur centred on the fragment.
      vec2 off = vec2(d, across * spread);
      vec2 plus = at + off;
      vec2 minus = at - off;
      float wPlus = w;
      float wMinus = w;
      if (limited) {
        wPlus *= limitTap(plus, stride, end);
        wMinus *= limitTap(minus, stride, end);
      }
      acc += texture(uTexture, ((horizontal ? plus : plus.yx) + pad) / uSize) * wPlus;
      acc += texture(uTexture, ((horizontal ? minus : minus.yx) + pad) / uSize) * wMinus;
      wsum += wPlus + wMinus;

      d += stride;
      w *= ratio;
      ratio *= ratioStep;
    }

    fragColor = acc / wsum;
  }
}
