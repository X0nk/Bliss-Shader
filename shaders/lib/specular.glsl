float invLinZ (float lindepth){
	return -((2.0*near/lindepth)-far-near)/(far-near);
}
float linZ(float depth) {
    return (2.0 * near) / (far + near - depth * (far - near));
	// l = (2*n)/(f+n-d(f-n))
	// f+n-d(f-n) = 2n/l
	// -d(f-n) = ((2n/l)-f-n)
	// d = -((2n/l)-f-n)/(f-n)

}

void frisvad(in vec3 n, out vec3 f, out vec3 r){
    if(n.z < -0.9) {
        f = vec3(0.,-1,0);
        r = vec3(-1, 0, 0);
    } else {
    	float a = 1./(1.+n.z);
    	float b = -n.x*n.y*a;
    	f = vec3(1. - n.x*n.x*a, b, -n.x) ;
    	r = vec3(b, 1. - n.y*n.y*a , -n.y);
    }
}

mat3 CoordBase(vec3 n){
	vec3 x,y;
    frisvad(n,x,y);
    return mat3(x,y,n);
}

vec2 R2_Sample(int n){
	vec2 alpha = vec2(0.75487765, 0.56984026);
	return fract(alpha * n);
}

#if !defined COLORWHEEL // built in function on newer ogl version
	float fma(float a,float b,float c){
 		return a * b + c;
	}
#endif

vec3 SampleVNDFGGX(
    vec3 viewerDirection, // Direction pointing towards the viewer, oriented such that +Z corresponds to the surface normal
    float alpha, // Roughness parameter along X and Y of the distribution
    vec2 xy // Pair of uniformly distributed numbers in [0, 1)
) {
	// xy = xy.yy;
    // Transform viewer direction to the hemisphere configuration
    viewerDirection = normalize(vec3( alpha * 0.5 * viewerDirection.xy, viewerDirection.z));

    // Sample a reflection direction off the hemisphere
    const float tau = 6.2831853; // 2 * pi
    float phi = tau * xy.x;

    float cosTheta = fma(1.0 - xy.y, 1.0 + viewerDirection.z, -viewerDirection.z);
    float sinTheta = sqrt(clamp(1.0 - cosTheta * cosTheta, 0.0, 1.0));

	sinTheta = clamp(sinTheta,0.0,1.0);
	cosTheta = clamp(cosTheta,sinTheta*0.5,1.0);

	
	vec3 reflected = vec3(vec2(cos(phi), sin(phi)) * sinTheta, cosTheta);

    // Evaluate halfway direction
    // This gives the normal on the hemisphere
    vec3 halfway = reflected + viewerDirection;

    // Transform the halfway direction back to hemiellispoid configuation
    // This gives the final sampled normal
    return normalize(vec3(alpha * halfway.xy, halfway.z));
}

vec3 GGX(vec3 n, vec3 v, vec3 l, float r, vec3 f0, vec3 metalAlbedoTint) {
  r = max(pow(r,2.5), 0.0001);

  vec3 h = normalize(l + v);
  float hn = inversesqrt(dot(h, h));

  float dotLH = clamp(dot(h,l)*hn,0.,1.);
  float dotNH = clamp(dot(h,n)*hn,0.,1.) ;
  float dotNL = clamp(dot(n,l),0.,1.);
  float dotNHsq = dotNH*dotNH;

  float denom = dotNHsq * r - dotNHsq + 1.;
  float D = r / (3.141592653589793 * denom * denom);

  vec3 F = (f0 + (1. - f0) * exp2((-5.55473*dotLH-6.98316)*dotLH)) * metalAlbedoTint;
  float k2 = .25 * r;

  return dotNL * D * F / (dotLH*dotLH*(1.0-k2)+k2);
}

float shlickFresnelRoughness(float XdotN, float roughness){

	float shlickFresnel = clamp(1.0 + XdotN,0.0,1.0);

	float curves = exp(-4.0*pow(1.0-(roughness),2.5));
	float brightness = exp(-3.0*pow(1.0-sqrt(roughness),3.50));

	shlickFresnel = pow(1.0-pow(1.0-shlickFresnel, mix(1.0, 1.9, curves)),mix(5.0, 2.6, curves));
	shlickFresnel = mix(0.0, mix(1.0,0.065,  brightness) , clamp(shlickFresnel,0.0,1.0));
	
	return shlickFresnel;
}

