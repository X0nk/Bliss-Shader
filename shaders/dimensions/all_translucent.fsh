#define SUB_SURFACE_SCATTERING_RELATED_SETTINGS
#define NETHER_RELATED_SETTINGS
#define END_RELATED_SETTINGS
#define HANDHELD_LIGHTSOURCE_RELATED_SETTINGS
#define ANTIALIASING_RELATED_SETTINGS
#define EMISSION_RELATED_SETTINGS
#define SPECULAR_RELATED_SETTINGS
#define FORWARD_SPECULAR_RELATED_SETTINGS
#define SHADOWMAP_CONSTANT_RELATED_SETTINGS
#define AMBIENT_LIGHT_RELATED_SETTINGS
#define VOLUMETRIC_CLOUD_RELATED_SETTINGS
#define WATER_RELATED_SETTINGS
#include "/lib/settings.glsl"

#include "/lib/macro_lod_mod.glsl"

#undef FLASHLIGHT_BOUNCED_INDIRECT
uniform int hideGUI;
#if defined IS_LPV_ENABLED && !defined COLORWHEEL
	#extension GL_ARB_shader_image_load_store: enable
	#extension GL_ARB_shading_language_packing: enable
#endif

#include "/lib/res_params.glsl"

varying vec4 lmtexcoord;
varying vec4 color;
uniform vec4 entityColor;

#ifdef OVERWORLD_SHADER
	const bool shadowHardwareFiltering = true;
	uniform sampler2D shadow;
	
	#ifdef IS_IRIS
		uniform sampler2DShadow shadowtex0HW;
		uniform sampler2DShadow shadowtex1HW;
	#endif

	#ifdef TRANSLUCENT_COLORED_SHADOWS
		uniform sampler2D shadowcolor0;
		uniform sampler2DShadow shadowtex0;
		uniform sampler2DShadow shadowtex1;
	#endif
	
	uniform float lightSign;
	flat varying vec3 WsunVec;

	flat varying vec3 averageSkyCol_Clouds;
	flat varying vec4 lightCol;
#endif


flat varying float HELD_ITEM_BRIGHTNESS;
#if defined ENTITIES && defined IS_IRIS
	flat varying int NAMETAG;
#endif

uniform sampler2D noisetex;
uniform sampler2D depthtex1;
uniform sampler2D depthtex0;
uniform sampler2D colortex7;
uniform sampler2D colortex12;
uniform sampler2D colortex13;
uniform sampler2D colortex14;
uniform sampler2D colortex5;
uniform sampler2D colortex3;
uniform sampler2D colortex4;
uniform sampler2D colortex6;

uniform sampler2D texture;
uniform sampler2D specular;
uniform sampler2D normals;

#ifdef IS_LPV_ENABLED
	uniform usampler1D texBlockData;
	uniform sampler3D texLpv1;
	uniform sampler3D texLpv2;
#endif

uniform float alphaTestRef;

varying vec4 tangent;
varying vec4 normalMat;
varying vec3 binormal;
varying vec3 flatnormal;
#ifdef LARGE_WAVE_DISPLACEMENT
varying vec3 largeWaveDisplacementNormal;
#endif
#if defined CHUNK_FADE_EFFECT
	varying float chunkFade;
#endif

uniform vec3 sunVec;
uniform float near;
// uniform float far;
uniform float sunElevation;

uniform int isEyeInWater;
uniform float rainStrength;
uniform float skyIntensityNight;
uniform float skyIntensity;
uniform ivec2 eyeBrightnessSmooth;
uniform float nightVision;

uniform int frameCounter;
uniform float frameTimeCounter;
uniform vec2 texelSize;

uniform float viewWidth;
uniform float viewHeight;
uniform float aspectRatio;

uniform mat4 gbufferPreviousModelView;
uniform vec3 previousCameraPosition;

uniform float moonIntensity;
uniform float sunIntensity;
uniform vec3 sunColor;
uniform vec3 nsunColor;

uniform float waterEnteredAltitude;

#include "/lib/util.glsl"
#include "/lib/Shadow_Params.glsl"
#include "/lib/color_transforms.glsl"
#include "/lib/projections.glsl"
#include "/lib/sky_gradient.glsl"
#include "/lib/waterBump.glsl"

#define LIGHTNINGFLASH_DIFFUSE
#include "/lib/lightning_stuff.glsl"

#ifdef OVERWORLD_SHADER
	flat varying float Flashing;
	
	#include "/lib/scene_controller.glsl"
	
	#define CLOUDSHADOWSONLY
	#include "/lib/volumetricClouds.glsl"

#endif

#ifdef END_SHADER
	#include "/lib/end_fog.glsl"
#endif

uniform int heldItemId;
uniform int heldItemId2;
uniform int heldBlockLightValue;
uniform int heldBlockLightValue2;
uniform vec3 OVERDRAW_PREVENTION_SCALE;

#ifdef IS_LPV_ENABLED

	#include "/lib/hsv.glsl"
	#include "/lib/voxel_common.glsl"
	#include "/lib/lpv_render.glsl"
#endif


#include "/lib/specular.glsl"
#include "/lib/diffuse_lighting.glsl"



float interleaved_gradientNoise_temporal(){
	#if TAA_MODE > 0
		return fract(52.9829189*fract(0.06711056*gl_FragCoord.x + 0.00583715*gl_FragCoord.y ) + 1.0/1.6180339887 * frameCounter);
	#else
		return fract(52.9829189*fract(0.06711056*gl_FragCoord.x + 0.00583715*gl_FragCoord.y ) + 1.0/1.6180339887);
	#endif
}

float interleaved_gradientNoise(){
	vec2 coord = gl_FragCoord.xy;
	float noise = fract(52.9829189*fract(0.06711056*coord.x + 0.00583715*coord.y));
	return noise;
}

