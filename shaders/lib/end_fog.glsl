// Hash without Sine
// MIT License...
/* Copyright (c)2014 David Hoskins.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.*/
//----------------------------------------------------------------------------------------
		vec3 hash31(float p)
		{
		   vec3 p3 = fract(vec3(p) * vec3(.1031, .1030, .0973));
		   p3 += dot(p3, p3.yzx+33.33);
		   return fract((p3.xxy+p3.yzz)*p3.zyx); 
		}

		float hash11(float p)
		{
		    p = fract(p * .1031);
		    p *= p + 33.33;
		    p *= p + p;
		    return fract(p);
		}
	
//----------------------------------------------------------------------------------------

// Integer Hash - II
// - Inigo Quilez, Integer Hash - II, 2017
//   https://www.shadertoy.com/view/XlXcW4
//----------------------------------------------------------------------------------------

		uvec3 iqint2(uvec3 x)
		{
		    const uint k = 1103515245u;

		    x = ((x>>8U)^x.yzx)*k;
		    x = ((x>>8U)^x.yzx)*k;
		    x = ((x>>8U)^x.yzx)*k;

		    return x;
		}

		uvec3 hash(vec2 s)
		{	
		    uvec4 u = uvec4(s, uint(s.x) ^ uint(s.y), uint(s.x) + uint(s.y)); // Play with different values for 3rd and 4th params. Some hashes are okay with constants, most aren't.

		    return iqint2(u.xyz);
		}

//----------------------------------------------------------------------------------------

uniform vec4 randomPosXYZ;
uniform vec3 snapToGrid;

uniform vec3 endFlashPosition;
uniform vec3 endFlashPositionWorldSpace;
uniform vec3 endFlashPositionWorldSpaceSaved;

uniform float endFlashIntensity;
uniform float slowEndFlashIntensity;

// vec3 RandomPosition = hash31(frameTimeCounter);
float vortexBoundRange = 300.0;
#ifdef THE_ORB
	vec3 ManualLightPos = vec3(ORB_X, ORB_Y, ORB_Z);
#else
	vec3 ManualLightPos = vec3(0.0);
#endif

float DoEndFlashEffect(in vec3 lightningBoltPos){
	return randomPosXYZ.w * pow(min(max(length(lightningBoltPos.xyz)-5.0,0.0)/200.0,1.0),3.0);
}

vec3 LightSourcePosition(vec3 worldPos, vec3 cameraPos, float vortexBounds, out float lightningflash){

	// this is static so it can just sit in one place
	vec3 vortexPos = worldPos - vec3(0.0,200.0,0.0);

    vec3 lightningPos = worldPos - cameraPos - ManualLightPos;
    
	// snap-to coordinates in worldspace.
    lightningPos += snapToGrid;

	// make the position offset to random places (RNG.xyz from non-clearing buffer).
	vec3 lightningBoltPos = texelFetch(colortex4,ivec2(2,1),0).xyz * 2.0 - 1.0;
	lightningflash = DoEndFlashEffect(lightningBoltPos.xyz);
	lightningPos -= lightningBoltPos;
	

	#ifdef THE_ORB
    	vec3 orbpos = (worldPos - cameraPos - ManualLightPos) - lightningBoltPos;
    	orbpos += snapToGrid;

		return orbpos;
	#else
		return mix(lightningPos, vortexPos, vortexBounds);
	#endif
}

vec3 LightSourcePosition_VL(vec3 worldPos, vec3 cameraPos, vec3 lightningBoltPos, float vortexBounds){

	// this is static so it can just sit in one place
	vec3 vortexPos = worldPos - vec3(0.0,200.0,0.0);

    vec3 lightningPos = worldPos - cameraPos - ManualLightPos;
    
	// snap-to coordinates in worldspace.
    lightningPos += snapToGrid;
	lightningPos -= lightningBoltPos;
	
	#ifdef THE_ORB
    	vec3 orbpos = (worldPos - cameraPos - ManualLightPos) - lightningBoltPos;
    	orbpos += snapToGrid;

		return orbpos;
	#else
		return mix(lightningPos, vortexPos, vortexBounds);
	#endif
}

