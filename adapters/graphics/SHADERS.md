# GLSL fragment shaders on VioletOS

The raylib and SDL3 adapters share a software fragment renderer. It runs on
the ARM64 CPU, including in Preview. It can shade a sprite or recolor an
entire scene drawn into an offscreen texture. Start with a smaller target
for animation. A full 720 × 1600 pass shades over a million pixels.

## Try it

- Run `./preview.sh hello`. Tap the raylib planet to switch between the
  original geometry and the shaded, winking planet.
- Run `./preview.sh tiles`. Hit the mint tile. Odd scores apply the
  shader to the SDL3 game board and change the phase. Even scores use
  the original geometry.
- For your own project, run `./violet.sh new ../stars --backend raylib`
  or select sdl3. Run `./run.sh watch` inside the generated project.
  Edit prism.frag. Keep the uniform names if you want the existing UI to
  drive the effect. Watch recompiles and restarts the project on save.

Both examples use [prism.frag](shaders/prism.frag). Its exact source and
the [branch test](../../tests/compat/sdl3/cut.frag) have checked-in
SPIR-V assembly caches keyed by SHA-256. These work without extra tools.

## Write a shader

Put a GLSL 330 fragment file such as `night.frag` directly beside your app's
Odin files. All top-level .frag files are built. A project file named
prism.frag overrides the bundled one. To compile new or edited shaders,
put glslangValidator and spirv-dis on the Mac's PATH. They are available
in the Vulkan SDK or via `brew install glslang spirv-tools`. Check them
with `command -v glslangValidator` and `command -v spirv-dis`.

```glsl
#version 330
in vec2 fragTexCoord;
in vec4 fragColor;
uniform sampler2D texture0;
uniform float amount;
out vec4 finalColor;

void main() {
    vec4 c = texture(texture0, fragTexCoord) * fragColor;
    vec3 cool = c.rgb * vec3(0.55, 0.8, 1.0);
    finalColor = vec4(mix(c.rgb, cool, amount), c.a);
}
```

[The compiler](../../scripts/shaders.py) uses glslang's OpenGL semantics,
optimizes the shader, lowers a subset of SPIR-V to C, and links the resulting
native ARM64 functions into the application. No source compiler or external
shader files are required at runtime. Loading a shader looks it up by basename
or exact source. Unsupported instructions stop the build. Simplify the
reported expression and rebuild. Shader compiler versions can produce
different instructions for the same source.

## raylib

Use the raylib project backend, call vr.init first, and create resources once.
See [Hello](../../examples/hello/main.odin) for complete lifecycle code.

```odin
effect := rl.LoadShader(nil, "night.frag")
if !rl.IsShaderValid(effect) {return .EIO}
defer rl.UnloadShader(effect)
amount: f32 = 0.8
location := rl.GetShaderLocation(effect, "amount")
if location < 0 {return .EINVAL}
rl.SetShaderValue(effect, location, &amount, .FLOAT)

// During drawing, with a loaded sprite
rl.BeginShaderMode(effect)
rl.DrawTexture(sprite, 32, 64, rl.WHITE)
rl.EndShaderMode()
```

LoadShaderFromMemory accepts a nil vertex source and a cstring containing
the exact embedded fragment source. Use `#load("night.frag", string)` for
that string. Locations refer to active uniforms only. Use GetShaderLocation
instead of accessing Shader.locs. Flushes preserve uniform changes between
draws. Use a single shader scope at a time. Unload before vr.shutdown.

For a postprocessing pass create `scene := rl.LoadRenderTexture(720, 1600)`,
check IsRenderTextureValid, then draw between BeginTextureMode(scene) and
EndTextureMode(). Inside the shader scope draw the result with
`rl.DrawTextureRec(scene.texture, {0, 0, 720, -1600}, {0, 0}, rl.WHITE)`.
Negative height follows raylib's render texture convention. Unload with
UnloadRenderTexture. These are 2D RGBA8 color targets with no depth buffer.
Avoid nested targets and never sample the current render target.

## SDL3

Odin's vendor:sdl3 exposes CreateGPUShader and GPURenderState. Those calls
depend on SDL's native GPU device. Violet's software renderer uses the
[adapter API](../sdl3/shader.odin) for a fragment pass. Use standard SDL
textures and renderer calls for the rest of the scene.

```odin
effect := vs.load_shader("night.frag")
if effect == 0 {return .EIO}
defer vs.unload_shader(effect)
if !vs.uniform(effect, "amount", 0.8) {return .EINVAL}
if !vs.draw_shader(surface, effect, {0, 0, 720, 1600}, scene) {
    return .EIO
}
```

Here surface is the result of vs.create and scene is an SDL texture.
[Tiles](../../examples/tiles/main.odin) uses sdl.CreateTexture with
.ARGB8888 and .TARGET, draws after sdl.SetRenderTarget(renderer, scene),
then switches back with sdl.SetRenderTarget(renderer, nil) before shading.
Use physical pixel coordinates with the default viewport and scale.
The rectangle uses the full source texture. Omit the texture for a procedural
effect. vs.load_shader_source supports exact-source lookup. The renderer
flushes earlier draws before a shader pass. Finish with vs.present.

## Supported subset and limitations

- One vec4 output. Inputs are fragTexCoord, fragColor and gl_FragCoord
  with a lower-left origin for gl_FragCoord. Normalized texture coordinates
  use nearest sampling, clamped at the edges. A missing texture samples white.
- Up to 32 active float, vec2, vec3 or vec4 uniforms per program. Defaults
  are zero except colDiffuse, which starts white. One sampler2D named
  texture0. Up to 64 live program instances with separate uniform storage.
- Scalar and vector arithmetic, swizzles, comparisons, selected if/else
  branches, discard, mix, dot, length, normalize, distance, step, smoothstep,
  clamp, fract and common math functions. The supported instructions are
  defined by the compiler. Loops, derivatives, arbitrary indexing, matrices,
  multiple samplers and general GLSL compatibility are outside this subset.
- Shader mode covers filled triangles, textured quads and shapes tessellated
  into them. Thin SDL line commands bypass the fragment rasterizer. The
  shader pass uses source-over blending. Use one owner thread.
- **Pending phone verification:** A610 geometry submission, fence waits,
  color order, presentation, real frame timings and sustained thermal load.
- **Still unimplemented:** hardware execution of custom shaders, accelerated
  texture sampling, vertex and compute shaders, 3D depth rendering and
  SDL_GPU device support. A phone alone will not enable these. They require
  a shader compiler/backend for the device or a working graphics driver stack.
