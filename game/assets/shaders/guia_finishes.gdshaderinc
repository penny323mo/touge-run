// Only for modelled shopfronts. Alpha on these opaque vertices is a
// material ID, including UNORM8 rounding. Coordinates are in metres.
uniform sampler2D aggregate : filter_linear_mipmap_anisotropic, repeat_enable;

// Anti-aliased centred joint, fading into the footprint past a few pixels.
float masonry_cut(vec2 grid, float width) {
	vec2 d = abs(fract(grid+.5)-.5);
	vec2 pixel = max(vec2(.0001),fwidth(grid));
	vec2 seam = (1.-smoothstep(vec2(0.),pixel+width,d))*min(vec2(1.),width*2.5/pixel);
	return max(seam.x,seam.y);
}

vec3 panel_stone(vec3 colour, vec3 p, vec3 n, bool ceiling, bool dressed, bool small_tile) {
	bool horizontal = abs(n.y)>.6;
	vec2 uv = horizontal ? p.xz : vec2(dot(p.xz,vec2(-n.z,n.x)),p.y);
	vec2 step_m = dressed ? vec2(1.48,.82) : vec2(2.89,1.64);
	if (ceiling) step_m = n.y<-.5 ? vec2(.61,.61) : vec2(.96,.63);
	if (small_tile) step_m=vec2(.145);
	vec2 grid = uv/step_m;
	vec2 slab = floor(grid);
	// Different cuts from the same quarry. Use an unbroken second
	// sample across joints so neighbouring slabs still share a grain.
	vec2 offset = fract(slab*mat2(vec2(.231,.129),vec2(.477,.373)));
	vec2 dx = dFdx(uv)*.47;
	vec2 dy = dFdy(uv)*.47;
	float granite = textureGrad(aggregate,uv*.47+offset,dx,dy).r;
	float vein = texture(aggregate,uv*vec2(.16,.41)+vec2(.125,.525)).r;
	float resolved = 1.-smoothstep(.15,.77,length(fwidth(grid)));
	float value = 1.+(.45*granite+.23*vein-.34)*resolved;
	value += .074*(offset.x-.5)*resolved;
	value *= 1.-(small_tile?.36:.26)*masonry_cut(grid,small_tile?.045:.012);
	return colour * clamp(value,.63,1.22);
}

// A recessed interior with a back wall, lit ceiling coffers, side
// returns and floor. The parallax stops at the edge of a real bay.
// All highlights stay anchored to the building while the car moves.
vec3 lobby_radiance(vec3 p, vec3 outward, vec3 eye, bool switched_on) {
	vec2 across = vec2(-outward.z,outward.x);
	float ld = dot(eye,outward);
	vec2 ray = vec2(-dot(eye.xz,across),-eye.y)/max(.18,abs(ld));
	vec2 size = vec2(7.25,4.65);
	vec2 pos = vec2(dot(p.xz,across)+.98,p.y-3.61);
	vec2 xy = fract(pos/size)*size;
	vec2 intersect_wall = (mix(vec2(0.),size,step(vec2(.0),ray))-xy) /
			(mix(vec2(-1.),vec2(1.),step(vec2(0.),ray))*max(abs(ray),vec2(.0001)));
	float t = min(4.1,min(intersect_wall.x,intersect_wall.y));
	float ceiling = step(intersect_wall.y,t+.001)*step(0.,ray.y);
	float floor_slab = step(intersect_wall.y,t+.001)*step(ray.y,0.);
	vec2 hit = xy+ray*t;
	vec2 grid = vec2(hit.x,t)/vec2(1.56,1.11);
	float diffuser = 1.-smoothstep(.035,.08+min(.36,length(fwidth(grid))),length(fract(grid)-.5));
	float band = smoothstep(2.08,2.38,hit.y);
	float reveals = .78+.22*smoothstep(.0,.15,abs(fract(hit.x*.73)-.5));
	float glow = mix(.086,.26,band)*reveals + .095*floor_slab;
	glow += ceiling*(.13+.61*diffuser);
	vec3 amber = mix(vec3(1.,.74,.48),vec3(1.,.90,.71),ceiling);
	return amber * glow * (switched_on?1.48:.82) * (.53+.47*smoothstep(.01,.89,abs(ld)));
}
