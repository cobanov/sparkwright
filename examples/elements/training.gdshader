shader_type spatial;
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D detail : hint_normal;

float band(float d, float width) {
    float aa = max(0.0006, fwidth(d)*0.56);
    return 1.0-smoothstep(width-aa,width+aa,abs(d));
}

void fragment() {
    float z = UV2.y*2.0;
    float x = UV2.x*2.0-1.0;
    float arm = smoothstep(0.29,0.32,abs(x))*step(1.30,z);
    float exposed = max(smoothstep(1.527,1.532,z)*step(abs(x),0.14),smoothstep(0.68,0.685,abs(x)));
    vec3 ink = vec3(.021,.038,.084);
    vec3 gold = vec3(.76,.20,.024);
    vec3 wrap = vec3(.59,.54,.43);
    float sash = z-1.32-.74*x;
    float stripe = band(sash,.052)+band(sash+.071,.005);
    float trim = max(band(z-1.06,.043),band(z-1.119,.004));
    vec3 suit = mix(ink,gold,max(stripe*smoothstep(1.10,1.15,z),trim));
    suit = mix(suit,vec3(.012,.009,.021),1.0-smoothstep(.206,.21,z));
    suit = mix(suit,wrap,band(z-.27,.058));
    suit = mix(suit,gold,band(z-.342,.006));
    vec3 sleeve = mix(ink,gold,band(abs(x)-.399,.016));
    sleeve = mix(sleeve,wrap,band(abs(x)-.582,.102));
    suit = mix(suit,sleeve,arm);
    ALBEDO = mix(suit,texture(skin,UV).rgb,exposed);
    NORMAL_MAP = texture(detail,UV).rgb;
    NORMAL_MAP_DEPTH = mix(.38,1.,exposed);
    ROUGHNESS = .68;
}
