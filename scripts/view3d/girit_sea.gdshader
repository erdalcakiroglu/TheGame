shader_type spatial;
render_mode cull_disabled;
uniform sampler2D waves : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D shore : repeat_disable, filter_linear;
uniform vec2 extent;
uniform vec2 center = vec2(0.0);
varying vec2 at;
void vertex(){
    at = (MODEL_MATRIX * vec4(VERTEX, 1.)).xz;
}
void fragment(){
    float dist = length(CAMERA_POSITION_WORLD.xz - at);
    vec2 a = texture(waves, at * 0.008 + vec2(TIME * 0.002,0.)).rg - 0.5;
    vec2 b = texture(waves, at.yx * 0.0035 - vec2(0.,TIME * 0.001)).gr - 0.5;
    float strength = 1.0 - smoothstep(200.,4500.,dist);
    NORMAL_MAP = vec3(0.5 + (a + b) * 0.27 * strength,1.);
    float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW),0.,1.),3.);
    float coast = texture(shore, (at - center) / extent + 0.5).r;
    float shelf = 1.0 - smoothstep(0.,0.58,coast);
    vec3 sea = mix(vec3(0.002,0.036,0.083),vec3(0.005,0.25,0.245),shelf*shelf);
    ALBEDO = mix(sea,vec3(0.07,0.22,0.29),fresnel);
    ROUGHNESS = 0.43;
    SPECULAR = 0.3;
}
