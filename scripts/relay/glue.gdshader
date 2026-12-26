shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

// Grid-aligned clumps, wet ridges and trapped air. UV is the world-space
// offset from impact, so clipping at a doorway never stretches the pattern.
float grain(vec2 cell) {
	vec3 v = fract(vec3(cell.xyx) * vec3(.1031, .11369, .13787));
	v += dot(v, v.yzx + 19.19);
	return fract((v.x + v.y) * v.z);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 a = smoothstep(vec2(0.), vec2(1.), fract(p));
	return mix(mix(grain(i), grain(i+vec2(1.,0.)), a.x),
		mix(grain(i+vec2(0.,1.)), grain(i+vec2(1.)), a.x), a.y);
}
void fragment() {
	vec2 cell = floor(UV * 32.);
	vec2 p = (cell+.5)/32.;
	float d = length(p);
	float fine = grain(cell);
	float pile = noise(p * 4.7) * .67 + noise(p * 12.6) * .33;
	float depth = pile + .19 * (1.-d) - .8 * smoothstep(.69,1.,d);
	float spark = noise((p+vec2(0.,.055))*4.7)-noise(p*4.7);
	vec3 color = mix(vec3(.12,.037,.009),vec3(.38,.123,.014),step(.41,depth));
	color = mix(color,vec3(.64,.243,.035),step(.62,depth));
	if (depth>.23 && (spark>.212 || (fine>.961 && depth>.56))) {
		color=vec3(.99,.708,.278);
	}
	if (fine>.992 && depth>.48) color=vec3(.16,.049,.011);
	float a = .21 + .33*step(.27,depth) + .21*step(.62,depth);
	if (d>.70 && depth<.24) a = fine>.89 ? .61 : .04;
	if (d>.93) {
		color=vec3(.91,.52,.12);
		a=grain(floor(cell*.36))>.76 ? .54 : .04;
	}
	ALBEDO=color;
	ALPHA=a;
}
