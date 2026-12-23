#version 330
out vec4 finalColor;
uniform vec2 size;
void main(){
vec2 p=gl_FragCoord.xy/size;
if(p.x<0.2) discard;
vec3 c=vec3(p,0);
if(p.y>0.5) c=vec3(1.0)-c;
finalColor=vec4(c,1);
}