float densityAtPosFog(in vec3 pos){
	pos -= 0.5;
	pos /= 18.;
	pos.xz *= 0.5;

	vec3 p = floor(pos);
	vec3 f = fract(pos);

	f = (f*f) * (3.0 - 2.0*f);
	vec2 uv =  p.xz + f.xz + p.y * vec2(0.0,193.0);
	vec2 coord =  (uv) / 512.0;
	vec2 xy = texture(noisetex, coord).yx;
	return mix(xy.r,xy.g, f.y);
}

// Create a rising swirl centered around some origin.
void SwirlAroundOrigin(inout vec3 alteredOrigin, vec3 origin){

	float radiance = 2.39996 + alteredOrigin.y/1.5 + frameTimeCounter/50;
	mat2 rotationMatrix  = mat2(vec2(cos(radiance),  -sin(radiance)),  vec2(sin(radiance),  cos(radiance)));

    // make the swirl only happen within a radius
    float SwirlBounds = clamp(sqrt(length(vec3(origin.x, origin.y-100,origin.z)) / 200.0 - 1.0)  ,0.0,1.0);
    
    alteredOrigin.xz = mix(alteredOrigin.xz * rotationMatrix, alteredOrigin.xz, SwirlBounds);
}

// control where the fog volume should and should not be using a sphere.
void VolumeBounds(inout float Volume, vec3 Origin){

    vec3 Origin2 = (Origin - vec3(0,100,0));
	Origin2.y *= 0.8;
    float Center1 = length(Origin2);

    float Bounds = max(1.0 - Center1 / 75.0, 0.0) * 5.0;


    float radius = 150.0;
    float thickness = 50.0 * radius;
    float Torus =  (thickness - clamp( pow( length( vec2(length(Origin.xz) - radius, Origin2.y) ),2.0) - radius, 0.0, thickness) ) / thickness;
	
	Origin2.xz *= 0.5;
	Origin2.y -= 100;

	float orb = clamp((1.0 - length(Origin2) / 15.0) * 1.0,0.0,1.0);
    Volume = max(Volume - Bounds - Torus, 0);
	
}

// create the volume shape
float fogShape(in vec3 pos){

	float vortexBounds = clamp(vortexBoundRange - length(pos), 0.0,1.0);
	vec3 samplePos = pos*vec3(1.0,1.0/48.0,1.0);
	float fogYstart = -60;

	// this is below down where you fall to your death.
	float voidZone = max(exp2(-1.0 * sqrt(max(pos.y - -60,0.0))) ,0.0) ;

	// swirly swirly :DDDDDDDDDDD
    SwirlAroundOrigin(samplePos, pos);
	
	float noise = densityAtPosFog(samplePos * 12.0);
    float erosion = 1.0-densityAtPosFog((samplePos - frameTimeCounter/20) * (124 + (1-noise)*7));
    

	float clumpyFog = max(exp(noise * -mix(10,4,vortexBounds))*mix(2,1,vortexBounds) - erosion*0.3, 0.0);
    
	// apply limts
    VolumeBounds(clumpyFog, pos);


	return clumpyFog + voidZone;
}

float endFogPhase(vec3 LightPos){

    // float mie = exp(length(LightPos) / -150);
    // mie *= mie;
    // mie *= mie;
    // mie *= 100;

    // float mie = 1.0 - clamp(1.0 - length(LightPos) / 100.0,0.0,1.0);
    float mie = exp(length(LightPos) / -50.0);

    return (mie*10.0)*(mie*10.0);
}


vec3 LightSourceColors(float vortexBounds, float lightningflash){

    // vec3 vortexColor = vec3(0.7,0.88,1.0); 
    // vec3 lightningColor = vec3(ORB_R,ORB_G,ORB_B);

    vec3 vortexColor = vec3(VORTEX_LIGHT_COL_R,VORTEX_LIGHT_COL_G,VORTEX_LIGHT_COL_B);
    vec3 lightningColor = vec3(END_LIGHTNING_COL_R,END_LIGHTNING_COL_G,END_LIGHTNING_COL_B) * lightningflash;

	#ifdef THE_ORB
		return vec3(ORB_R, ORB_G, ORB_B) * ORB_ColMult;
	#else
		return mix(lightningColor, vortexColor, vortexBounds);
	#endif
}

