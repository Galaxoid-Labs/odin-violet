#version 330
in vec2 fragTexCoord;
in vec4 fragColor;
uniform sampler2D texture0;
uniform float amount;
uniform float phase;
uniform vec3 tint;
out vec4 finalColor;

void main() {
    vec4 src = texture(texture0, fragTexCoord) * fragColor;
    float wave = 0.5 + 0.5*sin(phase + fragTexCoord.y*12.0 + fragTexCoord.x*4.0);
    vec3 palette = mix(src.brg, src.gbr, wave);
    finalColor = vec4(mix(src.rgb, palette*tint, amount), src.a);
}
