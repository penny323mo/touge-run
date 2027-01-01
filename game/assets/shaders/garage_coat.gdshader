shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_back, fog_disabled;

// Directional reflections of fixed light boxes, projected in bay space.
// A panel moves through a strip as its normal changes. No captured frame.
uniform mat3 world_to_room;
uniform vec3 origin;
uniform vec3 pigment : source_color = vec3(0.0);
uniform bool glass_panel = false;
uniform bool gt_glass = false;
uniform bool cavity = false;
varying vec3 panel;

void vertex() {
	panel = VERTEX;
}

float box_light(vec2 p,vec2 size,vec2 softness) {
	vec2 a = 1.0 - smoothstep(size-softness, size+softness, abs(p));
	return a.x*a.y;
}
void fragment() {
	vec3 n = normalize(world_to_room*mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 v = normalize(world_to_room*mat3(INV_VIEW_MATRIX)*VIEW);
	vec3 p = world_to_room*((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz-origin);
	// Correct the flat GT centre sections in model space. The fore and
	// aft panes roll away in opposite directions. The studio stays fixed.
	if (gt_glass) {
		float glass = smoothstep(.72, .94, n.y) * smoothstep(.18, .54, abs(panel.z));
		float nose = smoothstep(0., .36, panel.z);
		float wrap = panel.x * (.128 + .365*panel.x*panel.x);
		float crown = (abs(panel.z) - mix(1.02, .92, nose)) * mix(.077, .104, nose);
		vec3 sweep = vec3(wrap, 0., sign(panel.z) * crown);
		n = normalize(n + world_to_room * mat3(MODEL_MATRIX) * sweep * glass);
	}
	vec3 r=reflect(-v,n);
	float fres=pow(1.-clamp(dot(n,v),0.,1.),3.);
	vec2 roof = p.xz + r.xz * ((5.9-p.y)/max(.065,r.y));
	vec2 side = p.zy + r.zy * ((6.3-sign(r.x)*p.x)/max(.075,abs(r.x)));
	vec2 end = p.xy + r.xy * ((7.5-sign(r.z)*p.z)/max(.081,abs(r.z)));
	// The large, raked GT panes see a diffused source. Keep the narrow
	// metal highlights defined on the neighbouring paint and side panels.
	float pane = gt_glass ? smoothstep(.66, .90, n.y) : 0.;
	float feather = glass_panel ? mix(.072, .41, pane) : .148;
	vec2 roof_aa = clamp(.48*fwidth(roof),vec2(feather),vec2(1.21));
	vec2 side_aa = clamp(.45*fwidth(side),vec2(feather),vec2(1.04));
	vec2 end_aa = clamp(.52*fwidth(end),vec2(feather),vec2(1.19));
	vec3 warm = vec3(1.,.807,.644);
	vec3 cool = vec3(.58,.764,1.);
	vec3 key=mix(cool,warm,smoothstep(-.23,.27,r.x));
	// Long ceiling soft boxes with a dark gap at the centre.
	float panels = box_light(vec2(abs(roof.x)-2.28,roof.y+.26),vec2(.51,3.88),roof_aa);
	float header = box_light(roof-vec2(0.,3.98),vec2(3.85,.32),roof_aa);
	float high = smoothstep(.095,.25,r.y);
	vec3 lights=high*(panels*key*1.92+header*cool*1.72);
	float wall = box_light(side-vec2(.6,2.18),vec2(3.68,.39),side_aa);
	float narrow = box_light(side-vec2(.8,3.03),vec2(4.05,.084),side_aa);
	lights+=key*(1.88*wall+.61*narrow)*smoothstep(.16,.43,abs(r.x));
	float strip=box_light(vec2(abs(end.x)+.19*end.y-6.41,end.y-2.82),vec2(.102,2.71),end_aa);
	float highline=box_light(end-vec2(0.,4.31),vec2(4.98,.115),end_aa);
	float front=box_light(end-vec2(0.,1.94),vec2(3.6,.87),end_aa+vec2(.36,.43));
	lights+=(strip*key*1.28+highline*cool*.99+vec3(.36,.412,.472)*front)*smoothstep(.18,.5,abs(r.z));
	lights+=mix(vec3(.055,.062,.085),vec3(.247,.307,.402),smoothstep(-.21,.44,r.y));
	float visibility=cavity ? COLOR.r : 1.;
	vec3 out_light=lights*((glass_panel?.29:.155)+.71*fres)*mix(1.,.58,pane);
	if (glass_panel) {
		// A wide, diffused wash in the upper half of the bay. Keep a dark
		// band beside it so the raked windshield still shows its curvature.
		float sky=smoothstep(-.13,.74,r.y);
		float diffuser=box_light(roof-vec2(.20,.25),vec2(5.14,5.78),roof_aa+vec2(1.68,1.06));
		float bank=box_light(vec2(side.x-.68,side.y-4.46),vec2(4.51,1.46),side_aa+vec2(1.31,.63));
		out_light+=vec3(.092,.153,.223)*sky+cool*(.17*diffuser*high+.19*bank);
	}
	out_light+=pigment*(.04+.146*smoothstep(-.25,.92,n.y));
	out_light*=visibility*mix(.29,1.,smoothstep(.19,.81,p.y));
	ALBEDO=out_light/(1.+out_light);
}
