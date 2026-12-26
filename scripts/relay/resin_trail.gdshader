shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

// The mesh is a rectangle bounding the saved ground capsule. All animation uses
// simulation time, including a pause during wind-up and the last fraction of a spill.
uniform float span = 1.7;
uniform float charge = 0.0;
uniform float life = 0.0;
uniform bool reduced = false;
float grain(vec2 cell) {
	vec3 t = fract(vec3(cell.xyx) * vec3(.101, .177, .191));
	t += dot(t, t.zxy + 29.41);
	return fract((t.x + t.y) * t.z);
}

void fragment() {
	vec2 coord = (UV * 2.0 - 1.0) * vec2(span + 1., 1.);
	vec2 rim = vec2(coord.x - clamp(coord.x, -span, span), coord.y);
	float radius = length(rim);
	if (radius > 1.) discard;
	vec2 cell = floor(coord * 16.);
	float fleck = grain(cell);
	float pool = grain(floor(cell * .2));
	vec3 tint;
	float opacity;
	if (life <= 0.) {
		// Interrupted edge, then a moving fill from the thrower toward the far end.
		float mark = abs(coord.x) < span ? coord.x : span + atan(abs(rim.x),abs(rim.y)+.0001);
		bool dash = fract(abs(mark)*1.7) < .68;
		float reach = step(UV.x, charge);
		tint = mix(vec3(.083,.061,.017),vec3(.47,.19,.022),reach);
		opacity = .28 + reach*.26;
		if (radius > .65 && dash) {
			tint = radius>.85 ? vec3(.053,.025,.008) : vec3(1.,.68,.16);
			opacity=.94;
		}
		float angle = abs(coord.y)*.52;
		if (abs(coord.y)<.33 && abs(coord.x)<span && fract((coord.x+angle)*.85)<.105) {
			tint = vec3(1.,.89,.52);
			opacity=.42+.34*reach;
		}
	} else {
		float bubbles = grain(floor((cell+3.)*.09));
		tint = mix(vec3(.063,.038,.014),vec3(.29,.18,.032),step(.49,pool*.56+fleck*.15+bubbles*.29));
		if (pool>.75 && fleck>.45) tint=vec3(.53,.41,.078);
		if (!reduced && fleck>.966 && radius<.83) tint=vec3(1.,.89,.36);
		if (radius>.79) tint=mix(vec3(.067,.04,.009),vec3(.52,.36,.13),step(.925,radius)*pool);
		opacity=(.73+.19*pool)*smoothstep(0.,.42,life);
		if (!reduced && radius < .69 && life>3.8 && abs(UV.x-(4.-life)*5.)<.11 && pool+fleck>.95) {
			tint=vec3(.89,.76,.34);
		}
	}
	ALBEDO=tint;
	ALPHA=opacity;
}
