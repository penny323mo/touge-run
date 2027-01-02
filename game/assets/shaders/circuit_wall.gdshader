shader_type spatial;
render_mode cull_disabled;
// UV follows the physical extruded profile, UV2 is in the coordinate system
// of the road atlas. Unlit marks and active safety reflectors are separate.
uniform sampler2D concrete : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_shade : filter_linear_mipmap, repeat_disable;
#include "road_shadow.gdshaderinc"
#include "salisbury.gdshaderinc"
uniform float cast_weight = 0.0;
uniform vec3 to_sun;
uniform bool daylight = false;
uniform bool night = false;
uniform bool precast = false;
uniform bool circuit = false;
uniform bool wet = false;
uniform bool guia = false;
uniform bool twisk = false;
uniform vec2 harbour_span = vec2(0.);
uniform float harbour_twilight = 0.;
uniform bool snow = false;

float gap(float position, float period) {
	return abs(fract(position/period+0.5)-0.5)*period;
}
float line_aa(float dist, float radius, float aa) {
	return (1.0-smoothstep(max(0.0,radius-aa*.5),radius+aa*.5,dist)) * min(1.0,radius*1.7/aa);
}

void fragment() {
	float s = UV.x;
	float h = UV.y;
	float dx = max(fwidth(s), .0015);
	float dy = max(fwidth(h), .001);
	// The actual normals of the up and down faces are opposite in pitch.
	// Face the camera on both sides of a two-sided section.
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	n = dot(n,VIEW) < 0.0 ? -n : n;
	NORMAL = n;
	vec3 wn = mat3(INV_VIEW_MATRIX) * n;
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,n);
	float shade = 0.0;
	if (cast_weight > 0.0 && shade_layout.x != 0.0) {
		vec2 loc = road_shadow_uv(UV2.x,UV2.y);
		shade = textureLod(road_shade,loc,clamp(log2(1.0+dx*6.25),0.0,2.0)).r;
	}
	float visible = 1.0-smoothstep(.055,.68,dx);
	float spot = 1.0-smoothstep(.025,.14,dx);
	vec3 sample_colour = texture(concrete,vec2(s*.364,h*.442)).rgb;
	float pores = dot(sample_colour,vec3(.26,.57,.17));
	float low = clamp(wn.y*.5+.5,0.0,1.0);
	float elevated = smoothstep(-.15,.52,ray.y);
	float joint = gap(s,4.0);
	vec3 stone;
	EMISSION = vec3(0.0);
	if (precast) {
		float seam = line_aa(joint,.013,dx)*visible;
		float rim = line_aa(abs(joint-.026),.009,dx)*visible;
		float grit = texture(concrete,vec2(s*.053,.2+h*.19)).r;
		// Mould ties, irregular grime on the foot and tyre transfer at body height.
		vec2 tie = vec2(abs(joint-.255),abs(abs(h-.56)-.135));
		float socket = line_aa(length(tie),.019,max(dx,dy))*spot;
		float band = smoothstep(.05,.33,h);
		float scuff = (1.0-smoothstep(.004,.07,abs(h-.44-.07*sin(s*.92)-grit*.13)));
		scuff *= smoothstep(.29,.56,grit*.55+pores*.72) * visible;
		vec3 base = vec3(.465,.452,.428) * (.57+.98*pores+.15*grit);
		float chamber = 0.;
		float stripe = smoothstep(.128,.149,h)*(1.0-smoothstep(.69,.705,h));
		if (guia) {
			// Folded steel in three runs, bolted through the troughs. Filter
			// the black-yellow blocks down to their mean in the distance.
			float yellow = smoothstep(-dx, dx, sin(s * PI * .39));
			// The crash beam wraps the end of the Melco divider in yellow.
			if (abs(UV2.y)>4.7 && s>4582. && s<4608.) yellow = 1.;
			vec3 paint = mix(vec3(.052,.056,.064),vec3(.98,.654,.043),yellow);
			float fold = gap(h - .10,.25);
			float splice = line_aa(joint,.026,dx)*visible;
			float stud = line_aa(length(vec2(joint-.089, .125-fold)),.024,max(dx,dy))*spot;
			float nick = line_aa(abs(fold-.061),.008,dy)*visible*smoothstep(.38,.65,pores+.34*grit);
			base = paint * (.69+.41*pores+.12*grit) * (.78+.33*low);
			base *= 1.0 - .46*line_aa(fold,.011,dy) - .14*splice;
			base = mix(base,vec3(.42,.43,.414),.43*nick+.63*stud);
			socket = 0.0;
		} else if (harbour_span.y>0.) {
			chamber = salisbury_cover(s-harbour_span.x);
			float amber = line_aa(abs(joint-.22),.106,dx)*line_aa(abs(h-.713),.062,dy);
			base = mix(base,vec3(.92,.61,.098),amber*visible);
		} else if (circuit) {
			float red = smoothstep(-dx,dx,sin(s*PI*.25));
			base = mix(base,mix(vec3(.86,.025,.018),vec3(.88,.9,.93),red)*(.32+pores*.96),stripe);
		} else {
			// Small paired transfer marks at plate splices, never a continuous racing stripe.
			float tab = line_aa(abs(joint-.146),.066,dx) * line_aa(abs(h-.71),.049,dy);
			base = mix(base,vec3(.82,.71,.45),tab*visible);
		}
		base *= .46+.47*band+.12*low-.08*smoothstep(.24,.34,h)*(1.0-smoothstep(.38,.42,h));
		base *= 1.0-.63*seam+.21*rim-.64*socket-.45*scuff;
		stone = base * (wet ? .73 : 1.0);
		EMISSION = stone * (night ? vec3(.044,.052,.062) : vec3(.148,.162,.187));
		if (chamber>0.) {
			float pool = salisbury_pool(s-harbour_span.x,dx);
			vec3 return_light = vec3(.48,.431,.342)+vec3(.24,.14,.055)*pool;
			return_light += salisbury_apron(s-harbour_span.x,night,harbour_twilight)*.84;
			return_light *= salisbury_adaptation(CAMERA_POSITION_WORLD.xz,night,harbour_twilight);
			EMISSION = mix(EMISSION,base*return_light*(.68+.35*low),chamber);
			stone = mix(stone,base*vec3(.41,.37,.33),chamber);
		}
		ROUGHNESS = guia ? (wet ? .31 : .55) : (wet ? .43 : .79);
		SPECULAR = guia ? .32 : (wet ? .39 : .21);
		SPECULAR *= 1.-chamber;
		ROUGHNESS = mix(ROUGHNESS,.87,chamber);
		METALLIC = guia ? .075 : 0.0;
		if (guia) {
			float roll = smoothstep(-.57,.18,ray.y) * (.25+.75*low);
			EMISSION += vec3(.82,.9,1.)*roll*(night?.014:.027)*(1.-.66*shade);
		}
	} else if (twisk && COLOR.r<.5) {
		float seam = line_aa(gap(s,h<.151 ? 1.2 : 3.6),.012,dx)*visible;
		float moisture = texture(concrete,vec2(s*.047,h*1.35)).r;
		float toe = smoothstep(.136,.33,h);
		float crown = smoothstep(.446,.49,h);
		stone = mix(vec3(.333,.327,.303),vec3(.46,.462,.442),toe);
		stone *= (.54+.78*pores+.2*moisture)*(.64+low*.33);
		stone *= (1.-.43*seam+.29*crown)*(wet?.63:1.);
		EMISSION = stone * (night ? vec3(.046) : vec3(.13,.15,.17));
		ROUGHNESS = wet ? .45 : .84;
		SPECULAR = wet ? .43 : .21;
	} else {
		float join = line_aa(joint,.013,dx)*visible;
		float overlap = line_aa(abs(joint-.033),.015,dx)*visible;
		float bolt_x = abs(joint-.068);
		float bolt_y = abs(abs(h-.565)-.074);
		float washer = line_aa(length(vec2(bolt_x,bolt_y)),.026,max(dx,dy))*spot;
		float stud = line_aa(length(vec2(bolt_x+.003,bolt_y+.003)),.018,max(dx,dy))*spot;
		float cap = smoothstep(.691,.72,h);
		float broad = .8 + .27*pores;
		float profile = .42 + .64*low - .14*line_aa(abs(h-.565),.035,dy);
		// Smooth out the thin ridges before individual folds go subpixel.
		profile = mix(profile,.731,smoothstep(.019,.088,dy));
		vec3 zinc = vec3(.475,.511,.54)*broad*profile;
		zinc *= 1.0-.64*join+.32*overlap-.64*washer+.95*stud;
		float frost = snow ? smoothstep(.53,.89,low)*(.34+.54*cap) : 0.0;
		stone = mix(zinc,vec3(.754,.822,.89),frost);
		METALLIC = .49*(1.0-frost);
		ROUGHNESS = clamp((wet ? .27 : .39)+.06*pores+.24*frost-.08*stud,.2,.9);
		SPECULAR = .44;
		// Only sky-facing facets return the sky. Keep occluded folds dark.
		float sky = elevated * (.28+.72*low) * (1.0-.8*shade) * (1.0-frost);
		EMISSION = (vec3(.113,.132,.158)*sky + vec3(.046,.054,.068)*low*profile) * (night ? .18 : 1.0);
	}
	ALBEDO = stone * (1.0-shade*cast_weight);
	if (daylight) {
		float sunset = 1.0 - smoothstep(.17,.49,to_sun.y);
		float glint = pow(max(dot(ray,to_sun),0.0),wet ? 58.0 : 34.0) * (1.0-shade);
		vec3 key = mix(vec3(1.0,.95,.86),vec3(1.0,.53,.245),sunset);
		float highlight = precast || (twisk && COLOR.r<.5) ? (wet ? .24 : .046) : .47;
		EMISSION += key * glint * highlight * smoothstep(0.0,.31,wn.y+.08);
	}
}
