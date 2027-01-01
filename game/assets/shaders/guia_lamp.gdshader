shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Scattered light around a lamp. The solid light source, pole and their
// reflections stay in the scene after the scattering becomes subpixel.
uniform vec3 tint : source_color = vec3(.74,.88,1.);
uniform float scatter = .5;
varying float power;

void vertex() {
	vec3 eye = MODELVIEW_MATRIX[3].xyz;
	float d = length(eye);
	power = scatter * (1.0-smoothstep(26.,132.,d));
	// Each MultiMesh instance is centred on its source and has unit scale.
	// Keep the falloff camera facing without a texture read or a fogged quad.
	MODELVIEW_MATRIX = mat4(vec4(1.,0.,0.,0.), vec4(0.,1.,0.,0.), vec4(0.,0.,1.,0.), vec4(eye,1.));
}

void fragment() {
	vec2 r = UV*2.-1.;
	float r2 = dot(r,r);
	float penumbra = max(0.,1.-r2);
	ALBEDO = tint * (power * penumbra*penumbra/(1.+23.*r2));
}
