shader_type spatial;
render_mode cull_disabled;
uniform float closed = 0.0;
uniform vec3 lid : source_color;
uniform vec3 gold : source_color;

// Stagger the scales along the moving eyelid.
float scales(vec2 uv) {
    vec2 row = uv * vec2(7.5, 10.0);
    row.x += 0.5 * mod(floor(row.y), 2.0);
    vec2 cell = fract(row) - 0.5;
    float tone = fract(sin(dot(floor(row), vec2(48.13, 14.31))) * 1955.14);
    float edge = max(max(abs(cell.x), abs(cell.y)), 0.74 * (abs(cell.x) + abs(cell.y)));
    float relief = 1.0 + 0.26 * cell.y - 0.29 * smoothstep(0.31, 0.51, edge);
    return mix(1.0, relief * (0.91 + 0.24 * tone), 1.0 - smoothstep(0.28, 0.96, fwidth(row.y)));
}

void fragment() {
    vec2 p = UV;
    float h = p.y + 0.21 * p.x;
    float x2 = p.x * p.x;
    float mid = -0.17 + 0.32 * x2;
    float upper = mix(0.342 - 0.79 * x2, mid, closed);
    float lower = mix(-0.425 + 1.28 * x2, mid, closed);
    float gap = min(upper - h, h - lower);
    float aa = clamp(0.55 * fwidth(gap), 0.012, 0.055);
    float visible = smoothstep(0.0, 2.0 * aa, gap);

    vec2 eye = vec2(p.x * 1.20, p.y + 0.012);
    float d = length(eye);
    float a = atan(eye.y, eye.x + 0.00001);
    float rays = sin(19.0 * a + 6.0 * d) + 0.55 * sin(37.0 * a - 8.0 * d);
    vec3 amber = mix(gold, vec3(0.58, 0.52, 0.29), 0.61);
    vec3 iris = amber * (0.95 + 0.11 * rays - 0.48 * p.y);
    iris *= 1.0 - 0.66 * smoothstep(0.32, 0.455, d);
    iris = mix(iris, vec3(0.045, 0.030, 0.018), smoothstep(0.43, 0.48, d));
    iris = mix(vec3(0.009, 0.010, 0.011), iris, smoothstep(0.20, 0.238, d));
    iris *= 0.40 + 0.60 * smoothstep(0.0, 0.22, upper - h);
    float glint = 1.0 - smoothstep(0.016, 0.052, length(p - vec2(0.085, 0.125)));

    float rim = smoothstep(0.018, 0.087, -gap);
    float crease = 1.0 - smoothstep(0.0, 0.044, abs(gap + 0.145));
    vec3 skin = mix(lid, vec3(0.27, 0.24, 0.22), 0.52);
    skin *= scales(vec2(p.x, -gap)) * (0.18 + 0.82 * rim) * (1.0 - 0.54 * crease);
    skin *= 1.0 - 0.42 * smoothstep(0.46, 0.76, length(p));
    ALBEDO = mix(skin, iris, visible);
    EMISSION = visible * (0.105 * iris + glint * vec3(0.91, 0.89, 0.81));
    ROUGHNESS = 0.88;
    SPECULAR = 0.04;
}
