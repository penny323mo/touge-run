// Signed inverse sheet width and forward route length. The four-texel
// apron repeats either the adjacent strip or the other end of a loop.
uniform vec2 shade_layout = vec2(0.);
uniform vec2 shade_tile = vec2(64.,1024.);

vec2 road_shadow_uv(float station, float lateral) {
	float row = clamp(shade_layout.x<0. ? shade_layout.y-station : station,0.,shade_layout.y-.001)*6.25;
	float rows = shade_tile.y-8.;
	float block = floor(row/rows);
	float span = shade_tile.x*.5;
	float x = clamp(lateral*sign(shade_layout.x)*6.25,1.-span,span-1.);
	return vec2((block*shade_tile.x+span+x)*abs(shade_layout.x),(row-block*rows+4.)/shade_tile.y);
}
