class_name CloudLayer
extends MeshInstance3D

## Слой облаков: одна большая прозрачная плоскость с шумовым шейдером.
## Дёшево: unshaded, без теней, одна текстура 512x512.

const CLOUD_SHADER := "
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float coverage : hint_range(0.0, 1.0) = 0.42;
uniform vec2 scroll = vec2(0.0035, 0.0015);
uniform vec3 cloud_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 shade_color : source_color = vec3(0.72, 0.76, 0.84);

void fragment() {
	vec2 uv = UV + scroll * TIME;
	float n = texture(noise_tex, uv).r;
	float edge = 1.0 - smoothstep(0.38, 0.5, length(UV - vec2(0.5)));
	float a = smoothstep(coverage, coverage + 0.22, n) * edge;
	ALBEDO = mix(shade_color, cloud_color, n);
	ALPHA = a * 0.85;
}
"

@export var cloud_height := 340.0
@export var cloud_size := 10000.0
@export var coverage := 0.42


func _ready() -> void:
	position.y = cloud_height
	var plane := PlaneMesh.new()
	plane.size = Vector2(cloud_size, cloud_size)
	mesh = plane

	var shader := Shader.new()
	shader.code = CLOUD_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.0009
	noise.fractal_octaves = 4
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	mat.set_shader_parameter("noise_tex", tex)
	mat.set_shader_parameter("coverage", coverage)
	material_override = mat

	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