vec3 LightSourceLighting(vec3 startPos, vec3 lightPos, float noise, float density, vec3 lightColor, float vortexBound){

    float phase = endFogPhase(lightPos);
	float shadow = 0.0;

	for (int j = 0; j < 3; j++){
		vec3 shadowSamplePos = startPos - lightPos * (0.05 + j * (0.25 + 0*0.15));
		shadow += fogShape(shadowSamplePos);
	}


    vec3 finalLighting = lightColor * phase * exp(-7.0 * shadow) ;
	finalLighting += lightColor * phase*phase * (1.0 - exp( -shadow * vec3(0.6,2.0,2))) * (1.0 - exp(-density*density));

	return finalLighting;
}
//Mie phase function
float phaseEND(float x, float g){
    float gg = g * g;
    return (gg * -0.25 + 0.25) * pow(-2.0 * (g * x) + (gg + 1.0), -1.5) / 3.14;
}

float luma2(vec3 color) {
	return dot(color,vec3(0.21, 0.72, 0.07));
}

vec4 GetVolumetricFog(
	vec3 viewPosition,
	float dither,
	float dither2
){
	#ifndef TOGGLE_VL_FOG
		return vec4(0.0,0.0,0.0,1.0);
	#endif

	/// -------------  RAYMARCHING STUFF ------------- \\\

	vec3 wpos = mat3(gbufferModelViewInverse) * viewPosition + gbufferModelViewInverse[3].xyz;
	vec3 dVWorld = (wpos-gbufferModelViewInverse[3].xyz);
	vec3 progressW = vec3(0.0);

	float maxLength = min(length(dVWorld),384.0)/length(dVWorld);
	
	dVWorld *= maxLength;

	float dL = length(dVWorld);
	float expFactor = 11.0;
	
	/// -------------  COLOR/LIGHTING STUFF ------------- \\\

	int SAMPLECOUNT = 16;

	vec3 color = vec3(0.0);
	float absorbance = 1.0;

	float CenterdotV = dot(normalize(vec3(0,100,0)-cameraPosition), normalize(wpos + cameraPosition));

	float skyPhase = (0.5 + pow(clamp(normalize(wpos).y*0.5+0.5,0.0,1.0),4.0)*5.0) * 0.1;

	vec3 hazeColor = vec3(0.3,0.6,1.0) *0.5;
	
	// float lightningflash = texelFetch(colortex4,ivec2(1,1),0).x/150.0;
	// make the position offset to random places (RNG.xyz from non-clearing buffer).
	vec3 lightningBoltPos = texelFetch(colortex4,ivec2(2,1),0).xyz * 2.0 - 1.0;
	float lightningflash = DoEndFlashEffect(lightningBoltPos.xyz);

    
	float newFlash = dot(normalize(wpos),normalize(endFlashPositionWorldSpace));
	newFlash = clamp(mix(newFlash-1.0, newFlash*0.5+0.5, 1.0-pow(1.0-endFlashIntensity,3)),0.0,1.0);
	newFlash = exp(-8.0*(1.0-newFlash));
	// vec3 newFlashCol = mix(vec3(1.0,0.0,0.5), vec3(0.8,0.8,1.0) *2.0, newFlash*clamp(lightningflash*2.0+0.5,0,1)) * newFlash;
	vec3 newFlashCol = vec3(0.5,0.0,1.0) * newFlash*0.5;
	// hazeColor += newFlashCol * (1.0+lightningflash);

	
	float afterGlow = dot(normalize(wpos),normalize(endFlashPositionWorldSpaceSaved));
	// afterGlow = clamp(mix(afterGlow*0.5+0.5, afterGlow-1.0, endFlashIntensity),0.0,1.0);
	// afterGlow = pow(1-pow(1-afterGlow,1),2);
	// afterGlow = exp(-5.0*(1.0-afterGlow));
	
	afterGlow = (0.5 + pow(clamp(afterGlow*0.5+0.5,0.0,1.0),4.0)*5.0) * 0.1;
	vec3 afterGlowCol = vec3(0.0,0.3,0.8) * 0.2 * afterGlow * slowEndFlashIntensity;
	// hazeColor += afterGlowCol;


	// hazeColor = hazeColor + (hazeColor-luma2(hazeColor));

	// hazeColor = hazeColor;

	
	for (int i = 0; i < SAMPLECOUNT; i++) {
		float d = (pow(expFactor, float(i+dither)/float(SAMPLECOUNT))/expFactor - 1.0/expFactor)/(1-1.0/expFactor);
		float dd = pow(expFactor, float(i+dither)/float(SAMPLECOUNT)) * log(expFactor) / float(SAMPLECOUNT)/(expFactor-1.0);

		vec3 progressW = gbufferModelViewInverse[3].xyz+cameraPosition + d*dVWorld;
		

		//------ END STORM EFFECT

			// determine where the vortex area ends and chaotic lightning area begins.
			#ifdef END_LIGHTNING
				float vortexBounds = clamp(vortexBoundRange - length(progressW), 0.0,1.0);
			#else
				float vortexBounds = 1.0;
			#endif

        	vec3 lightPosition = LightSourcePosition_VL(progressW, cameraPosition, lightningBoltPos, vortexBounds);
			vec3 lightColors = LightSourceColors(vortexBounds, lightningflash);

			float volumeDensity = fogShape(progressW);
			
			float clearArea =  1.0-min(max(1.0 - length(progressW - cameraPosition) / 100,0.0),1.0);
			float stormDensity = min(volumeDensity, clearArea*clearArea * END_STORM_DENSTIY);
			
			#ifdef THE_ORB
				stormDensity += min(50.0*max(1.0 - length(lightPosition)/10,0.0),1.0);
			#endif
			
			float volumeCoeff = exp(-stormDensity*dd*dL);

			vec3 lightsources = LightSourceLighting(progressW, lightPosition, dither, volumeDensity, lightColors, vortexBounds);
			vec3 indirect = vec3(0.5,0.5,1.0) * 0.05 * (exp((volumeDensity*volumeDensity) * -50) * 0.9 + 0.1) * 0.1;
			
			vec3 stormLighting = indirect + lightsources;
			
			color += (stormLighting - stormLighting*volumeCoeff) * absorbance;
        	absorbance *= volumeCoeff;

		//------ HAZE EFFECT
			// dont make haze contrube to absorbance.
			float hazeDensity = 0.001 * END_HAZE_DENSTIY;
			// vec3 hazeLighting = vec3(0.3,0.6,1.0) * skyPhase * 0.5;
			vec3 hazeLighting = hazeColor * skyPhase * 0.5;
			// vec3 hazeLighting = hazeColor;
			color += (hazeLighting - hazeLighting*exp(-hazeDensity*dd*dL)) * absorbance;


		// #if defined FLASHLIGHT && defined FLASHLIGHT_FOG_ILLUMINATION
		// 	vec3 shiftedViewPos = mat3(gbufferModelView)*(progressW-cameraPosition) + vec3(-0.25, 0.2, 0.0);
		// 	vec3 shiftedPlayerPos = mat3(gbufferModelViewInverse) * shiftedViewPos;
		// 	vec2 scaledViewPos = shiftedViewPos.xy / max(-shiftedViewPos.z - 0.5, 1e-7);
		// 	float linearDistance = length(shiftedPlayerPos);
		// 	float shiftedLinearDistance = length(scaledViewPos);

		// 	float lightFalloff = 1.0 - clamp(1.0-linearDistance/FLASHLIGHT_RANGE, -0.999,1.0);
		// 	lightFalloff = max(exp(-30.0 * lightFalloff),0.0);
		// 	float projectedCircle = clamp(1.0 - shiftedLinearDistance*FLASHLIGHT_SIZE,0.0,1.0);

		// 	vec3 flashlightGlow = vec3(FLASHLIGHT_R,FLASHLIGHT_G,FLASHLIGHT_B) * lightFalloff * projectedCircle * 0.5;

		// 	color += (flashlightGlow - flashlightGlow * exp(-max(stormDensity,0.005)*dd*dL)) * absorbance;
		// #endif
	}

	color += (newFlashCol * (1.0+lightningflash) + afterGlowCol)  * min(max(length(viewPosition)-far*4,0)*100000.0,1) * absorbance;

	return vec4(color, absorbance);
}

float GetEndFogShadow(vec3 WorldPos, vec3 LightPos){
    float Shadow = 0.0;

	for (int i=0; i < 3; i++){

	    // vec3 shadowSamplePos = WorldPos - LightPos * (pow(i,0.75)*0.25); 
	    vec3 shadowSamplePos = WorldPos - LightPos * (0.01 + pow(i,0.75)*0.25); 
	    Shadow += fogShape(shadowSamplePos)*END_STORM_DENSTIY;
    }

	return clamp(exp2(Shadow * -10.0),0.0,1.0);
}