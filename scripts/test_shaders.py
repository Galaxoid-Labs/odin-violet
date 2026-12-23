import shutil
import tempfile
from pathlib import Path
import unittest
import shaders


class ShaderTests(unittest.TestCase):
    def test_bundled(self):
        params, code = shaders.compile_fragment(shaders.assembly(shaders.BUILTIN/'prism.frag'))
        self.assertEqual(dict(params),dict(tint=3,phase=1,amount=1))
        self.assertIn("ov_sample",code)

    def test_branch(self):
        params, code = shaders.compile_fragment(shaders.assembly(Path("tests/compat/sdl3/cut.frag")))
        self.assertIn("predecessor==", code)
        self.assertIn("return (Pixel){0};", code)

    def test_unsupported(self):
        with self.assertRaisesRegex(ValueError,"OpLoopMerge"):
            shaders.compile_fragment("OpLoopMerge %1 %2 None")

    @unittest.skipUnless(shutil.which('glslangValidator') and shutil.which('spirv-dis'),
                         "install glslang and SPIRV-Tools to test custom shaders")
    def test_custom(self):
        with tempfile.TemporaryDirectory() as tmp:
            source=Path(tmp)/"custom.frag"
            source.write_text("""#version 330
in vec2 fragTexCoord;
uniform vec3 tint;
out vec4 finalColor;
void main(){
    float radius=length(fragTexCoord-vec2(0.5));
    finalColor=vec4(tint*(1.0-smoothstep(0.1,0.5,radius)),1.0);
}
""")
            shaders.generate(Path(tmp),Path(tmp)/"programs.h")
            code=(Path(tmp)/"programs.h").read_text()
            self.assertIn("ov_smooth",code)
            self.assertIn("sqrtf",code)


if __name__=="__main__":
    unittest.main()
