// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// An exact gaussian whose radius follows a gradient: strong at one edge, easing
// to sharp at the other. It runs in passes that are composed into one image
// filter: 0 and 1 blur along the gradient, 2 and 3 across it.
//
// WHY ALONG THE GRADIENT FIRST. Along a line across the gradient the radius stays
// the same, so everything that the passes across it read was blurred with the
// radius of the pixel they compute, and that pixel gets a round gaussian. The
// other way around, they would mix lines that were blurred with different radii.
//
// WHY TWO PASSES PER AXIS. A gaussian reads three sigma to each side, which is
// more than 300 pixels for a sigma of 54. Once the picture is a little blurred, it
// doesn't need every one of them. So the first pass of an axis blurs a little, and
// the second one only reads every 13th pixel of that. The little blur is a B-spline
// with its knots 13 pixels apart. A grid of every 13th pixel lets the frequencies
// 1/13, 2/13, ... show through, and those are the ones that this B-spline removes.
//
// WHERE THAT ENDS. Near the sharp edge, the blur is so weak that the first pass can
// do all of it, and the second one only copies that. But the strong part before it
// also reads a few lines from there, and it needs the little blur of them. All its
// pixels read the same lines, the middle ones of every 13, so the others are free.
// In the first three of every 13, the first pass keeps the little blur of lines from
// beyond the end. They are as far behind it as the free ones are in front of it, so
// for the second pass, it looks as if there was a mirror. Across the gradient, it is
// the same at the end of the backdrop.
//
// The second pass only reads the second one of the three. The other two are there
// because Impeller can make the texture between two passes a pixel too large. Then
// the passes don't agree about where the end of the backdrop is.
//
// The bound texture is the whole backdrop (screen), so the gradient is normalised
// over the widget's own device-pixel rectangle passed from Dart.

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;          // 0,1  bound-texture size, device px (engine)
uniform float uMaxSigma;     // 2    sigma at the strong edge, device px
uniform float uFalloff;      // 3    gradient gamma
uniform float uDirection;    // 4    strong edge: 0 top,1 bottom,2 left,3 right
uniform float uPass;         // 5    0 to 3, see above
uniform vec2 uRegionOriginPx;// 6,7  region top-left, device px
uniform vec2 uRegionSizePx;  // 8,9  region size, device px
uniform sampler2D uTexture;  //      input (the backdrop, or the previous pass)

out vec4 fragColor;

// How far a gaussian reads, in sigma.
const float kReach = 3.0;

// The second pass of an axis reads every 13th pixel. The number is odd, so that
// there is a middle one.
const float kStride = 13.0;

// From this sigma on, that is close enough for the gaussian. The widget only runs
// the second passes if the largest sigma is more than twice as large.
const float kSplitSigma = 12.0;

// The variance of the little blur, see below.
const float kLittleVariance = 42.0;

// Most taps to either side of a pixel in one pass. If one pass has to do all of the
// blur, they cover three sigma up to a sigma of 85 pixels. Past that, the gaussian
// is cut off earlier.
const int kMaxTaps = 128;

// All passes but the first one read the result of the one before, and Impeller
// hands that over with this many transparent pixels around it (the default
// `coverage_expansion` of `Contents::RenderToSnapshot`). So everything in it sits
// one pixel further right and down than the uniforms say.
const float kPassPadPx = 1.0;

// Not every driver places a tap exactly. SwiftShader, which renders Flutter's
// tests, rounds its position to 1/65536 of the size of the texture. On a tall
// screen, a tap in the middle of the first row can end up a few hundredths of a
// pixel closer to that border, and linear filtering blends in as much of it. So
// there, a tap is moved away by a bit more than half a step.
const float kTapRounding = 0.75 / 65536.0;

