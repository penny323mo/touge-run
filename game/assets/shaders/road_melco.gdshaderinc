// Survey metres, facing the downhill approach. Road arrows are faded
// remnants of ordinary traffic. The yellow line returns to the divider.
float melco_arrow(vec2 p, vec2 aa) {
	float mid = lisboa_strip(p.x,.098,aa.x)*lisboa_strip(p.y+.69,1.23,aa.y);
	float head = lisboa_strip(p.x,max(.003,.50-.36*(p.y-.49)),aa.x+aa.y*.36);
	head *= lisboa_strip(p.y-1.18,.69,aa.y);
	return max(mid,head);
}

vec4 melco_surface(vec3 base, vec2 world, float x, float s, vec2 aa, float grit, float wear, float rubber) {
	float activate = smoothstep(4508.,4511.,s);
	// A triangle covers the whole street and the inner rail almost stops
	// at the tip. Project both curves in the junction plane so neither line
	// kinks along the diagonals of the triangles or moves on a reverse lap.
	vec2 v = world-vec2(778.,-1431.);
	vec2 p = vec2(dot(v,vec2(-.807558,-.589788)),dot(v,vec2(.589788,-.807558)));
	float turn = smoothstep(-11.,-3.8,p.x);
	float sweep = length(p-vec2(-.16,-1.18))-3.46;
	float rule = mix(x-1.78,p.y+4.64,turn);
	float inside = s>4595. || p.x>-.16 ? sweep : rule;
	float arc = lisboa_strip(inside,.075,aa.x);
	arc *= 1.-smoothstep(4605.,4607.,s);
	float hatch = lisboa_strip(mod(s+.67*x,2.12)-1.06,.18,aa.y+.67*aa.x);
	hatch *= smoothstep(1.81,1.92,x)*smoothstep(4510.,4512.,s)*(1.-smoothstep(4539.,4541.,s));
	float yellow = max(arc,hatch)*activate;
	float project = clamp(.62*wear+.4*grit,.22,1.)*(1.-clamp(.73*rubber,0.,.64));
	float lane = lisboa_strip(x+.88,.059,aa.x)*lisboa_strip(mod(s,6.)-3.,1.6,aa.y);
	lane *= smoothstep(4512.,4517.,s)*(1.-smoothstep(4581.,4591.,s));
	float arrow_a = melco_arrow(vec2(x+.14,s-4568.),aa);
	float arrow_b = melco_arrow(vec2(x-.12*(s-4568.)-3.98,s-4568.),aa);
	float old = max(.49*max(arrow_a,arrow_b),.67*lane);
	float rim = mix(-x-2.85,length(vec2(max(0.,p.x),p.y-.16))-9.90,turn);
	float outside = lisboa_strip(rim,.072,aa.x);
	outside *= smoothstep(4580.,4586.,s)*(1.-smoothstep(4611.,4618.,s));
	float white = max(outside*.88,old)*project;
	vec3 paint = mix(base,vec3(.81,.795,.743),white);
	paint = mix(paint,vec3(1.,.61,.043),yellow*project);
	return vec4(paint,max(white,yellow*project));
}
