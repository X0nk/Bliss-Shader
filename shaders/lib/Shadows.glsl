// Emin's and Gri's combined ideas to stop peter panning and light leaking, also has little shadowacne so thats nice
// https://www.complementary.dev/reimagined
// https://github.com/gri573
void GriAndEminShadowFix(
	inout vec3 WorldPos,
	vec3 FlatNormal,
	float transition
){
	transition = 1.0-transition; 
	transition *= transition*transition*transition*transition*transition*transition;
	float zoomLevel = mix(0.0, 0.5, transition);

	if(zoomLevel > 0.001 && isEyeInWater != 1) WorldPos = WorldPos - (	fract(WorldPos+cameraPosition - WorldPos*0.0001)*zoomLevel - zoomLevel*0.5);
}

void applyShadowBias(inout vec3 projectedShadowPosition, in vec3 playerPos, in vec3 geoNormals){

	// Calculate the bias size according to the 1:1 ratio of one shadow texel to one full block
	float biasSize = (shadowDistance / shadowMapResolution*2.0) * 2.0;

	float biasDistanceFactor = length(projectedShadowPosition.xy);

	biasDistanceFactor = 1.0 + biasDistanceFactor * ((16.0*8.0) / shadowDistance) * 0.1;

	projectedShadowPosition += (mat3(shadowModelView) * geoNormals) * biasSize * 0.15 * biasDistanceFactor;
}

float shadowMapBounds(in vec3 playerPos, in vec3 lightDir){
	
	// make sure it sets the border to the render distance if the shadowmap is set higher.
	float range = min(shadowDistance,far);
	float fadeLength = 5.0;
	
	// project in one direction opposite the light, so that shadows can be cast into the infinite distance.
	vec3 newPos = playerPos + lightDir * max(-dot(playerPos, lightDir),0.0);
	
	float final = min(max(length(newPos.xz)-range,0)/fadeLength,1);

	final = final*final;
	final = 1.0-final;
	final = final*final;

	return final;
}