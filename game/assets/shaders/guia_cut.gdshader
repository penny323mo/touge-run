shader_type spatial;
render_mode cull_disabled;
uniform sampler2D blocks : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stains : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment() {
	vec2 blend = pow(abs((mat3(INV_VIEW_MATRIX)*NORMAL).xz),vec2(4.));
	float weight = blend.x/max(.001,blend.x+blend.y);
	vec3 masonry = mix(texture(blocks,wp.xy*.18).rgb,texture(blocks,wp.zy*.18).rgb,weight);
	float streak = texture(stains,vec2((wp.x-wp.z)*.066,wp.y*.014)).r;
	float lift = smoothstep(.02,.20,UV.y);
	vec3 stone = (.12 + masonry*.93) * mix(vec3(.63,.66,.55),vec3(.91,.90,.84),streak);
	float joint = smoothstep(.013,.045+fwidth(wp.y),abs(fract(wp.y*.79)-.5));
	ALBEDO = stone*(.76+.24*joint)*(.67+.33*lift);
	EMISSION = stone*.17;
	ROUGHNESS = .91;
}