#ifdef USING_LOD_MOD
float lodLinDist(float d) {
	return (LOD_NEARPLANE * LOD_FARPLANE) / max(d * (LOD_NEARPLANE - LOD_FARPLANE) + LOD_FARPLANE, 1e-4);
}

vec3 lodToClipSpace3(vec3 viewSpacePosition) {
	return projMAD(LOD_PROJECTION, viewSpacePosition) / -viewSpacePosition.z * 0.5 + 0.5;
}

vec3 lodToScreenSpace(vec3 p) {
	vec4 iProjDiag = vec4(LOD_PROJECTION_INVERSE[0].x, LOD_PROJECTION_INVERSE[1].y, LOD_PROJECTION_INVERSE[2].zw);
	vec3 p3 = p * 2.0 - 1.0;
	vec4 fragposition = iProjDiag * p3.xyzz + LOD_PROJECTION_INVERSE[3];
	return fragposition.xyz / fragposition.w;
}

vec3 rayTraceSpecularsLOD(
	vec3 dir,
	vec3 position,
	float dither,
	float quality,
	inout float reflectionLength
) {
	vec3 startPos = position;
	float minNear = LOD_NEARPLANE + 0.5;
	if (startPos.z > -minNear) {
		if (dir.z >= -1e-4) return vec3(1.1);
		float tPush = (-minNear - startPos.z) / dir.z;
		startPos += dir * tPush;
	}

	vec3 clipPosition = lodToClipSpace3(startPos);
	float rayLength = ((startPos.z + dir.z * LOD_FARPLANE * sqrt(3.0)) > -LOD_NEARPLANE)
		? (-LOD_NEARPLANE - startPos.z) / max(dir.z, 1e-4)
		: LOD_FARPLANE * sqrt(3.0);
	if (rayLength <= 0.0) return vec3(1.1);

	vec3 direction = lodToClipSpace3(startPos + dir * rayLength) - clipPosition;
	vec3 safeDir = vec3(
		abs(direction.x) < 1e-6 ? (direction.x < 0.0 ? -1e-6 : 1e-6) : direction.x,
		abs(direction.y) < 1e-6 ? (direction.y < 0.0 ? -1e-6 : 1e-6) : direction.y,
		abs(direction.z) < 1e-6 ? (direction.z < 0.0 ? -1e-6 : 1e-6) : direction.z
	);
	vec3 maxLengths = (step(0.0, direction) - clipPosition) / safeDir;
	float mult = clamp(min(min(maxLengths.x, maxLengths.y), maxLengths.z), 0.0, 1.0);

	float steps = clamp(quality, 12.0, 20.0);
	vec3 stepv = direction * mult / steps;

	clipPosition.xy *= RENDER_SCALE;
	stepv.xy *= RENDER_SCALE;

	vec3 prevSpos = clipPosition;
	vec3 spos = clipPosition + stepv * (dither * 0.5 + 0.5);

	for (int i = 0; i <= 20; i++) {
		if (float(i) > steps) break;
		if (spos.x < 0.0 || spos.x > RENDER_SCALE.x || spos.y < 0.0 || spos.y > RENDER_SCALE.y || spos.z < 0.0 || spos.z > 1.0) {
			return vec3(1.1);
		}

		float sp = texture(LOD_DEPTHTEX1, spos.xy).x;
		if (sp < 0.99999) {
			float prevRayDist = lodLinDist(prevSpos.z);
			float rayDist = lodLinDist(spos.z);
			float surfDist = lodLinDist(sp);
			float thickness = max(abs(rayDist - prevRayDist) * 1.5, surfDist * 0.18 + 12.0);
			if (surfDist < max(prevRayDist, rayDist) && surfDist > min(prevRayDist, rayDist) - thickness) {
				bool movingAway = (rayDist >= prevRayDist);
				vec3 loPos = prevSpos;
				vec3 hiPos = spos;
				for (int r = 0; r < 2; r++) {
					vec3 midPos = 0.5 * (loPos + hiPos);
					vec2 midUV = clamp(midPos.xy, vec2(0.0), RENDER_SCALE);
					float midSp = texture(LOD_DEPTHTEX1, midUV).x;
					float midSurf = lodLinDist(midSp);
					float midRay = lodLinDist(midPos.z);
					bool behind = movingAway ? (midSurf < midRay) : (midSurf > midRay);
					if (midSp < 0.99999 && behind) {
						hiPos = midPos;
						sp = midSp;
						spos = vec3(midUV, midPos.z);
					} else {
						loPos = midPos;
					}
				}
				reflectionLength = clamp(float(i) / steps, 0.0, 1.0);
				return vec3(spos.xy / RENDER_SCALE, sp);
			}
		}

		prevSpos = spos;
		spos += stepv;
	}

	return vec3(1.1);
}
#endif

