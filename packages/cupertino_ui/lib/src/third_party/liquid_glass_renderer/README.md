# liquid_glass_renderer

The code in this directory is derived from
[`liquid_glass_renderer`](https://github.com/whynotmake-it/flutter_liquid_glass/tree/main/packages/liquid_glass_renderer)
by Tim Lehmann ([whynotmake.it](https://github.com/whynotmake-it)), starting from version
[0.2.0-dev.4](https://pub.dev/packages/liquid_glass_renderer/versions/0.2.0-dev.4). It was then
extended by Sebastian Degenaar in `liquid_glass_widgets`, and contributed to this repository as
third-party code (flutter/packages#13162). The files here were copied from the `liquid_glass`
branch at
[`ba9a832`](https://github.com/flutter/packages/tree/ba9a83236810901b261457cb5c53ae9c8b24419e/packages/cupertino_ui/lib/src/third_party/liquid_glass_renderer),
and the changes made since are listed below.

Used under license (MIT), in the accompanying [LICENSE](LICENSE) file. Each file keeps its original
copyright and license header, which also lists the changes made in `liquid_glass_widgets`.

## Files

- `shaders/liquid_glass_geometry_blended.frag`: the geometry pass of the glass renderer. Computes a
  signed distance field for every shape in a group, merges them with a smooth union, and writes a
  texture of surface normal, height and coverage.
- `shaders/liquid_glass_render.frag`: the render pass. Reads that texture and a capture of the
  backdrop, and draws the glass.
- `shaders/sdf.glsl`, `shaders/displacement_encoding.glsl`, `shaders/render.glsl`: shared code
  included by the two shaders.

## Changes in `cupertino_ui`

- `shaders/liquid_glass_render.frag`: removed the OpenGL ES texture flips for Flutter versions before
  3.46 (`LGR_GLES_FLIP_SAMPLE_Y`) and the include of `gles_compat.glsl` that defined them.
  `cupertino_ui` requires Flutter 3.47, where captured textures are top-down on every backend
  ([flutter/flutter#186556](https://github.com/flutter/flutter/pull/186556)), so they never applied.
- `shaders/sdf.glsl`: defines `LGR_OPENGLES_CAP_SHAPES` itself, under the same condition, instead of
  including `gles_compat.glsl`.
- `shaders/liquid_glass_render.frag`: `main()` has a single exit. The early returns (for the debug
  view and for fragments outside the shape) became `#else` and `else` branches, because `impellerc`
  warns when a fragment shader with texture samplers returns early from `main()`
  ([flutter/flutter#190809](https://github.com/flutter/flutter/issues/190809)).
