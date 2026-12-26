shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform bool night = false;
varying float veil;
void vertex() {
	// The particle's local Y axis follows its velocity. Project both the
	// sideways drop and its motion towards the lens at the particle depth.
	vec3 centre = MODELVIEW_MATRIX[3].xyz;
	float depth = max(0.3,-centre.z);
	vec3 velocity = MODELVIEW_MATRIX[1].xyz;
	vec2 slide = velocity.xy + centre.xy*(velocity.z/depth);
	float projected = length(slide);
	vec2 tangent = slide / max(projected,.0001);
	vec2 offset = tangent * VERTEX.y * min(1.42,projected);
	offset += vec2(tangent.y,-tangent.x) * VERTEX.x * min(1.0,depth*.18);
	POSITION = PROJECTION_MATRIX * vec4(centre + vec3(offset,0.0),1.0);
	veil = smoothstep(2.5,6.8,depth) * (1.0-smoothstep(12.0,20.0,depth));
}
void fragment() {
	vec2 v = abs(UV*2.0-1.0);
	float soft = (1.0-smoothstep(0.0,1.0,v.x)) * (1.0-smoothstep(0.04,1.0,v.y));
	ALBEDO = night ? vec3(.64,.75,1.0) : vec3(.84,.906,1.0);
	ALPHA = soft*veil*(night ? .32 : .46);
}