vec3 rayTraceSpeculars(
	vec3 dir,
	vec3 position,
	float dither,
	float quality,
	bool hand,
	inout float reflectionLength
	,in float roughness
){

	float biasAmount = mix(0.000075, 0.00035, roughness);

	vec3 clipPosition = toClipSpace3(position);
	
	float rayLength = ((position.z + dir.z * far*sqrt(3.)) > -near) ? (-near -position.z) / dir.z : far*sqrt(3.);
	vec3 direction = toClipSpace3(position + dir*rayLength) - clipPosition;  //convert to clip space
	vec3 reflectedTC = vec3((direction.xy + clipPosition.xy) * RENDER_SCALE, 0.999999);

	#if FORWARD_SSR_QUALITY == 1
		return reflectedTC;
	#endif

	//get at which length the ray intersects with the edge of the screen
	vec3 maxLengths = (step(0.0, direction) - clipPosition) / direction;
	float mult = min(min(maxLengths.x, maxLengths.y), maxLengths.z);
	vec3 stepv = direction * mult / quality;

	clipPosition.xy *= RENDER_SCALE;
	stepv.xy *= RENDER_SCALE;

	vec3 spos = clipPosition + stepv*dither;

	float minZ = spos.z - biasAmount / linZ(spos.z);
	float maxZ = spos.z;
	vec3 hitPos = vec3(1.1);
	
  	for (int i = 0; i <= int(quality); i++) {
		#if DEFERRED_SSR_QUALITY != 1
			if(!hand && (spos.x < 0 || spos.x > 1 || spos.y < 0 || spos.y > 1)) return vec3(1.1);
		#endif

		#if defined SSR_PRECISION_MISSMATCH_FIX && DEFERRED_SSR_QUALITY > 1
			float sampleDepth = clamp(sqrt(texture(colortex4, spos.xy/4.0).a/65000.0),0.0,1.0);
		#else
			float sampleDepth = sqrt(texelFetch(colortex4, ivec2(spos.xy/texelSize/4.0),0).a/65000.0);
		#endif
		
		float sp = invLinZ(sampleDepth);

		if(sp < max(minZ, maxZ) && sp > min(minZ, maxZ)) {
			hitPos = vec3(spos.xy/RENDER_SCALE, sp);

			#ifdef TERRIBLE_SSR_LOD_FALLBACK
				if(sp > 0.99999) hitPos = reflectedTC;
			#endif

			break;
		}
		
		minZ = maxZ - biasAmount / linZ(spos.z);
		maxZ += stepv.z;

		spos += stepv;

		reflectionLength += 1.0 / quality;
  	}

	#if defined SSR_PRECISION_MISSMATCH_FIX && DEFERRED_SSR_QUALITY > 1
		if(
			abs(sqrt(texture(colortex4, spos.xy/4.0).a/65000.0) - linZ(texture(depthtex1, spos.xy).x)) > 0.05
		) return vec3(1.1);
	#endif

	#if DEFERRED_SSR_QUALITY == 1
		return reflectedTC;
	#endif

	if(hand) return reflectedTC;

	return hitPos;
}

float maxof3(vec3 color) {
  return max(color.x, max(color.y, color.z));
}

float thercp(float color){
  return 1.0 / color;
}

vec3 tonemap(vec3 c) {
  return c * thercp(maxof3(c) + 1.0);
}

vec3 invTonemap(vec3 c) { 
  return c * thercp(max(1.0 - maxof3(c),0.01));
}

