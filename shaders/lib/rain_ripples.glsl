// Procedural raindrop ripples for puddles and water.
// Requires frameTimeCounter and colortex8 (texture/RainHashNoise.png).

uniform float thunderStrength;

// Raw random texel lookup.
vec4 RainNoiseTex(vec2 uv) {
	return texelFetch2D(colortex8, ivec2(fract(uv) * 256.0), 0);
}

// One ripple layer.
vec2 RainDropLayer(
	vec2 worldXZ,
	float time,
	float cellSize,
	vec2 axis,
	float periodBase,
	float radiusBase,
	float radiusRange,
	float lifeBase,
	float lifeRange,
	float seed,
	float slotLimit
) {
	vec2 uv = vec2(
		axis.x * worldXZ.x - axis.y * worldXZ.y,
		axis.y * worldXZ.x + axis.x * worldXZ.y) / cellSize;

	vec2 baseCell = floor(uv + 0.5);
	vec2 layerShift = vec2(seed * 0.137, seed * 0.293);
	vec2 grad = vec2(0.0);

	for (int cy = -1; cy <= 0; cy++) {
		for (int cx = -1; cx <= 0; cx++) {
			vec2 cell = baseCell + vec2(float(cx), float(cy));

			// Cell timing
			vec2 timeUV = fract(cell * vec2(0.371, 0.613) + layerShift);
			vec4 tA = RainNoiseTex(timeUV);
			vec4 tB = fract(tA.wzyx * vec4(1.37, 2.11, 1.73, 2.67) + 0.37);

			float guaranteed = floor(slotLimit);
			float fractional = slotLimit - guaranteed;
			for (int j = 0; j < 12; j++) {
				float fj = float(j);
				if (fj > guaranteed) break;
				// Fractional expected drops
				if (fj >= guaranteed) {
					if (fractional <= 0.001) break;
					float spawnPick = fract(tA.x * 7.13 + tB.y * 3.91 + fj * 0.6180340);
					if (spawnPick > fractional) continue;
				}

				// Per-drop timing
				float a = fract(tA.x + fj * 0.6180340 + tB.x * 0.37);
				float b = fract(tA.y + fj * 0.7548777 + tB.y * 0.53);
				float c = fract(tA.z + fj * 0.5698403 + tB.z * 0.61);

				float period = periodBase * (0.72 + 0.56 * a);
				float timeline = time / period + b;
				float age = fract(timeline);
				float life = lifeBase + lifeRange * c;
				if (age >= life) continue;

				float cycle = floor(timeline);
				float u = age / life;

				// Drop position, size and variation
				vec2 dropUV = fract(
					cell * vec2(0.6180339, 0.7548777)
					+ vec2(
						fj * 0.5698403 + cycle * 0.4142136,
						fj * 0.3370000 + cycle * 0.7320508)
					+ layerShift * 1.7);
				vec4 h = RainNoiseTex(dropUV);

				vec2 d = (uv - cell) - h.xy;
				float dist = length(d) + 1e-5;

				float maxR = radiusBase + radiusRange * h.z;
				maxR = min(maxR, 0.49);

				// Outside ripple support
				if (dist > maxR * 1.32) continue;

				// Constant expansion speed and envelope
				float radius = maxR * u;

				float v = 1.0 - u;
				float env = smoothstep(0.0, 0.12, u) * v * sqrt(v);
				float amp = 0.50 + 0.50 * fract(h.w * 9.17 + h.z * 0.37);

				// Shape variation
				float wavelengthRnd = fract(h.w * 3.31 + h.x * 0.71);
				float spacingRnd = fract(h.w * 5.17 + h.z * 0.61);
				float ringPick = fract(h.w * 11.73 + h.y * 0.53);

				// Ring profile
				float wavelength = maxR * (0.48 + 0.10 * wavelengthRnd);
				float width = wavelength * (0.17 + 0.03 * u);
				float invW2 = 1.0 / max(width * width, 1e-10);
				float q = dist - radius;

				// 1-3 rings
				int ringCount = 1 + int(floor(ringPick * 3.0));
				float spacing = wavelength * (0.42 + 0.08 * spacingRnd);

				float ringWeight = 1.0;
				float derivSum = 0.0;
				float ringRadius = radius;
				for (int r = 0; r < 3; r++) {
					if (r >= ringCount) break;
					if (ringRadius > 0.0) {
						float qr = dist - ringRadius;
						float gr = exp(-(qr * qr) * invW2);
						derivSum += ringWeight * gr * (-2.0 * qr * invW2);
					}
					ringRadius -= spacing;
					ringWeight *= 0.58;
				}
				float dhq = env * amp * derivSum;

				vec2 dg = dhq * d / dist;
				grad += vec2(
					axis.x * dg.x + axis.y * dg.y,
					-axis.y * dg.x + axis.x * dg.y) * cellSize;
			}
		}
	}

	return grad;
}

// Two ripple layers.
vec2 RainRippleNormal(vec3 worldPosition) {
	float time = mod(frameTimeCounter, 10000.0);
	vec2 p = worldPosition.xz;

	// Screen fade and distance LOD
	vec2 footprint = abs(dFdx(p)) + abs(dFdy(p));
	float pixel = length(footprint) * 40.0;
	float fade = 1.0 / (1.0 + pixel * pixel);

	float lodMid = max(Ripple_LOD_Mid * 1.0, 0.0);
	float lodFar = max(Ripple_LOD_Far * 1.0, lodMid + 0.1);
	float lodCutoff = max(Ripple_LOD_Cutoff * 1.0, lodFar + 0.1);
	float distWorld = length(worldPosition - cameraPosition);
	if (distWorld > lodCutoff) return vec2(0.0);
	fade *= 1.0 - smoothstep(lodCutoff * 0.8, lodCutoff, distWorld);

	// Rain and thunder density
	float rainDrops = 5.0 * Rain_Density * 0.01;
	float thunderDrops = 5.0 * Thunder_Density * 0.01;
	float fullDrops = mix(rainDrops, thunderDrops, thunderStrength);
	fullDrops = clamp(fullDrops, 0.0, 12.0);

	// LOD density
	float slotLimit = fullDrops;
	float midFactor = clamp(Ripple_LOD_Mid_Density * 0.01, 0.0, 1.0);
	float farFactor = clamp(Ripple_LOD_Far_Density * 0.01, 0.0, 1.0);
	if (distWorld > lodFar) slotLimit = fullDrops * farFactor;
	else if (distWorld > lodMid) slotLimit = fullDrops * midFactor;

	vec2 rings = RainDropLayer(p, time, 0.38, vec2(1.0, 0.0),
		0.170, 0.30, 0.19, 0.82, 0.14, 11.0, slotLimit);
	rings += RainDropLayer(p, time, 0.58, vec2(0.789992, 0.613117),
		0.260, 0.30, 0.19, 0.82, 0.14, 23.0, slotLimit);

	return rings * 0.019 * fade;
}