// Reads two places on a line that starts at `origin` and runs along `axis`, and
// adds them up with their weights. Both ends of the line work like mirrors, as they
// do for `ImageFilter.blur` in a backdrop filter. `end` is how long the line is,
// and `edge` is how close a tap may get to its ends.
vec4 read(vec2 at, vec2 weights, vec2 origin, vec2 axis, float edge, float end) {
  at = clamp(abs(mod(at + end, 2.0 * end) - end), edge, end - edge);
  return weights.x * texture(uTexture, origin + axis * at.x) +
      weights.y * texture(uTexture, origin + axis * at.y);
}

void main() {
  float pad = min(uPass, 1.0) * kPassPadPx;
  float rounding = min(uPass, 1.0) * kTapRounding;
  vec2 pixel = 1.0 / uSize;
  vec2 backdrop = uSize - vec2(2.0 * pad);
  // The middle of the pixel, exactly, so that all passes agree about it.
  vec2 fragPx = floor(FlutterFragCoord().xy - vec2(pad)) + 0.5;
  vec2 inside = clamp(fragPx * pixel, 0.5 * pixel + rounding, (backdrop - 0.5) * pixel - rounding);
  vec4 color = texture(uTexture, pad * pixel + inside);

  // Along the gradient, everything counts from the end of the backdrop that the
  // strong edge faces.
  bool vertical = uDirection < 1.5;
  bool fromEnd = (uDirection > 0.5 && uDirection < 1.5) || uDirection > 2.5;
  float depth = vertical ? uRegionSizePx.y : uRegionSizePx.x;
  float start = vertical ? uRegionOriginPx.y : uRegionOriginPx.x;
  float along = vertical ? fragPx.y : fragPx.x;
  if (fromEnd) {
    float backdropEnd = vertical ? backdrop.y : backdrop.x;
    start = backdropEnd - start - depth;
    along = backdropEnd - along;
  }
  // 0 at the strong edge, and 1 at the sharp one.
  float fade = clamp((along - start) / max(depth, 1.0), 0.0, 1.0);

  // The engine runs every pass over the whole backdrop. Past the sharp edge, there
  // is nothing to blur.
  //
  // main() has a single exit: early returns next to texture samplers can break
  // shader compilation on Windows
  // (https://github.com/flutter/flutter/issues/190809).
  if (fade < 1.0) {
    float sigma = uMaxSigma * pow(1.0 - fade, uFalloff);

    // The line of pixels that this pass reads, and where this pixel is on it.
    bool alongPass = uPass < 1.5;
    bool readsColumn = alongPass == vertical;
    vec2 axis = readsColumn ? vec2(0.0, 1.0) : vec2(1.0, 0.0);
    vec2 origin = pad * pixel + (readsColumn ? vec2(inside.x, 0.0) : vec2(0.0, inside.y));
    float unit = readsColumn ? pixel.y : pixel.x;
    float count = readsColumn ? backdrop.y : backdrop.x;
    float px = readsColumn ? fragPx.y : fragPx.x;
    float end = count * unit;
    float edge = 0.5 * unit + rounding;
    if (alongPass && fromEnd) {
      origin += axis * end;
      axis = -axis;
      px = along;
    }

    // Two passes blur the line up to `split`, which is a whole number of pixels, so
    // that both of them agree about every pixel.
    float split = count;
    bool isStrong = sigma > kSplitSigma;
    if (alongPass) {
      split = floor(start + depth * (1.0 - pow(kSplitSigma / uMaxSigma, 1.0 / uFalloff)));
      isStrong = px < split;
    }

    // The mirror is after the last middle pixel before that. It maps the ones beyond
    // it to the second one of 13 pixels.
    float strong = min(split, count);
    float mirror = (floor((strong - 0.5 * kStride) / kStride) + 1.0) * kStride - 2.5;

    // One pass is enough where the blur is weak. It also has to do if there isn't
    // enough room before the mirror for everything that is read beyond it.
    float reach = kReach * uMaxSigma + kStride;
    bool hasRoom = (split < count ? max(start, 0.0) : count) + reach < 2.0 * mirror;
    bool isSplit = isStrong && uMaxSigma > 2.0 * kSplitSigma && hasRoom;
    bool isFirst = uPass < 0.5 || (uPass > 1.5 && uPass < 2.5);

    if (isSplit && isFirst) {
      // The little blur, which reads every pixel. Its weights are a quadratic
      // B-spline, and a tap sits between two pixels, where linear filtering weighs
      // them that way.
      float mirrored = 2.0 * mirror - px;
      bool isMirrored = px - floor(px / kStride) * kStride < 3.0 && mirrored < strong + reach;
      float at = (isMirrored ? mirrored : px) * unit;
      color = read(vec2(at), vec2(0.0289030), origin, axis, edge, end);
#define TAP(offset, weight) \
  color += read(at + vec2(-offset, offset) * unit, vec2(weight), origin, axis, edge, end);
      TAP(1.4939759, 0.1133364)
      TAP(3.4847162, 0.1042330)
      TAP(5.4715026, 0.0878471)
      TAP(7.4583333, 0.0655439)
      TAP(9.4500000, 0.0455166)
      TAP(11.4375000, 0.0291306)
      TAP(13.4166667, 0.0163860)
      TAP(15.3750000, 0.0072827)
      TAP(17.2500000, 0.0018207)
#undef TAP
    } else if (isSplit) {
      // The middle one of every 13 pixels, with the weights of the gaussian that is
      // still missing. The variances of both passes add up to the one of the whole
      // blur.
      float variance = sigma * sigma - kLittleVariance;
      float taps = ceil(kReach * sqrt(variance) / kStride);
      float before = floor((px - 0.5 * kStride + 0.5) / kStride) * kStride + 0.5 * kStride;
      vec2 distances = vec2(px - before, before + kStride - px);
      vec2 weights = exp(-0.5 * distances * distances / variance);
      vec2 ratios = exp(-kStride * (distances + 0.5 * kStride) / variance);
      float ratioStep = exp(-kStride * kStride / variance);
      vec2 at = vec2(before, before + kStride);
      float sum = 0.0;
      color = vec4(0.0);
      for (int i = 0; i < kMaxTaps; i++) {
        if (float(i) >= taps) {
          break;
        }
        color += read(at * unit, weights, origin, axis, edge, mirror * unit);
        sum += weights.x + weights.y;
        weights *= ratios;
        ratios *= ratioStep;
        at += vec2(-kStride, kStride);
      }
      color /= sum;
    } else if (isFirst && sigma > 0.25) {
      // Every pixel, with the weights of the whole gaussian. As above, a tap reads
      // two of them. Below this sigma, the neighbours weigh less than a level of
      // 8-bit colour.
      //
      // The weight of a pixel n pixels away is exp(-n² / 2σ²). From one pixel to the
      // next it changes by a ratio, which itself changes by a constant ratio. That
      // takes two multiplies per pixel instead of one exp(), which costs several
      // times as much on mobile GPUs.
      float taps = min(ceil(0.5 * kReach * sigma), float(kMaxTaps));
      float ratio = exp(-0.5 / (sigma * sigma));
      float ratioStep = ratio * ratio;
      float weight = 1.0;
      float sum = 1.0;
      for (int i = 1; i <= kMaxTaps; i++) {
        if (float(i) > taps) {
          break;
        }
        vec2 pair;
        weight *= ratio;
        ratio *= ratioStep;
        pair.x = weight;
        weight *= ratio;
        ratio *= ratioStep;
        pair.y = weight;
        float both = pair.x + pair.y;
        float offset = 2.0 * float(i) - 1.0 + pair.y / both;
        color += read((px + vec2(-offset, offset)) * unit, vec2(both), origin, axis, edge, end);
        sum += 2.0 * both;
      }
      color /= sum;
    }
  }
  fragColor = color;
}