vec4 screenSpaceReflections(
	vec3 reflectedVector,
	vec3 viewPos,
	float noise,

	bool isHand,
	float roughness,
	inout float backgroundReflectMask
	
	,inout float selfReflectionAngle
){
	vec4 reflection = vec4(0.0);
	float reflectionLength = 0.0;

	float quality = 1.0f;
	#if defined FORWARD_SPECULAR
		quality = float(FORWARD_SSR_QUALITY);
	#endif
	#if defined DEFERRED_SPECULAR
		quality = float(DEFERRED_SSR_QUALITY);
	#endif

	bool hitLOD = false;
	vec3 raytracePos = rayTraceSpeculars(reflectedVector, viewPos, noise, quality, isHand, reflectionLength, roughness);

	#if (defined VOXY && defined VOXY_SCREENSPACE_REFLECTIONS) || (defined DISTANT_HORIZONS && defined DH_SCREENSPACE_REFLECTIONS)
		if (!isHand && quality > 1.5 && (raytracePos.z >= 0.99999 || raytracePos.x <= 0.0 || raytracePos.x >= 1.0 || raytracePos.y <= 0.0 || raytracePos.y >= 1.0)) {
			float lodReflectionLength = 0.0;
			vec3 lodHit = rayTraceSpecularsLOD(reflectedVector, viewPos, noise, quality, lodReflectionLength);
			if (lodHit.z < 0.99999 && lodHit.x > 0.0 && lodHit.x < 1.0 && lodHit.y > 0.0 && lodHit.y < 1.0) {
				raytracePos = lodHit;
				reflectionLength = lodReflectionLength;
				hitLOD = true;
			}
		}
	#endif

	if ( (raytracePos.z > 1.0 && backgroundReflectMask > 0.999999) ) return reflection;

	if ( raytracePos.z >= 1.0 && raytracePos.x > 0.0 && raytracePos.y > 0.0 && raytracePos.x < 1.0 && raytracePos.y < 1.0 ) backgroundReflectMask = 1.0;
	
	// use higher LOD as the reflection goes on, to blur it. this helps denoise a little.
	reflectionLength = min(max(reflectionLength - 0.1, 0.0)/0.9, 1.0);
	float LOD = mix(0.0, 6.0*(1.0-exp(-15.0*sqrt(roughness))), 1.0-pow(1.0-reflectionLength,5.0));

	if (raytracePos.x > 0.0 && raytracePos.y > 0.0 && raytracePos.x < 1.0 && raytracePos.y < 1.0) {
		
		#if defined SSR_SELF_REFLECT_FIX && defined DEFERRED_SPECULAR
			selfReflectionAngle = distance(gl_FragCoord.xy*texelSize-0.5, raytracePos.xy-0.5) > 0.005 ? 0.0 : 1.0;
		#endif

		#ifdef USING_LOD_MOD
			vec3 viewHit = hitLOD ? lodToScreenSpace(raytracePos) : toScreenSpace(raytracePos);
			vec3 previousPosition = mat3(gbufferModelViewInverse) * viewHit + gbufferModelViewInverse[3].xyz + (cameraPosition - previousCameraPosition);
			previousPosition = mat3(gbufferPreviousModelView) * previousPosition + gbufferPreviousModelView[3].xyz;
			previousPosition.xy = hitLOD
				? (projMAD(LOD_PROJECTION_PREV, previousPosition).xy / -previousPosition.z * 0.5 + 0.5)
				: (projMAD(gbufferPreviousProjection, previousPosition).xy / -previousPosition.z * 0.5 + 0.5);
		#else
			vec3 previousPosition = mat3(gbufferModelViewInverse) * toScreenSpace(raytracePos) + gbufferModelViewInverse[3].xyz + (cameraPosition - previousCameraPosition);
			previousPosition = mat3(gbufferPreviousModelView) * previousPosition + gbufferPreviousModelView[3].xyz;
			previousPosition.xy = projMAD(gbufferPreviousProjection, previousPosition).xy / -previousPosition.z * 0.5 + 0.5;
		#endif

		// get reprojected hand position.
		#ifdef DEFERRED_SPECULAR
			if (!hitLOD) {
				ivec2 prevPixel = clamp(ivec2(previousPosition.xy / texelSize), ivec2(0), ivec2(1.0 / texelSize) - 1);
				float dataUnpacked = decodeVec2(texelFetch(colortex1, prevPixel, 0).w).y;
				if (abs(dataUnpacked - 0.75) < 0.01 || isHand) previousPosition.xy = raytracePos.xy;
			}
		#endif

		float edgeFade = 1.0;
		if (hitLOD) {
			if (previousPosition.x <= 0.0 || previousPosition.y <= 0.0 || previousPosition.x >= 1.0 || previousPosition.y >= 1.0) {
				return vec4(0.0);
			}
			vec2 edgeDist = min(previousPosition.xy, 1.0 - previousPosition.xy);
			edgeFade = smoothstep(0.0, 0.05, min(edgeDist.x, edgeDist.y));
		}

		#if defined OVERWORLD_SHADER 
			reflection.a = (raytracePos.z > 0.999999 ? (isHand || isEyeInWater == 1 ? 1.0 : 0.0) : 1.0) * edgeFade;
		#else
			reflection.a = edgeFade;
		#endif
		
		#ifdef FORWARD_SPECULAR
			reflection.rgb = texture(colortex5, previousPosition.xy).rgb;
		#else
			reflection.rgb = texture2DLod(colortex5, previousPosition.xy, LOD).rgb;
		#endif

		reflection.rgb = clamp(invTonemap(reflection.rgb/65000.0),0.0,65000.0);
	}

	return reflection;
}