float R2_dither(){
	vec2 coord = gl_FragCoord.xy ;

	#if TAA_MODE > 0
		coord += + (frameCounter%40000) * 2.0;
	#endif
	
	vec2 alpha = vec2(0.75487765, 0.56984026);
	return fract(alpha.x * coord.x + alpha.y * coord.y ) ;
}

float blueNoise(){
	#if TAA_MODE > 0
  		return fract(texelFetch(noisetex, ivec2(gl_FragCoord.xy)%512, 0).a + 1.0/1.6180339887 * frameCounter);
	#else
		return fract(texelFetch(noisetex, ivec2(gl_FragCoord.xy)%512, 0).a + 1.0/1.6180339887);
	#endif
}

#include "/lib/TAA_jitter.glsl"

varying vec3 viewVector;
vec3 getParallaxDisplacement(vec3 waterPos, vec3 playerPos) {

	float largeWaves = texture(noisetex, waterPos.xy / 600.0 ).b;
	float largeWavesCurved = pow(1.0-pow(1.0-largeWaves,2.5),4.5);

	float waterHeight = getWaterHeightmap(waterPos.xy, largeWaves, largeWavesCurved);
	// waterHeight = exp(-20.0*sqrt(waterHeight));
	waterHeight = exp(-7.0*exp(-7.0*waterHeight)) * 0.25;
	// waterHeight = pow(pow(waterHeight,0.2),2) *0.25;
	
	vec3 parallaxPos = waterPos;

	parallaxPos.xy += (viewVector.xy / -viewVector.z) * waterHeight;

	return parallaxPos;
}

vec3 applyBump(mat3 tbnMatrix, vec3 bump, float mult){
	float bumpmult = mult;
	bump = bump * vec3(bumpmult, bumpmult, bumpmult) + vec3(0.0f, 0.0f, 1.0f - bumpmult);
	return normalize(bump*tbnMatrix);
}


vec2 CleanSample(
	int samples, float totalSamples, float noise
){

	// this will be used to make 1 full rotation of the spiral. the mulitplication is so it does nearly a single rotation, instead of going past where it started
	float variance = noise * 0.897;

	// for every sample input, it will have variance applied to it.
	float variedSamples = float(samples) + variance;
	
	// for every sample, the sample position must change its distance from the origin.
	// otherwise, you will just have a circle.
    float spiralShape = sqrt(variedSamples / (totalSamples + variance));

	float shape = 2.26; // this is very important. 2.26 is very specific
    float theta = variedSamples * (PI * shape);

	float x =  cos(theta) * spiralShape;
	float y =  sin(theta) * spiralShape;

    return vec2(x, y);
}

vec3 viewToWorld(vec3 viewPos) {
    vec4 pos;
    pos.xyz = viewPos;
    pos.w = 0.0;
    pos = gbufferModelViewInverse * pos ;
    return pos.xyz;
}

vec3 worldToView(vec3 worldPos) {
    vec4 pos = vec4(worldPos, 0.0);
    pos = gbufferModelView * pos;
    return pos.xyz;
}

vec4 encode (vec3 n, vec2 lightmaps){
	n.xy = n.xy / dot(abs(n), vec3(1.0));
	n.xy = n.z <= 0.0 ? (1.0 - abs(n.yx)) * sign(n.xy) : n.xy;
    vec2 encn = clamp(n.xy * 0.5 + 0.5,-1.0,1.0);
	
    return vec4(encn,vec2(lightmaps.x,lightmaps.y));
}

//encoding by jodie
float encodeVec2(vec2 a){
    const vec2 constant1 = vec2( 1., 256.) / 65535.;
    vec2 temp = floor( a * 255. );
	return temp.x*constant1.x+temp.y*constant1.y;
}

float encodeVec2(float x,float y){
    return encodeVec2(vec2(x,y));
}

float ld(float dist) {
    return (2.0 * near) / (far + near - dist * (far - near));
}

uniform float dhFarPlane;

#include "/lib/DistantHorizons_projections.glsl"




// #undef BASIC_SHADOW_FILTER

#ifdef OVERWORLD_SHADER


#include "/lib/Shadows.glsl"

