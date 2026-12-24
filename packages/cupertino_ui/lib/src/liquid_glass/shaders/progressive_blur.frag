// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// Originally: Separable Gaussian blur with 97 taps and per-tap exp() calls.
// Modifications (2026):
//   - Reduced taps from 97 to 49 (kHalf = 24), halving texture fetch bandwidth.
//   - Replaced transcendental exp() with incremental IIR Gaussian multiply recurrence.
//   - Taps at most 2 device px apart (never further apart than before), with
//     as many taps as 3σ needs (up to kMaxTaps per side), so large blurs no
//     longer show a grid.
//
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

// Taps cover ±3σ on each side. The input is sampled nearest-neighbor, so a
// stride of several pixels skips texels, and fine detail such as text and
// 1 px rules shows through as faint repeated copies near the strong edge
// (https://github.com/flutter/flutter/issues/197664). The stride starts from
// 3σ / 24 (24 taps per side) and is capped at kMaxStride device px, with as
// many taps as 3σ then needs, up to kMaxTaps. Small sigmas near the sharp
// edge keep their stride below kMaxStride, so text that comes back into focus
// there isn't sampled any coarser. Only sigmas above
// kMaxTaps * kMaxStride / 3 device px (85 px, for example maxSigma 28 on a 3x
// screen) widen the stride past kMaxStride again.
const int kMaxTaps = 128;
const float kMaxStride = 2.0;

// The vertical pass does not read the backdrop but the result of the
// horizontal pass, and Impeller hands that over with this many transparent
// pixels around it (the default `coverage_expansion` of
// `Contents::RenderToSnapshot`). So in the vertical pass the texture is two
// pixels larger than the backdrop, and everything in it sits one pixel further
// right and down than the uniforms say.
const float kPassPadPx = 1.0;

void main() {
  // Backdrop pixels, as the uniforms count them, and the backdrop's size.
  float pad = uAxis < 0.5 ? 0.0 : kPassPadPx;
  vec2 fragPx = FlutterFragCoord().xy - vec2(pad);
  vec2 passSize = uSize - vec2(2.0 * pad);

  // Gradient sigma from the fragment's position within the region.
  vec2 rn = clamp(
      (fragPx - uRegionOriginPx) / max(uRegionSizePx, vec2(1.0)), 0.0, 1.0);
  float g;
  if (uDirection < 0.5)      g = rn.y;        // strong TOP
  else if (uDirection < 1.5) g = 1.0 - rn.y;  // strong BOTTOM
  else if (uDirection < 2.5) g = rn.x;        // strong LEFT
  else                       g = 1.0 - rn.x;  // strong RIGHT
  float sigma = uMaxSigma * pow(1.0 - g, uFalloff);

  // Sampling UV of this fragment.
  vec2 uv = FlutterFragCoord().xy / uSize;

  // Single exit from main(): early returns next to texture samplers can break
  // shader compilation on Windows (https://github.com/flutter/flutter/issues/190809).
  if (sigma < 0.5) {
    fragColor = texture(uTexture, uv);
  } else {
    // 1px step in uv along the blur axis.
    vec2 axis = (uAxis < 0.5) ? vec2(1.0 / uSize.x, 0.0) : vec2(0.0, 1.0 / uSize.y);
    float reach = 3.0 * sigma;
    float stride = clamp(reach / 24.0, 1.0, kMaxStride);
    float taps = min(ceil(reach / stride), float(kMaxTaps));
    stride = max(stride, reach / taps); // device px between taps

    // Phase 3A (perf): Replace per-tap exp(-d²/2σ²) with a multiply recurrence.
    //
    // The IIR Gaussian trick: given w(i) = exp(-(i*stride)² * inv2s2),
    //   g1 = exp(-stride² * inv2s2)   [ratio w(1)/w(0)]
    //   g2 = g1 * g1                  [g2 = exp(-2*stride²*inv2s2)]
    //
    // Recurrence (per iteration):
    //   w ← w * g1
    //   g1 ← g1 * g2
    //
    // Proof: after k steps, g1 = exp(-(2k+1)*stride²*inv2s2), so
    //   w = exp(-1*inv) * exp(-3*inv) * … * exp(-(2k-1)*inv)
    //     = exp(-(1+3+…+(2k-1))*inv) = exp(-k²*stride²*inv2s2) = w(k). ✓
    //
    // Two multiplies per tap vs one exp() per tap. On Mali/Adreno/Apple GPU,
    // exp() costs ~4–8× a multiply — this saves one transcendental call per tap.
    float inv2s2 = 1.0 / (2.0 * sigma * sigma);
    float g1 = exp(-stride * stride * inv2s2);
    float g2 = g1 * g1;

    vec4 acc = texture(uTexture, uv); // centre tap, weight 1
    float wsum = 1.0;
    float w = 1.0; // will be multiplied by g1 at top of first iteration
    for (int i = 1; i <= kMaxTaps; i++) {
      if (float(i) > taps) {
        break;
      }
      float d = float(i) * stride;    // device px offset (needed for UV)
      w *= g1;                        // w = exp(-(i*stride)² * inv2s2) ✓
      g1 *= g2;                       // advance g1 for next iteration
      vec2 off = axis * d;            // uv offset
      vec2 sp = uv + off;
      vec2 sm = uv - off;
      // Discard taps outside the backdrop (clamping would smear the edge
      // pixel). In the vertical pass that includes the transparent border.
      vec2 pp = fragPx + off * uSize;
      vec2 pm = fragPx - off * uSize;
      float ip = step(0.0, pp.x) * step(pp.x, passSize.x) * step(0.0, pp.y) * step(pp.y, passSize.y);
      float im = step(0.0, pm.x) * step(pm.x, passSize.x) * step(0.0, pm.y) * step(pm.y, passSize.y);
      acc += texture(uTexture, clamp(sp, 0.0, 1.0)) * (w * ip);
      acc += texture(uTexture, clamp(sm, 0.0, 1.0)) * (w * im);
      wsum += w * ip + w * im;
    }

    fragColor = acc / wsum;
  }
}