float getReflectionVisibility(float f0, float roughness){

	// the goal is to determine if the reflection is even visible. 
	// if it reaches a point in smoothness or reflectance where it is not visible, allow it to interpolate to diffuse lighting.
	float thresholdValue = ROUGHNESS_TRESHOLD;

	if(thresholdValue < 0.01) return 0.0;

	// the visibility gradient should only happen for dialectric materials. because metal is always shiny i guess or something
	float dialectrics = max(f0*255.0 - 26.0,0.0)/229.0;
	float value = 0.35; // so to a value you think is good enough.
	float thresholdA = min(max( (1.0-dialectrics) - value, 0.0)/value, 1.0);

	// use perceptual smoothness instead of linear roughness. it just works better i guess
	float smoothness = 1.0-sqrt(roughness);
	value = thresholdValue; // this one is typically want you want to scale.
	float thresholdB = min(max(smoothness - value, 0.0)/value, 1.0);
	
	// preserve super smooth reflections. if thresholdB's value is really high, then fully smooth, low f0 materials would be removed (like water).
	value = 0.1; // super low so only the smoothest of materials are includes.
	float thresholdC = 1.0-min(max(value - (1.0-smoothness), 0.0)/value, 1.0);
	
	float visibilityGradient = max(thresholdA*thresholdC - thresholdB,0.0);

	// a curve to make the gradient look smooth/nonlinear. just preference
	visibilityGradient = 1.0-visibilityGradient;
	visibilityGradient *=visibilityGradient;
	visibilityGradient = 1.0-visibilityGradient;
	visibilityGradient *=visibilityGradient;

	return visibilityGradient;
}

// derived from N and K from labPBR wiki https://shaderlabs.org/wiki/LabPBR_Material_Standard
// using ((1.0 - N)^2 + K^2) / ((1.0 + N)^2 + K^2)
vec3 HCM_F0 [8] = vec3[](
	vec3(0.531228825312, 0.51235724246, 0.495828545714),// iron	
	vec3(0.944229966045, 0.77610211732, 0.373402004593),// gold		
	vec3(0.912298031535, 0.91385063144, 0.919680580954),// Aluminum
	vec3(0.55559681715,  0.55453707574, 0.554779427513),// Chrome
	vec3(0.925952196272, 0.72090163805, 0.504154241735),// Copper
	vec3(0.632483812932, 0.62593707362, 0.641478899539),// Lead
	vec3(0.678849234658, 0.64240055565, 0.588409633571),// Platinum
	vec3(0.961999998804, 0.94946811207, 0.922115710997)	// Silver
);

