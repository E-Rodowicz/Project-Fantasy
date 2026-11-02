shader_type canvas_item;

// Lights every pixel left of lit_x. Text turns white. With brighten on, colours get brighter
// instead (for icons, which are already full colour).
uniform float lit_x = -100000.0;
uniform bool brighten = false;
uniform float brighten_amount = 1.8;

// A varying is worked out per corner in vertex() and blended across the shape, so fragment()
// gets each pixel's own x.
varying float canvas_x;

void vertex() {
	// MODEL_MATRIX takes a point from the node's own space into the same space that
	// get_global_transform() uses, so lit_x can be worked out in GDScript.
	canvas_x = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).x;
}

void fragment() {
	if (canvas_x < lit_x) {
		if (brighten) {
			COLOR.rgb *= brighten_amount;
		} else {
			COLOR.rgb = vec3(1.0);
		}
	}
}