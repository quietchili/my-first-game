// Draws painted grid lines on every surface, lined up to the world (1 square = 1 meter).
// The lines have a real-world width, like tape or paint, so they follow true perspective:
// thick up close, thinner far away. There are no artificial fades.
shader_type spatial;

uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);  // white walls
uniform vec4 line_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);  // black paint
uniform float cell_size = 1.0;       // meters between lines
uniform float line_width = 0.012;    // painted line width in meters (0.012 = 1.2 cm)

// Fake corner shadows: surfaces get darker near where they meet another wall of the room.
// (Set from main.gd to match the room's inside edges.)
uniform vec3 room_min = vec3(-50.0, 0.0, -50.0);
uniform vec3 room_max = vec3(50.0, 20.0, 50.0);
uniform float shadow_reach = 1.5;     // how far (meters) the shadow spreads out from a corner
uniform float shadow_strength = 0.45; // how dark it gets right in the corner (0 = none, 1 = black)

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = abs(normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz));
}

void fragment() {
	vec3 p = world_pos / cell_size;
	float half_width = 0.5 * line_width / cell_size;

	// How far this point is from the nearest line on each axis.
	vec3 dist = abs(fract(p - 0.5) - 0.5);
	// How much of the world one screen pixel covers here (bigger when farther away).
	vec3 pixel = max(fwidth(p), vec3(0.00001));

	// How much of this pixel is covered by paint, like a camera would see it.
	// Up close a line spans many pixels and is solid black with a crisp edge.
	// Far away a line is thinner than a pixel, so it blends into the wall
	// instead of flickering or looking thicker than it really is.
	// (Exact overlap between the pixel's footprint and the painted stripe.)
	vec3 overlap = min(dist + 0.5 * pixel, vec3(half_width)) - max(dist - 0.5 * pixel, vec3(-half_width));
	vec3 coverage = clamp(overlap / pixel, 0.0, 1.0);

	// Skip the axis that points out of the surface (otherwise a whole face could turn black).
	coverage *= vec3(1.0) - step(vec3(0.5), world_normal);
	float paint = max(max(coverage.x, coverage.y), coverage.z);

	// Corner shadows: distance to the nearest room wall along each axis, ignoring the
	// axis this surface faces (that's the surface itself). Closer = darker, softly.
	vec3 to_wall = min(world_pos - room_min, room_max - world_pos);
	vec3 shade = clamp(to_wall / shadow_reach, 0.0, 1.0);
	shade = vec3(1.0) - shadow_strength * (vec3(1.0) - shade) * (vec3(1.0) - shade);
	shade = mix(shade, vec3(1.0), step(vec3(0.5), world_normal));
	float corner = shade.x * shade.y * shade.z;   // two walls meeting = darker still

	ALBEDO = mix(base_color.rgb, line_color.rgb, paint) * corner;
	ROUGHNESS = 0.8;
}
