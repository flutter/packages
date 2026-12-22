// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// One axis of a SEPARABLE gaussian, used twice via ImageFilter.compose to build a
// full, exact 2-D gaussian in O(σ) work per pass instead of the O(σ²) a
// single-pass disk needs (a disk either streaks with too few taps or turns to
// noise with importance sampling — this avoids both).
//
// The blur radius follows a gradient (strong at one edge, easing to sharp at the
// other). The first pass runs along the gradient and the second one across it.
// Along a line across the gradient the radius stays the same, so everything the
// second pass reads was blurred with the radius of the pixel it computes, and
// that pixel gets a round gaussian. The other way around, it would mix lines that
// were blurred with different radii.
//
// The bound texture is the whole backdrop (screen), so the gradient is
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

// Most taps to either side of the fragment. Each of them reads two pixels, so
// they cover three sigma up to a sigma of 85 pixels. Past that, the gaussian is
// cut off earlier instead of skipping pixels: fine lines that run along skipped
// rows or columns show through the blur
// (https://github.com/flutter/flutter/issues/197664).
const int kMaxTaps = 128;

// The second pass does not read the backdrop but the result of the first pass,
// and Impeller hands that over with this many transparent pixels around it (the
// default `coverage_expansion` of `Contents::RenderToSnapshot`). So in the second
// pass the texture is two pixels larger than the backdrop, and everything in it
// sits one pixel further right and down than the uniforms say.
const float kPassPadPx = 1.0;

// Not every driver places a tap exactly. SwiftShader, which renders Flutter's
// tests, rounds its position to 1/65536 of the size of the texture. On a tall
// screen, a tap in the middle of the first row can end up a few hundredths of a
// pixel closer to that border, and linear filtering blends in as much of it. So
// there, a tap is moved away by a bit more than half a step.
const float kTapRounding = 0.75 / 65536.0;

// The gaussian along one axis, from every pixel within three sigma.
//
// `uv` and `centre` are the fragment's position and pixel in the input, and
// `stepUv` leads from one pixel to the next along the axis. The fragment is `at`
// pixels away from one end of the backdrop, which is `end` pixels long.
vec4 blur(vec2 uv, vec4 centre, vec2 stepUv, float sigma, float at, float end) {
  float taps = min(ceil(1.5 * sigma), float(kMaxTaps));

  // The weight of a pixel n pixels away is exp(-n² / 2σ²). From one pixel to the
  // next it changes by a ratio, which itself changes by a constant ratio. That
  // takes two multiplies per pixel instead of one exp(), which costs several
  // times as much on mobile GPUs.
  float ratio = exp(-0.5 / (sigma * sigma));
  float ratioStep = ratio * ratio;
  float weight = 1.0;

  vec4 sum = centre;
  float weights = 1.0;
  for (int i = 1; i <= kMaxTaps; i++) {
    if (float(i) > taps) {
      break;
    }
    // The weights of the two pixels of this tap, which are n and n + 1 pixels
    // away. One beyond the end of the backdrop doesn't count. In the second pass,
    // that is where the transparent border begins.
    float n = 2.0 * float(i) - 1.0;
    vec2 pair;
    weight *= ratio;
    ratio *= ratioStep;
    pair.x = weight;
    weight *= ratio;
    ratio *= ratioStep;
    pair.y = weight;
    vec2 before = pair * step(vec2(n, n + 1.0), vec2(at));
    vec2 after = pair * step(vec2(n, n + 1.0), vec2(end - at));
    float weightBefore = before.x + before.y;
    float weightAfter = after.x + after.y;

    // The tap sits between its two pixels, where linear filtering weighs them the
    // way the gaussian does.
    float offsetBefore = n + before.y / max(weightBefore, 1e-6);
    float offsetAfter = n + after.y / max(weightAfter, 1e-6);
    sum += texture(uTexture, uv - offsetBefore * stepUv) * weightBefore;
    sum += texture(uTexture, uv + offsetAfter * stepUv) * weightAfter;
    weights += weightBefore + weightAfter;
  }
  return sum / weights;
}

void main() {
  bool horizontal = uAxis < 0.5;
  bool acrossGradient = horizontal == (uDirection < 1.5);

  // Backdrop pixels, as the uniforms count them, and the backdrop's size.
  float pad = acrossGradient ? kPassPadPx : 0.0;
  vec2 fragPx = FlutterFragCoord().xy - vec2(pad);
  vec2 passSize = uSize - vec2(2.0 * pad);

  // Distance of the fragment from the strong edge, 0 to 1 within the region.
  vec2 rn = (fragPx - uRegionOriginPx) / max(uRegionSizePx, vec2(1.0));
  float g;
  if (uDirection < 0.5)      g = rn.y;        // strong TOP
  else if (uDirection < 1.5) g = 1.0 - rn.y;  // strong BOTTOM
  else if (uDirection < 2.5) g = rn.x;        // strong LEFT
  else                       g = 1.0 - rn.x;  // strong RIGHT
  float sigma = uMaxSigma * pow(1.0 - clamp(g, 0.0, 1.0), uFalloff);

  // The centre pixel is all there is where nothing is blurred. main() has a
  // single exit: early returns next to texture samplers can break shader
  // compilation on Windows (https://github.com/flutter/flutter/issues/190809).
  //
  // Next to the transparent border, the tap stays clear of it.
  vec2 inside = vec2(pad + 0.5) / uSize + (pad > 0.0 ? kTapRounding : 0.0);
  vec2 uv = clamp(FlutterFragCoord().xy / uSize, inside, 1.0 - inside);
  fragColor = texture(uTexture, uv);

  // Below this, the neighbouring pixels weigh less than a level of 8-bit colour.
  if (sigma > 0.25) {
    vec2 stepUv = (horizontal ? vec2(1.0, 0.0) : vec2(0.0, 1.0)) / uSize;
    float at = horizontal ? fragPx.x : fragPx.y;
    float end = horizontal ? passSize.x : passSize.y;
    fragColor = blur(uv, fragColor, stepUv, sigma, at, end);
  }
}
