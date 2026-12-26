uniform bool weather_locks = false;
uniform sampler2D weather_hair : filter_linear, repeat_disable;
instance uniform vec4 weather_drape : instance_index(6) = vec4(0.);
// После скиннинга прижимаем к опоре только вышедшие за неё вершины.
uniform vec4 edges = vec4(-10000.0, -10000.0, 10000.0, 10000.0);
uniform sampler2D fabric_uv : filter_nearest, repeat_disable;
uniform vec3 fabric_delta[72];
uniform vec3 contacts[96];
uniform int contact_count = 0;
uniform ivec2 fabric_size = ivec2(0);
uniform bool closed_hem = false;
uniform bool fallen = false;
varying float fabric_weight;
