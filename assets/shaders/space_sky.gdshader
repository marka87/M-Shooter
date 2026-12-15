shader_type sky;
uniform int district = 0;

// Nachthimmel fuer die Arena: Farbverlauf, Sterne, schwacher Nebel und leuchtender Horizont.
// Komplett prozedural, keine Texturen noetig.

uniform vec3 zenith_color : source_color = vec3(0.01, 0.015, 0.04);
uniform vec3 horizon_color : source_color = vec3(0.12, 0.08, 0.2);
uniform vec3 horizon_glow : source_color = vec3(1.0, 0.35, 0.15);
uniform vec3 nebula_color : source_color = vec3(0.2, 0.45, 0.9);
uniform float star_density : hint_range(0.0, 1.0) = 0.12;
uniform float star_brightness = 3.0;
uniform float nebula_strength : hint_range(0.0, 1.0) = 0.35;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x),
	               mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
	           mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
	               mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.1;
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = clamp(dir.y, 0.0, 1.0);

	// Grundverlauf vom Horizont zum Zenit
	vec3 col = mix(horizon_color, zenith_color, pow(up, 0.45));

	// Warmes Leuchten knapp ueber dem Horizont
	col += horizon_glow * pow(1.0 - abs(dir.y), 18.0) * 0.35;

	// Nebelband quer ueber den Himmel
	float band = exp(-pow((dir.y - 0.35 + dir.x * 0.25) * 3.0, 2.0));
	float clouds = fbm(dir * 4.0) * fbm(dir * 9.0 + 3.7);
	col += nebula_color * band * clouds * nebula_strength * 2.0;

	// Sterne: Zellen auf der Himmelskugel, in wenigen davon ein kleiner Punkt
	// mit zufaelliger Position, Helligkeit und Farbe
	const float STAR_GRID = 500.0;
	vec3 cell = floor(dir * STAR_GRID);
	float h = hash(cell);
	if (h > 1.0 - star_density * 0.1 && dir.y > -0.05) {
		vec3 jitter = vec3(hash(cell + 11.0), hash(cell + 23.0), hash(cell + 37.0)) * 0.6 + 0.2;
		vec3 center = (cell + jitter) / STAR_GRID;
		float d = length(dir - normalize(center)) * STAR_GRID;
		float size = 0.12 + hash(cell + 51.0) * 0.18;
		float twinkle = 0.7 + 0.3 * sin(TIME * (1.0 + h * 4.0) + h * 40.0);
		float bright = pow(hash(cell + 73.0), 3.0) * 0.8 + 0.2;
		vec3 tint = mix(vec3(0.7, 0.8, 1.0), vec3(1.0, 0.85, 0.7), hash(cell + 91.0));
		col += tint * smoothstep(size, 0.0, d) * star_brightness * bright * twinkle * smoothstep(0.0, 0.25, up);
	}

	// Unter dem Horizont dunkel
	if (dir.y < 0.0) {
		col = mix(col, zenith_color * 0.5, clamp(-dir.y * 4.0, 0.0, 1.0));
	}

	if (district == 1) {
		// Gasriese mit schraegem Ringsystem und schmalem Atmosphaerensaum.
		vec3 axis = normalize(vec3(0.52,0.41,-1.0));
		vec3 east = normalize(cross(axis,vec3(0,1,0)));
		vec2 q = vec2(dot(dir,east),dot(dir,cross(east,axis))) / 0.32;
		q = mat2(vec2(0.96,0.28),vec2(-0.28,0.96))*q;
		float r = length(q);
		float rings = length(q*vec2(1.0,4.7));
		if (dot(dir,axis)>0.0) {
			col += vec3(0.13,0.52,1.0)*exp(-abs(r-1.0)*28.0);
			if (r<1.0) {
				vec3 normal = vec3(q,sqrt(1.0-r*r));
				float sun = max(0.0,dot(normal,normalize(vec3(-0.85,0.6,0.22))));
				float belt = fbm(vec3(q.x*2.0, q.y*18.0+clouds, normal.z*2.0));
				col = mix(vec3(0.02,0.07,0.26),vec3(0.45,0.94,1.0),belt)*sun + vec3(0.009,0.013,0.05);
				col += vec3(0.12,0.7,1.0)*pow(r,18.0)*(0.12+sun);
			}
			if (rings>1.24 && rings<2.0 && (r>1.0 || q.y<0.0)) {
				float dust = smoothstep(0.025,0.06,abs(rings-1.63))*(0.5+0.22*sin(95.0*rings));
				col = mix(col,vec3(0.85,0.65,0.44),dust);
			}
		}
	} else if (district == 2 || district == 5) {
		bool yard = district == 2;
		vec3 haze = yard ? vec3(0.87,0.55,0.37) : vec3(0.87,0.71,0.39);
		col = mix(haze, yard ? vec3(0.055,0.23,0.52) : vec3(0.11,0.32,0.32), smoothstep(0.0,0.72,up));
		float banks = fbm(vec3(dir.xz / (abs(dir.y)+0.13)*2.1,3.0));
		col = mix(col, mix(vec3(0.22,0.29,0.5),vec3(1.1,0.95,0.82),banks),smoothstep(0.35,0.72,banks+max(0.0,-dir.y)));
		col += vec3(1.0,0.68,0.32)*pow(max(dot(dir,normalize(vec3(-0.58,0.4,1.0))),0.0),140.0);
		if (!yard && dir.y<0.18+0.52*fbm(vec3(dir.xz*6.0,2.0))) {
			col = mix(vec3(0.035,0.09,0.09),vec3(0.28,0.36,0.31),up);
		}
	} else if (district == 4) {
		col = mix(col,vec3(0.22,0.18,0.4),clouds);
		float az = atan(dir.z,dir.x)*19.0986;
		float tower = floor(az);
		float hgt = 0.05+0.34*hash(vec3(tower,3,7));
		if (dir.y<hgt && fract(az)<0.88) {
			vec2 windows = vec2(az*6.0,dir.y*100.0);
			float lit = step(0.55,hash(vec3(floor(windows),1.0)))*step(0.37,fract(windows.x))*step(0.53,fract(windows.y));
			col = vec3(0.012,0.016,0.05) + lit*mix(vec3(0.05,0.6,1.0),vec3(1.0,0.12,0.46),fract(tower*0.321));
			if (dir.y>hgt-0.002) col += vec3(0.45,0.15,0.72);
		}
	} else if (district == 7) {
		vec2 uv = vec2(atan(dir.z,dir.x)*12.7324,asin(dir.y)*12.7324);
		float seam = min(abs(fract(uv.x)-0.5),abs(fract(uv.y)-0.5));
		col = vec3(0.005,0.016,0.05)+vec3(0.01,0.25,0.38)*(1.0-smoothstep(0.0,0.024,seam));
	}
	COLOR = col;
}