float ComputeShadowMap(inout vec3 directLightColor, vec3 playerPos, float maxDistFade, float noise, in vec3 geoNormals, inout float shadowhitdepth){

	// setup shadow projection
	vec3 projectedShadowPosition = mat3(shadowModelView) * playerPos + shadowModelView[3].xyz;

	// projection with NO BIAS for subsurface scattering depth difference.
	#if defined IS_IRIS && defined FORWARD_RENDERED_SSS
		if(shadowhitdepth > 1e-6){
			vec3 shadowProjectionPos = projectedShadowPosition;
			shadowProjectionPos = diagonal3(shadowProjection) * shadowProjectionPos + shadowProjection[3].xyz;
			// un-distort
			#ifdef DISTORT_SHADOWMAP
				shadowProjectionPos.xy *= calcDistort(shadowProjectionPos.xy);
			#endif
					shadowProjectionPos.z += shadowProjection[3].z * 0.0013;
			shadowProjectionPos = shadowProjectionPos * vec3(0.5,0.5,0.5/6.0) + vec3(0.5);
			shadowhitdepth = max(shadowProjectionPos.z - texture(shadow, shadowProjectionPos.xy).x, 0.0)*1000.0;
		}else{
			shadowhitdepth = 0.0;
		}
	#endif

	applyShadowBias(projectedShadowPosition, playerPos, geoNormals);
	projectedShadowPosition = diagonal3(shadowProjection) * projectedShadowPosition + shadowProjection[3].xyz;

	#ifdef DISTORT_SHADOWMAP
		float distortFactor = calcDistort(projectedShadowPosition.xy);
		projectedShadowPosition.xy *= distortFactor;
	#else
		float distortFactor = 1.0;
	#endif
	
	projectedShadowPosition.z += shadowProjection[3].z * 0.0012;
	projectedShadowPosition = projectedShadowPosition * vec3(0.5,0.5,0.5/6.0) + vec3(0.5);

	float shadowmap = 0.0;
	vec3 translucentTint = vec3(0.0);

	float avgDepth = 0.0;

	#ifdef BASIC_SHADOW_FILTER
		int samples = int(SHADOW_FILTER_SAMPLE_COUNT * 0.5);
		float rdMul = (4.0*distortFactor*d0*k/shadowMapResolution) * 0.3;

		for(int i = 0; i < samples; i++){
			vec2 offsetS = CleanSample(i, samples - 1, noise) * rdMul;
			projectedShadowPosition.xy += offsetS;
	#else
		int samples = 1;
	#endif
	
		#ifdef TRANSLUCENT_COLORED_SHADOWS
			// determine when opaque shadows are overlapping translucent shadows by getting the difference of opaque depth and translucent depth
			float shadowDepthDiff = pow(clamp((shadow2D(shadowtex1HW, projectedShadowPosition).x - projectedShadowPosition.z) * 2.0,0.0,1.0),2.0);

			// get opaque shadow data to get opaque data from translucent shadows.
			float opaqueShadow = shadow2D(shadowtex0HW, projectedShadowPosition).x;
			shadowmap += max(opaqueShadow, shadowDepthDiff);

			// get translucent shadow data
			vec4 translucentShadow = shadow2D(shadowcolor0, projectedShadowPosition.xy);

			// this curve simply looked the nicest. it has no other meaning.
			float shadowAlpha = pow(1.0 - pow(translucentShadow.a,5.0),0.2);

			// normalize the color to remove luminance, and keep the hue. remove all opaque color.
			// mulitply shadow alpha to shadow color, but only on surfaces facing the lightsource. this is a tradeoff to protect subsurface scattering's colored shadow tint from shadow bias on the back of the caster.
			translucentShadow.rgb = max(normalize(translucentShadow.rgb + 0.0001), max(opaqueShadow, 1.0-shadowAlpha)) * shadowAlpha;

			// make it such that full alpha areas that arent in a shadow have a value of 1.0 instead of 0.0
			translucentTint += mix(translucentShadow.rgb, vec3(1.0),  opaqueShadow*shadowDepthDiff);
		#else
			shadowmap += shadow2D(shadowtex0HW, projectedShadowPosition).x;
		#endif


	#ifdef BASIC_SHADOW_FILTER
		}
	#endif

	#ifdef TRANSLUCENT_COLORED_SHADOWS
		// tint the lightsource color with the translucent shadow color
		directLightColor *= mix(vec3(1.0), translucentTint.rgb / samples, maxDistFade);
	#endif


	return shadowmap / samples;
	// return mix(1.0, shadowmap / samples, maxDistFade);
}
#endif

void convertHandDepth(inout float depth) {
    float ndcDepth = depth * 2.0 - 1.0;
    ndcDepth /= MC_HAND_DEPTH;
    depth = ndcDepth * 0.5 + 0.5;
}

void Emission(
	inout vec3 Lighting,
	vec3 Albedo,
	float Emission
){
	if( Emission < 254.5/255.0) Lighting = mix(Lighting, Albedo * 5.0 * Emissive_Brightness, pow(Emission, Emissive_Curve));
}

float bias(){
	#ifdef SCALE_MIPMAP_WITH_RESOLUTION
		// bias mipmapping as window resolution and / or render scale changes.
		#if TAA_MODE == 3
			return (1.0 - texelSize.x * 2560.0) + (0.0 - (1.0-RENDER_SCALE.x) * 2.0);
		#else
			return 1.0 - texelSize.x * 2560.0;
		#endif
	#else
		return 0.0;
	#endif
}

float lumaSSS(vec3 color) {
	return dot(color,vec3(0.07, 0.72, 0.3));
}

float CustomPhase(float LightPos){

	float PhaseCurve = 1.0 - LightPos;
	float Final = exp2(sqrt(PhaseCurve) * -25.0);
	Final += exp(PhaseCurve * -10.0)*0.5;

	return Final;
}

vec3 SubsurfaceScattering_sun(vec3 albedo, float Scattering, float Density, float lightPos){
	// Density = 1.0;
	Scattering *= DIRECT_SSS_DENSITY_MULT;
	float density = 1e-6 + Density*2.0;

	float scatterGradient = exp(-7.0 * (1.0-max(1.0 - Scattering/density, 0.0)));
	vec3 absorbColor = max(albedo + (albedo - lumaSSS(albedo))*(1.0-scatterGradient) * (float(DIRECT_SSS_ABSORBANCE_AMOUNT)/100.0f),0.0);
	vec3 scatter = scatterGradient*absorbColor;

	#if SSS_TYPE == 3
		scatter *= pow(Density, LabSSS_Curve);
	#else
		if(Density < 0.01) scatter = vec3(0.0);
	#endif
	
	scatter *= 1.0 + CustomPhase(lightPos)*6.0; // ~10x brighter at the peak

	return scatter * DIRECT_SSS_BRIGHTNESS;	
}