vec3 specularReflections(

	in vec3 viewPos, // toScreenspace(vec3(screenUV, depth)
	in vec3 playerPos, // normalized
    in vec3 lightPos, // should be in world space
    in vec3 noise, // x = bluenoise y = interleaved gradient noise

	in vec3 normal, // normals in world space
	in float roughness, // red channel of specular texture _S
	in float f0, // green channel of specular texture _S
	in vec3 albedo, 
	in vec3 diffuseLighting, 
	in vec3 lightColor, // should contain the light's color and shadows.

    in float lightmap, // in anything other than world0, this should be 1.0;
    in bool isHand // mask for the hand

	#ifdef FORWARD_SPECULAR
	, bool isWater
	, inout float reflectanceForAlpha
	#endif
	
	// ,in vec4 flashLight_stuff
	// ,in vec3 handHeldLightColor
	,in vec3 mainHandPos
	,in vec3 mainHandCol
	,in vec3 offHandPos
	,in vec3 offHandCol
	// #ifdef FORWARD_SPECULAR
	// ,in float cloudShadow
	// #endif
	
	#if DEFERRED_SSR_QUALITY > 0
	,in float fullResDepth
	#endif

){
	lightmap = min(max(lightmap-0.9,0.0)/0.1,1.0); 
	lightmap *= lightmap;	lightmap = 1.0-lightmap;
	lightmap *= lightmap;	lightmap = 1.0-lightmap;

	roughness = 1.0 - roughness; 
	roughness *= roughness;

	f0 = f0 == 0.0 ? 0.02 : f0;

	// f0 = 0.9;
	// roughness = 0.0;

	bool isMetal = f0 > 229.5/255.0;

	// get reflected vector
	mat3 basis = CoordBase(normal);
	vec3 viewDir = -playerPos*basis;

	// impossible normal viewing angle mitigation.
	viewDir.z = abs(viewDir.z);

	#if defined FORWARD_ROUGH_REFLECTION || defined DEFERRED_ROUGH_REFLECTION
		vec3 samplePoints = SampleVNDFGGX(viewDir, roughness, noise.xy);
		vec3 reflectedVector_L = basis * reflect(-normalize(viewDir), samplePoints);

		reflectedVector_L = isHand ? reflect(playerPos, normal) : reflectedVector_L;
	#else
		vec3 reflectedVector_L = reflect(playerPos, normal);
	#endif

	float VdotN = dot(-normalize(viewDir), vec3(0.0,0.0,1.0));
	float shlickFresnel = shlickFresnelRoughness(VdotN, roughness);

	#if DEFERRED_SSR_QUALITY > 0
		vec3 viewPos_new = toScreenSpace(vec3(gl_FragCoord.xy*texelSize/RENDER_SCALE, min(invLinZ(sqrt(texture(colortex4, gl_FragCoord.xy*texelSize/4.0).a/65000.0)),fullResDepth)));
		vec3 playerPos_new = mat3(gbufferModelViewInverse)*viewPos_new ;
		vec3 viewDir_new = -playerPos_new*basis;
		#if defined DEFERRED_ROUGH_REFLECTION
			vec3 reflectedVector_L_new = basis * reflect(-normalize(viewDir_new), samplePoints);
			reflectedVector_L_new = isHand ? reflect(playerPos_new, normal) : reflectedVector_L;
		#else
			vec3 reflectedVector_L_new = reflect(playerPos_new, normal);
		#endif
	#else
		vec3 viewPos_new = viewPos;
		vec3 playerPos_new = playerPos;
		vec3 viewDir_new = viewDir;
		vec3 reflectedVector_L_new = reflectedVector_L;
	#endif

	// F0 <  230 dialectrics
	// F0 >= 230 hardcoded metal f0
	// F0 == 255 use albedo for f0
	albedo = f0 == 1.0 ? sqrt(albedo) : albedo;
	vec3 metalAlbedoTint = isMetal ? albedo : vec3(1.0);
	// get F0 values for hardcoded metals.
	vec3 hardCodedMetalsF0 = f0 == 1.0 ? albedo : HCM_F0[int(clamp(f0*255.0 - 229.5,0.0,7.0))];
	vec3 reflectance = isMetal ? hardCodedMetalsF0 : vec3(f0);
	vec3 F0 = (reflectance + (1.0-reflectance) * shlickFresnel) * metalAlbedoTint;

	#if defined FORWARD_SPECULAR
		reflectanceForAlpha = clamp(dot(F0, vec3(0.3333333)), 0.0,1.0);
		
		#if defined SNELLS_WINDOW
			if(isEyeInWater == 1 && isWater){
				// emulate how mojang did snells window in vibrant visuals because it works nicely tbh
				float snellsWindow = min(max(0.54 - clamp(1.0 + VdotN,0,1),0)/0.1,1);
				snellsWindow = 1.0-snellsWindow*snellsWindow;
				snellsWindow *= snellsWindow*snellsWindow;
				reflectanceForAlpha = f0 + (1.0-f0) * snellsWindow;
			}
		#endif
	#endif

	vec3 specularReflections = diffuseLighting;
	float reflectionVisibilty = getReflectionVisibility(f0, roughness);

	#if (defined DEFERRED_BACKGROUND_REFLECTION || defined FORWARD_BACKGROUND_REFLECTION) || (DEFERRED_SSR_QUALITY > 0 || FORWARD_SSR_QUALITY > 0)
		if(reflectionVisibilty < 1.0){
			
			float backgroundReflectMask = lightmap;

			#if defined DEFERRED_BACKGROUND_REFLECTION || defined FORWARD_BACKGROUND_REFLECTION
				#if !defined OVERWORLD_SHADER
					vec3 backgroundReflection = volumetricsFromTex(reflectedVector_L, colortex4, roughness).rgb / 1200.0;
				#else
					vec3 backgroundReflection = skyCloudsFromTex(reflectedVector_L, colortex4).rgb / 1200.0;
					#if defined SNELLS_WINDOW
						if(isEyeInWater == 1) backgroundReflection *= exp(-vec3(Water_Absorb_R, Water_Absorb_G, Water_Absorb_B) * 15.0)*2;
					#endif
				#endif
			#endif

			#if DEFERRED_SSR_QUALITY > 0 || FORWARD_SSR_QUALITY > 0
				float selfReflectionAngle = 0.0;
				vec4 enviornmentReflection = screenSpaceReflections(mat3(gbufferModelView) * reflectedVector_L_new, viewPos_new, noise.z, isHand, roughness, backgroundReflectMask, selfReflectionAngle);
				
				// darkening for metals.
				vec3 DarkenedDiffuseLighting = isMetal ? diffuseLighting * (1.0-enviornmentReflection.a) * (1.0-lightmap) : diffuseLighting;
			#else
				// darkening for metals.
				vec3 DarkenedDiffuseLighting = isMetal ? diffuseLighting * (1.0-lightmap) : diffuseLighting;
			#endif

			// composite all the different reflections together
			#if defined DEFERRED_BACKGROUND_REFLECTION || defined FORWARD_BACKGROUND_REFLECTION
				specularReflections = mix(DarkenedDiffuseLighting, backgroundReflection, backgroundReflectMask);
			#endif
			#if DEFERRED_SSR_QUALITY > 0 || FORWARD_SSR_QUALITY > 0
				#if defined SSR_SELF_REFLECT_FIX && defined DEFERRED_SPECULAR
					enviornmentReflection.rgb = mix(enviornmentReflection.rgb, DarkenedDiffuseLighting, selfReflectionAngle);
				#endif
				specularReflections = mix(specularReflections, enviornmentReflection.rgb, enviornmentReflection.a);
			#endif

			specularReflections = mix(DarkenedDiffuseLighting, specularReflections, F0);

			// lerp back to diffuse lighting if the reflection has not been deemed visible enough
			specularReflections = mix(specularReflections, diffuseLighting, reflectionVisibilty);
		}
	#endif

	#if defined OVERWORLD_SHADER && SUN_SPECULAR_MULT > 0
		vec3 lightSourceReflection = SUN_SPECULAR_MULT * lightColor * GGX(normal, -playerPos, lightPos, roughness, reflectance, metalAlbedoTint);
		specularReflections += lightSourceReflection;
	#endif

	#if defined HANDHELD_LIGHTSOURCE_SPECULAR && (HANDHELD_LIGHTSOURCE_MODE > 0 && (defined DEFERRED_SPECULAR || defined FORWARD_SPECULAR))
		vec3 mainHandLightReflection = vec3(0.0);
		vec3 offHandLightReflection = vec3(0.0);
		
    	#if HANDHELD_LIGHTSOURCE_MODE == 3
			mainHandLightReflection = mainHandCol * GGX(normal, -mainHandPos, -mainHandPos, roughness, reflectance, metalAlbedoTint);
		#else
			if(heldBlockLightValue > 0) mainHandLightReflection = mainHandCol * GGX(normal, -mainHandPos, -mainHandPos, roughness, reflectance, metalAlbedoTint);
    		if(heldBlockLightValue2 > 0) offHandLightReflection = offHandCol * GGX(normal, -offHandPos, -offHandPos, roughness, reflectance, metalAlbedoTint);
    	#endif
		specularReflections += mainHandLightReflection + offHandLightReflection;
	#endif

	return specularReflections;
}