vec3 allocatePrecision_TangentNormal(vec3 normals){
  	vec3 newNormal = normals;
	
	if(normals.x < 0.0) {
		newNormal.x = -sqrt(1.0-pow(1.0-clamp(-newNormal.x,0.0,1.0),2));
	}else{
		newNormal.x =  sqrt(1.0-pow(1.0-clamp( newNormal.x,0.0,1.0),2));
	}
	if(normals.y < 0.0) {
		newNormal.y = -sqrt(1.0-pow(1.0-clamp(-newNormal.y,0.0,1.0),2));
	}else{
		newNormal.y =  sqrt(1.0-pow(1.0-clamp( newNormal.y,0.0,1.0),2));
  	}
	if(normals.z < 0.0) {
		newNormal.z = -sqrt(1.0-pow(1.0-clamp(-newNormal.z,0.0,1.0),2));
	}else{
		newNormal.z =  sqrt(1.0-pow(1.0-clamp( newNormal.z,0.0,1.0),2));
  	}
	
	return clamp(newNormal + newNormal*(interleaved_gradientNoise_temporal()-0.5)*0.015,-1.0,1.0);
}
// vec4 toClipSpace3(vec3 viewSpacePosition) {
//     return vec4(projMAD(gl_ProjectionMatrix, viewSpacePosition),-viewSpacePosition.z);
// }
vec3 projectanddivide(mat4 projectionMatrix, vec3 position){
	vec4 homopos = projectionMatrix *vec4(position,1.0);

	return homopos.xyz / homopos.w;

}
//////////////////////////////VOID MAIN//////////////////////////////
//////////////////////////////VOID MAIN//////////////////////////////
//////////////////////////////VOID MAIN//////////////////////////////
//////////////////////////////VOID MAIN//////////////////////////////
//////////////////////////////VOID MAIN//////////////////////////////

/* RENDERTARGETS:2,7,11,14 */


void main() {
if (gl_FragCoord.x * texelSize.x < 1.0  && gl_FragCoord.y * texelSize.y < 1.0 )	{
	
	#if defined CHUNK_FADE_EFFECT && defined WORLD && !defined ENTITIES && !defined HAND && !defined BLOCKENTITIES
		if(clamp(blueNoise(),0.0,1.0) > chunkFade + 1e-5 && chunkFade > -1) {discard; return;}
	#endif

	vec3 FragCoord = gl_FragCoord.xyz;
	float mipmapBias = bias();

	#if TAA_MODE > 0
		vec2 tempOffset = taaJitter;
		vec3 viewPos = toScreenSpace(FragCoord*vec3(texelSize/RENDER_SCALE,1.0)-vec3(vec2(tempOffset)*texelSize*0.5, 0.0));
	#else
		vec3 viewPos = toScreenSpace(FragCoord*vec3(texelSize/RENDER_SCALE,1.0));
	#endif

	vec3 feetPlayerPos = mat3(gbufferModelViewInverse) * viewPos;
////////////////////////////////////////////////////////////////////////////////
//////////////////////////////// MATERIAL MASKS ////////////////////////////////
////////////////////////////////////////////////////////////////////////////////
	
	float MATERIALS = normalMat.w;

	// 1.0 = water mask
	// 0.9 = entity mask
	// 0.8 = reflective entities
	// 0.7 = reflective blocks
	// 0.4 = translucent particles
	// 0.3 = hand mask

	#ifdef HAND
		MATERIALS = 0.3;
	#endif

	// bool isHand = abs(MATERIALS - 0.1) < 0.01;
	bool isWater = MATERIALS > 0.99;
	bool isReflectiveEntity = abs(MATERIALS - 0.8) < 0.01;
	bool isReflective = abs(MATERIALS - 0.7) < 0.01 || isWater || isReflectiveEntity;
	bool isEntity = abs(MATERIALS - 0.9) < 0.01 || isReflectiveEntity;

////////////////////////////////////////////////////////////////////////////////
/////////////////////////////////// ALBEDO /////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////

	vec2 lightmap = lmtexcoord.zw;
	
	#ifdef COLORWHEEL
		vec4 col = texture(texture, lmtexcoord.xy, mipmapBias);
    	float ao;
    	vec4 overlayColor;

    	clrwl_computeFragment(col, col, lightmap, ao, overlayColor);
		
		gl_FragData[0] = col;

	#else
		gl_FragData[0] = texture(texture, lmtexcoord.xy, mipmapBias);
		gl_FragData[0].a *= color.a;
	#endif

	#if DEBUG_VIEW == debug_ALBEDO
		vec4 unalteredAlbedo = vec4(toLinear(gl_FragData[0].rgb*color.rgb),gl_FragData[0].a);
	#endif
	
	float UnchangedAlpha = gl_FragData[0].a;

	#ifdef WhiteWorld
		gl_FragData[0].rgb = vec3(1.0);
		gl_FragData[0].a = 1.0;
	#endif

	vec3 Albedo = toLinear(gl_FragData[0].rgb*color.rgb);


	#ifndef WhiteWorld
		#ifdef USE_WATER_BLOCK_TEXTURE
			if (isWater) Albedo *= sqrt(luma(Albedo));
		#else
			if (isWater){
				gl_FragData[0].a = 1.0/255.0;
				Albedo = vec3(0.0);
			}
		#endif
	#endif

	if(gl_FragData[0].a < alphaTestRef){discard; return;}

	#ifdef ENTITIES
		Albedo.rgb = mix(Albedo.rgb, entityColor.rgb, clamp(entityColor.a*1.5,0,1));
	#endif

	vec4 GLASS_TINT_COLORS = vec4(Albedo, UnchangedAlpha);
	
	#ifdef BIOME_TINT_WATER
		if (isWater) GLASS_TINT_COLORS.rgb = toLinear(color.rgb);
	#endif

////////////////////////////////////////////////////////////////////////////////
//////////////////////////////// NORMALS ///////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////

	vec3 normal = normalMat.xyz; // in viewSpace
	vec3 geoNormals = viewToWorld(normal).xyz; // for refractions

	#ifdef PHYSICS_OCEAN_V3
  		PhysicsOceanData ocean = physics_oceanFragment();
		ocean.normal = worldToView(ocean.normal);

		#ifdef USING_LOD_MOD
			float PHYSICS_OCEAN_TRANSITION = 1.0-pow(1.0-pow(1.0-clamp(1.0-length(feetPlayerPos.xz)/max(far,0.0),0,1),5),5);
		#else
			float PHYSICS_OCEAN_TRANSITION = 0.0;
		#endif

		if (isWater){
			if (!gl_FrontFacing) {
   			    ocean.normal = -ocean.normal;
   			}

			normal = mix(ocean.normal, normal, PHYSICS_OCEAN_TRANSITION);

			Albedo = mix(Albedo, vec3(1.0), ocean.foam);
			gl_FragData[0].a = mix(1.0/255.0, 1.0, ocean.foam);
		}
	#endif

	vec3 worldSpaceNormal = viewToWorld(normal).xyz;
	
	#ifdef LARGE_WAVE_DISPLACEMENT
		if (isWater){
			normal = largeWaveDisplacementNormal;
		}
	#endif

	vec3 tangent2 = normalize(cross(tangent.rgb, normal)*tangent.w);
	mat3 tbnMatrix = mat3(tangent.x, tangent2.x, normal.x,
						  tangent.y, tangent2.y, normal.y,
						  tangent.z, tangent2.z, normal.z);


	vec3 NormalTex = vec3(texture(normals, lmtexcoord.xy, mipmapBias).xy,0.0);
	NormalTex.xy = NormalTex.xy*2.0-1.0;
	NormalTex.z = abs(sqrt(1.0 - dot(NormalTex.xy, NormalTex.xy)));

	#if !defined HAND
		if (isWater){
			vec3 playerPos = (mat3(gbufferModelViewInverse) * viewPos + gbufferModelViewInverse[3].xyz);
			vec3 waterPos = playerPos;

			vec3 flowDir = normalize(worldSpaceNormal*10.0) * frameTimeCounter * 2.0 * WATER_WAVE_SPEED;
			
			vec2 newPos = playerPos.xy + cameraPosition.xy + abs(flowDir.xz);
			newPos = mix(newPos, playerPos.zy + cameraPosition.zy + abs(flowDir.zx), clamp(abs(worldSpaceNormal.x),0.0,1.0));
			newPos = mix(newPos, playerPos.xz + cameraPosition.xz, clamp(abs(worldSpaceNormal.y),0.0,1.0));
			waterPos.xy = newPos;
		
			waterPos.xyz = getParallaxDisplacement(waterPos, playerPos);
			
			vec3 bump = normalize(getWaveNormal(waterPos, playerPos, false));

			float bumpmult = WATER_WAVE_STRENGTH;
			bump = bump * vec3(bumpmult, bumpmult, bumpmult) + vec3(0.0f, 0.0f, 1.0f - bumpmult);

			NormalTex.xyz = bump;
		}
	#endif
	
	#ifdef PHYSICS_OCEAN_V3
		normal = applyBump(tbnMatrix, NormalTex.xyz, isWater ? PHYSICS_OCEAN_TRANSITION : NORMAL_MAP_MULT);
	#else
		normal = applyBump(tbnMatrix, NormalTex.xyz, isWater ? 1.0 : NORMAL_MAP_MULT);
	#endif

	worldSpaceNormal = viewToWorld(normal);

	float nameTagMask = 0.0;

	#if defined ENTITIES && defined IS_IRIS
		if(NAMETAG > 0) nameTagMask = 0.1;
	#endif

	vec3 stupidshit = clamp(allocatePrecision_TangentNormal(-normalMat.xyz + normal.xyz)*0.5+0.5,0,1);
	GLASS_TINT_COLORS = clamp(GLASS_TINT_COLORS,0,1);
	gl_FragData[2] = vec4(	encodeVec2(stupidshit.xy),
							encodeVec2(vec2(stupidshit.z, GLASS_TINT_COLORS.r)), 
							encodeVec2(GLASS_TINT_COLORS.gb), 
							encodeVec2(GLASS_TINT_COLORS.a, nameTagMask));

////////////////////////////////////////////////////////////////////////////////
//////////////////////////////// SPECULARS /////////////////////////////////////
////////////////////////////////////////////////////////////////////////////////

	vec4 SpecularTex = texture(specular, lmtexcoord.xy, mipmapBias).rgba;
	
		// gl_FragData[4].rgba = SpecularTex;


	float LabSSS = clamp((-65.0 + SpecularTex.b * 255.0) / 190.0 ,0.0,1.0);
	
	#ifdef ENTITIES
		if(isReflectiveEntity) LabSSS = 0.5;
	#endif
	

////////////////////////////////////////////////////////////////////////////////
//////////////////////////////// DIFFUSE LIGHTING //////////////////////////////
////////////////////////////////////////////////////////////////////////////////

	
	#if MC_VERSION < 12109
		#if !defined OVERWORLD_SHADER
			lightmap.y = 1.0;
		#endif
	#else
		#if !defined OVERWORLD_SHADER && !defined END_SHADER
			lightmap.y = 1.0;
		#endif
	#endif

	vec3 Indirect_lighting = vec3(0.0);
	vec3 MinimumLightColor = vec3(1.0);
	vec3 Direct_lighting = vec3(0.0);

	#ifdef OVERWORLD_SHADER
		vec3 DirectLightColor = lightCol.rgb/2400.0;
		vec3 AmbientLightColor = averageSkyCol_Clouds/900.0;

		#ifdef USE_CUSTOM_DIFFUSE_LIGHTING_COLORS
			DirectLightColor = luma(DirectLightColor) * vec3(DIRECTLIGHT_DIFFUSE_R,DIRECTLIGHT_DIFFUSE_G,DIRECTLIGHT_DIFFUSE_B);
			AmbientLightColor = luma(AmbientLightColor) * vec3(INDIRECTLIGHT_DIFFUSE_R,INDIRECTLIGHT_DIFFUSE_G,INDIRECTLIGHT_DIFFUSE_B);
		#endif
		
		if(!isWater && isEyeInWater == 1){
			float distanceFromWaterSurface = cameraPosition.y - waterEnteredAltitude;
			float waterdepth = max(-(feetPlayerPos.y + distanceFromWaterSurface),0.0);

			DirectLightColor *= exp(-vec3(Water_Absorb_R, Water_Absorb_G, Water_Absorb_B) * (waterdepth/abs(WsunVec.y)));
			DirectLightColor *= pow(waterCaustics(feetPlayerPos + cameraPosition, WsunVec, -(feetPlayerPos.y + distanceFromWaterSurface))*WATER_CAUSTICS_BRIGHTNESS, WATER_CAUSTICS_POWER);
		}

		// float NdotL = clamp((-15 + dot(normal, normalize(WsunVec*mat3(gbufferModelViewInverse)))*255.0) / 240.0  ,0.0,1.0);
		float NdotL = clamp((-15 + dot(normal, normalize(WsunVec*mat3(gbufferModelViewInverse)))*255.0) / 240.0  ,0.0,1.0);
		float Shadows = 1.0;

		float shadowMapFalloff = smoothstep(0.0, 1.0, min(max(1.0 - length(feetPlayerPos) / (shadowDistance+16),0.0)*5.0,1.0));
		float shadowMapFalloff2 = smoothstep(0.0, 1.0, min(max(1.0 - length(feetPlayerPos) / shadowDistance,0.0)*5.0,1.0));
		
		#ifdef ENTITIES
			float shadowMapFalloff_entities = smoothstep(0.0, 1.0, min(max(1.0 - length(feetPlayerPos) / (shadowDistance*entityShadowDistanceMul),0.0)*10.0,1.0));
			
			LabSSS *= shadowMapFalloff_entities;
		#endif

		float LM_shadowMapFallback = min(max(lightmap.y-0.8, 0.0) * 25,1.0);

		vec3 shadowPlayerPos = mat3(gbufferModelViewInverse) * viewPos + gbufferModelViewInverse[3].xyz;
		
		float shadowhitdepth = LabSSS;
		Shadows = ComputeShadowMap(DirectLightColor, shadowPlayerPos, shadowMapFalloff, blueNoise(), geoNormals,shadowhitdepth);

		// Shadows = mix(LM_shadowMapFallback, Shadows, shadowMapFalloff2);
		Shadows *= mix(LM_shadowMapFallback,1.0,shadowMapFalloff2);

		float cloudShadows = GetCloudShadow(feetPlayerPos+cameraPosition, WsunVec);
		Shadows *= cloudShadows;

		Direct_lighting = DirectLightColor * NdotL * Shadows;

		#ifdef FORWARD_RENDERED_SSS
			vec3 subSurfaceScattering = vec3(0.0);
			if(LabSSS > 1e-6) subSurfaceScattering = SubsurfaceScattering_sun(Albedo, shadowhitdepth, LabSSS, clamp(dot(normalize(feetPlayerPos), WsunVec),0.0,1.0));
			subSurfaceScattering *= cloudShadows*cloudShadows;
		#endif

		vec3 indirectNormal = worldSpaceNormal / dot(abs(worldSpaceNormal),vec3(1.0));
		float SkylightDir = clamp(indirectNormal.y*0.7+0.3,0.0,1.0);

		float skylight = mix(0.2 + 2.3*(1.0-lightmap.y), 2.5, SkylightDir)/2.5;
		AmbientLightColor *= skylight;

		Indirect_lighting = doIndirectLighting(AmbientLightColor, MinimumLightColor, lightmap.y);
	#endif

	#ifdef NETHER_SHADER
		Indirect_lighting = volumetricsFromTex(worldSpaceNormal, colortex4, 0).rgb / 1200.0 / 1.5;
	#endif

	#ifdef END_SHADER

		#ifdef END_LIGHTNING
			float vortexBounds = clamp(vortexBoundRange - length(feetPlayerPos+cameraPosition), 0.0,1.0);
		#else
			float vortexBounds = 1.0;
		#endif

		float lightningflash = 0.0;
        vec3 lightPos = LightSourcePosition(feetPlayerPos+cameraPosition, cameraPosition,vortexBounds,lightningflash);
		vec3 lightColors = LightSourceColors(vortexBounds, lightningflash);
		
		float end_NdotL = clamp(dot(worldSpaceNormal, normalize(-lightPos))*0.5+0.5,0.0,1.0);
		end_NdotL *= end_NdotL;

		float fogShadow = GetEndFogShadow(feetPlayerPos+cameraPosition, lightPos);
		float endPhase = endFogPhase(lightPos);

		Direct_lighting += pow(lightmap.y,5) *lightColors * endPhase * end_NdotL * fogShadow;

		vec3 AmbientLightColor = vec3(0.3,0.6,1.0);
		
			float newFlash = dot(normalize(feetPlayerPos),normalize(endFlashPositionWorldSpace));
			newFlash = clamp(mix(newFlash-1.0, newFlash*0.5+0.5, 1.0-pow(1.0-endFlashIntensity,3)),0.0,1.0);
			newFlash = exp(-8.0*(1.0-newFlash));
			vec3 superNova = vec3(0.5,0.0,1.0) * newFlash * clamp(dot(endFlashPositionWorldSpace,worldSpaceNormal),0,1) * 0.5;

			float afterGlow = dot(normalize(feetPlayerPos),normalize(endFlashPositionWorldSpaceSaved));
			afterGlow = (0.5 + pow(clamp(afterGlow*0.5+0.5,0.0,1.0),4.0)*5.0) * 0.1;
			vec3 afterGlowCol = vec3(0.0,0.3,0.8) * 0.2 * afterGlow * slowEndFlashIntensity * clamp(dot(endFlashPositionWorldSpaceSaved,worldSpaceNormal),0,1);

			Indirect_lighting += (superNova + afterGlowCol) * lightmap.y*lightmap.y*lightmap.y;

		Indirect_lighting = Indirect_lighting + 0.7 * Indirect_lighting * dot(worldSpaceNormal, normalize(feetPlayerPos));
		Indirect_lighting *= 0.035 * lightmap.y*lightmap.y;

		Indirect_lighting += MinimumLightColor * (MIN_LIGHT_AMOUNT * 0.02 * 0.2 + nightVision*0.02);
	#endif

	///////////////////////// BLOCKLIGHT LIGHTING OR LPV LIGHTING OR FLOODFILL COLORED LIGHTING
	#ifdef IS_LPV_ENABLED
		vec3 normalOffset = vec3(0.0);

		if (any(greaterThan(abs(viewToWorld(normalMat.xyz).xyz), vec3(1.0e-6))))
			normalOffset = 0.5*worldSpaceNormal;

		#if LPV_NORMAL_STRENGTH > 0
			if (any(greaterThan(abs(normal), vec3(1.0e-6)))) {
				vec3 texNormalOffset = -normalOffset + worldSpaceNormal;
				normalOffset = mix(normalOffset, texNormalOffset, (LPV_NORMAL_STRENGTH*0.01));
			}
		#endif

		vec3 lpvPos = GetVoxelPosition(feetPlayerPos) + normalOffset;
	#else
		const vec3 lpvPos = vec3(0.0);
	#endif

	Indirect_lighting += doBlockLightLighting( vec3(TORCH_R,TORCH_G,TORCH_B), lightmap.x, feetPlayerPos, lpvPos);
	
	// turn into struct later
	vec3 mainHandPos = vec3(0.0);
	vec3 mainHandCol = vec3(0.0);
	vec3 offHandPos = vec3(0.0);
	vec3 offHandCol = vec3(0.0);

	#if HANDHELD_LIGHTSOURCE_MODE > 0
		doHandHeldLight(
			viewPos, worldSpaceNormal
			,mainHandPos, mainHandCol, offHandPos, offHandCol
		);

		Indirect_lighting += mainHandCol + offHandCol;
	#endif

	#if defined LIGHTNING_FLASH
		Indirect_lighting += createLightningPointLight(feetPlayerPos, lightningBoltPosition.xyz, worldSpaceNormal) * lightmap.y*lightmap.y*lightmap.y*lightmap.y;
	#endif

	vec3 FinalColor = (Indirect_lighting + Direct_lighting) * Albedo;
	#if defined OVERWORLD_SHADER
		#if defined IS_IRIS && defined FORWARD_RENDERED_SSS
			FinalColor = DirectLightColor * mix(subSurfaceScattering, Albedo, NdotL * Shadows);
		#else
			FinalColor = DirectLightColor * Albedo * NdotL * Shadows;
		#endif
		
		FinalColor += Indirect_lighting* Albedo;
	#endif

	#if EMISSIVE_TYPE == 2 || EMISSIVE_TYPE == 3
		Emission(FinalColor, Albedo, SpecularTex.a);
	#endif

////////////////////////////////////////////////////////////////////////////////
//////////////////////////////// SPECULAR LIGHTING /////////////////////////////
////////////////////////////////////////////////////////////////////////////////

	#ifdef DAMAGE_BLOCK_EFFECT
		#undef FORWARD_SPECULAR
	#endif

	#ifdef FORWARD_SPECULAR

		float harcodedF0 = 0.02;
		
		// if nothing is chosen, no smoothness and no reflectance
		vec2 specularValues = vec2(1.0, 0.0); 

		// hardcode specular values for select blocks like glass, water, and slime
		if(isReflective) specularValues = vec2(1.0, harcodedF0);

		// detect if the specular texture is used, if it is, overwrite hardcoded values
		if(SpecularTex.r > 0.0 && SpecularTex.g <= 1.0) specularValues = SpecularTex.rg;
		
		float f0 = isReflective ? max(specularValues.g, harcodedF0) : specularValues.g;
		bool isHand = false;

		#ifdef HAND
			isHand = true;
			f0 = max(specularValues.g, harcodedF0);
		#endif
		
		float roughness = specularValues.r; 
		
		// gl_FragData[4].r = isWater ? 1.0 : roughness;	

		if(UnchangedAlpha <= 0.0 && !isReflective) f0 = 0.0;

		if(SpecularTex.g == 0.0 && SpecularTex.r > 0.0) f0 = harcodedF0;

		if (f0 > 0.0){
			if(isReflective) f0 = max(f0, harcodedF0);
			
			float reflectance = 0.0;

			#if !defined OVERWORLD_SHADER
				vec3 WsunVec = vec3(0.0);
				vec3 DirectLightColor = WsunVec;
				float Shadows = 0.0;
			#endif
			
			vec3 specularReflections = specularReflections(viewPos, normalize(feetPlayerPos), WsunVec, vec3(blueNoise(), vec2(interleaved_gradientNoise_temporal())), worldSpaceNormal, roughness, f0, Albedo, FinalColor*gl_FragData[0].a, DirectLightColor * Shadows, lightmap.y, isHand, isWater, reflectance, normalize(mainHandPos), mainHandCol, normalize(offHandPos), offHandCol);
			
			gl_FragData[0].a = gl_FragData[0].a + (1.0-gl_FragData[0].a) * reflectance;
		
			// invert the alpha blending darkening on the color so you can interpolate between diffuse and specular and keep buffer blending
			gl_FragData[0].rgb = clamp(specularReflections / gl_FragData[0].a * 0.1,0.0,65000.0);
			
		}else{
			gl_FragData[0].rgb = clamp(FinalColor * 0.1,0.0,65000.0);
		}
	#else
		gl_FragData[0].rgb = FinalColor*0.1;
	#endif

	#if defined ENTITIES
		// do not allow specular to be very visible in these regions on entities
		// this helps with specular on slimes, and entities with skin overlays like piglins/players
    	if (!gl_FrontFacing) {
			gl_FragData[0] = vec4(FinalColor*0.1, UnchangedAlpha);
		}
	#endif
	
	#if defined DISTANT_HORIZONS && defined DH_OVERDRAW_PREVENTION && !defined HAND
		#if OVERDRAW_MAX_DISTANCE == 0
			float maxOverdrawDistance = far;
		#else
			float maxOverdrawDistance = OVERDRAW_MAX_DISTANCE;
		#endif
        float velocity = clamp(1.0 - length(OVERDRAW_PREVENTION_SCALE),1e-6,1.0);

		bool WATER = texture(colortex7, gl_FragCoord.xy*texelSize).a > 0.0 && length(feetPlayerPos) > clamp(far-16*4, 16, maxOverdrawDistance)*velocity && texture(depthtex1, gl_FragCoord.xy*texelSize).x >= 1.0;
		// bool WATER =  length(feetPlayerPos) > clamp(far-16*4, 17.5, maxOverdrawDistance) && texelFetch(depthtex1, ivec2(gl_FragCoord.xy), 0).x >= 1.0 || texelFetch(depthtex1, ivec2(gl_FragCoord.xy), 0).x < gl_FragCoord.z;
		// float depth = texelFetch(depthtex1, ivec2(gl_FragCoord.xy), 0).x;
		// bool WATER = (abs(depth - texelFetch(dhDepthTex0, ivec2(gl_FragCoord.xy), 0).x) > 0.23 && length(feetPlayerPos) > clamp(far-16*4, 16, maxOverdrawDistance)) || (length(feetPlayerPos) > clamp(far-16*4, 20, maxOverdrawDistance) && depth >= 1.0);// && texelFetch(depthtex1, ivec2(gl_FragCoord.xy), 0).x < 1.0;
		// bool WATER = texelFetch(dhDepthTex0, ivec2(gl_FragCoord.xy),0).x == texelFetch(depthtex1, ivec2(gl_FragCoord.xy), 0).x;

		if(WATER) {
			gl_FragData[0].a = 0.0;
			MATERIALS = 0.0;
		}
	#endif

	gl_FragData[1] = vec4(Albedo, MATERIALS);

	#if DEBUG_VIEW == debug_DH_WATER_BLENDING
		if(gl_FragCoord.x*texelSize.x < 0.47) gl_FragData[0] = vec4(0.0);
	#endif
	#if DEBUG_VIEW == debug_ALBEDO
		gl_FragData[0] = unalteredAlbedo * vec4(0.1,0.1,0.1,1.0);
	#endif
	#if DEBUG_VIEW == debug_NORMALS
		gl_FragData[0].rgb = worldSpaceNormal.xyz * 0.1;
		gl_FragData[0].a = 1;
	#endif
	#if DEBUG_VIEW == debug_INDIRECT
		gl_FragData[0].rgb = Indirect_lighting * 0.1;
	#endif
	#if DEBUG_VIEW == debug_DIRECT
		gl_FragData[0].rgb = Direct_lighting * 0.1;
	#endif
	// #if DEBUG_VIEW == debug_MATERIAL_SSS
	// 	Albedo.rgb = vec3(0.1);
	// 	if(SSSAMOUNT > 0.0) Albedo.rgb = vec3(0.0,SSSAMOUNT,0.0);
	// #endif
	#if DEBUG_VIEW == debug_MATERIAL_EMISSION
		Albedo.rgb = vec3(0.1);
		if(SpecularTex.b > 0.0) Albedo.rgb = vec3(0.0,SpecularTex.b,0.0);
		if(SpecularTex.b >= 1.0) Albedo.rgb = vec3(1.0,0.0,0.0);
	#endif
	#if DEBUG_VIEW == debug_LIGHTMAPS
		gl_FragData[0] = vec4(lmtexcoord.z*0.1,lmtexcoord.w*0.1,0.0,1.0);
	#endif

	// gl_FragData[3] = vec4(0.0,0.0,0.0, clamp(encodeVec2(lightmap.x, lightmap.y),0.0,1.0));
	gl_FragData[3] = vec4(0.0,0.0,clamp(lightmap.xy,0.0,1.0));

	#if defined ENTITIES && defined IS_IRIS
		if(NAMETAG > 0) {
			//  WHY DO THEY HAVE TO AHVE LIGHTING AAAAAAUGHAUHGUAHG
			#ifndef OVERWORLD_SHADER
				lightmap.y = 0.0;
			#endif
			
			vec3 nameTagLighting = Albedo.rgb * max(max(lightmap.y*lightmap.y*lightmap.y , lightmap.x*lightmap.x*lightmap.x), 0.025);
			
			// in vanilla they have a special blending mode/no blending, or something. i cannot change the buffer blend mode without changing the rest of the entities :/
			gl_FragData[0] = vec4(nameTagLighting.rgb * 0.1, UnchangedAlpha  * 0.75);
		}
	#endif
}
}