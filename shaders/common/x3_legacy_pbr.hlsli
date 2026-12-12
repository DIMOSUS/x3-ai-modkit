// x3_legacy_pbr.hlsli - how one original surface effect family's look turns into PBR, shared by the
// raster's lit surface (effects/surface.hlsl) and the ray hits' surface (x3_ray_surface.hlsli).
// Every race shader of the original has the same model (Phong highlight masked by the specular map, cube reflection
// masked by it and multiplied by the albedo); they differ in the diffuse weight, highlight exponent and strength,
// reflection strength, Fresnel and the reflection's blur (cube mip). The family is the material's shader id
// (surface.hlsli g_ShaderId, the GBuffer's).

#pragma once

static const uint C_X3_FIRST_LEGACY_SURFACE_SHADER = 1; // standard_lighting
static const uint C_X3_SHADER_WEATHERED = 10; // xt_standard_lighting_damage
static const uint C_X3_SHADER_ROCK = 12;	  // asteroid
static const uint C_X3_LAST_LEGACY_SURFACE_SHADER = C_X3_SHADER_ROCK;

bool x3IsLegacySurfaceShader(uint shaderId)
{
	return shaderId >= C_X3_FIRST_LEGACY_SURFACE_SHADER && shaderId <= C_X3_LAST_LEGACY_SURFACE_SHADER;
}

struct X3LegacyPbrLook
{
	float metallic;		   // the most bare metal a full specular mask gives: the original's reflection : diffuse ratio
	float paintGate;	   // 1: paint, saturated, dark and white albedo stay dielectric; 0: the specular mask alone decides
	float matteRoughness;  // roughness where the specular map is 0 ...
	float glossyRoughness; // ... and where it is 1: the reflection's blur and the highlight's width
	float glossBoost;	   // extra gloss on the brightest specular texels
};

X3LegacyPbrLook x3LegacyPbrLook(uint shaderId)
{
	// Argon (diffuse 0.4, exponent 5, highlight 3, reflection 1 without Fresnel, cube mip 3) is the reference look;
	// standard_lighting, xt and asteroid keep it too: their values are the material's and enter as data.
	X3LegacyPbrLook look = {0.80, 1.0, 0.72, 0.29, 0.075};
	switch (shaderId)
	{
	case 3: // boron: exponent 10, reflection Fresnel 0.2 -> 2.2 tinted cyan, cube mip 5, pearl tint: a coated dielectric
		look.metallic = 0.45; look.paintGate = 0.3; look.matteRoughness = 0.66; look.glossyRoughness = 0.34;
		look.glossBoost = 0.06;
		break;
	case 4: // khaak, xenon: diffuse 0.5, exponent 6, reflection 0.5, cube mip 4: half the mirror, blurred, hull-tinted
		look.metallic = 0.50; look.paintGate = 0.6; look.matteRoughness = 0.78; look.glossyRoughness = 0.38;
		look.glossBoost = 0.05;
		break;
	case 5: // paranid: exponent 10 at highlight 6, Fresnel 0.1 -> 1.1, cube mip 3, pearl tint: polished lacquer
		look.metallic = 0.40; look.paintGate = 0.5; look.matteRoughness = 0.56; look.glossyRoughness = 0.22;
		look.glossBoost = 0.08;
		break;
	case 6: // split: diffuse 0.5, exponent 10, reflection 1, cube mip 4: metal as argon, its reflection one mip blurrier
		look.metallic = 0.75; look.paintGate = 1.0; look.matteRoughness = 0.78; look.glossyRoughness = 0.36;
		look.glossBoost = 0.05;
		break;
	case 7: // teladi: diffuse 0.5, exponent 6, reflection 0.5, cube mip 3: half the mirror of argon
		look.metallic = 0.50; look.paintGate = 1.0; look.matteRoughness = 0.74; look.glossyRoughness = 0.32;
		look.glossBoost = 0.06;
		break;
	case 8: // terran: full diffuse 1 against reflection 1, exponent 5, cube mip 3: argon's gloss, the diffuse hull leads
		look.metallic = 0.45;
		break;
	}
	return look;
}

struct X3LegacySurfaceSample
{
	uint shaderId;
	float3 baseAlbedo;     // linear working-space colour before bare-metal brightening
	float3 authoredAlbedo; // diffuse texel in the asset's sRGB code values
	float decalCoverage;
	float specularMask;
	float specularStrength;
	float specularPower;
	float detailSpecular;
	float damage;
	float normalVariance;
	float bumpGradientSquared;
	bool environment;
	float reflectionStrength;
	bool colorMixing;
};

struct X3PbsSurface
{
	float3 albedo;
	float metallic;
	float roughness;
};

X3PbsSurface x3old2pbs(X3LegacySurfaceSample sample)
{
	const bool rock = sample.shaderId == C_X3_SHADER_ROCK;
	const X3LegacyPbrLook look = x3LegacyPbrLook(sample.shaderId);
	const float specular = saturate(sample.specularMask * sqrt(clamp(sample.specularStrength, 0, 2)));
	const float3 albedo = saturate(sample.authoredAlbedo);
	const float value = max(albedo.r, max(albedo.g, albedo.b));
	const float minChannel = min(albedo.r, min(albedo.g, albedo.b));
	const float chroma = value - minChannel;
	const float saturation = chroma / max(value, 0.1);
	// Judge the authored paint independently of cosmetic team tint and colour correction.
	const float paint = max(sample.decalCoverage, smoothstep(0.14, 0.38, saturation) * smoothstep(0.10, 0.25, value));
	// Strong specular alone is common on painted hulls. Require reflection and a plausible bare-metal colour.
	const float reflectivity = sample.environment ? smoothstep(0.0, 0.65, sample.reflectionStrength) : 0;
	const float exposed = smoothstep(0.04, 0.22, value) * (1 - smoothstep(0.72, 0.93, value));
	// The pearl tint is a coat over the hull: it takes 45% of the metal (boron, paranid, xt materials that mix colours).
	const float bareMetal = exposed * (1 - paint) * saturate(minChannel * 3.0f);
	const float coating = (1 - look.paintGate * (1 - bareMetal)) * (sample.colorMixing ? 0.55 : 1.0);
	const float metal = rock ? 0 : look.metallic * smoothstep(0.30, 0.80, specular) * reflectivity * coating;

	// The texture drives local gloss, including on painted surfaces. The exponent biases the whole material.
	const float phong = sqrt(sqrt(2.0 / (4 * max(sample.specularPower, 0) + 2)));
	const float gloss = max(smoothstep(0.04, 0.95, specular), 0.45 * smoothstep(0.30, 0.92, sample.detailSpecular));
	const float specularGlossBoost = look.glossBoost * smoothstep(0.60, 0.98, specular);
	const float cleanRoughness = lerp(look.matteRoughness, look.glossyRoughness, gloss) + 0.20 * (phong - 0.47)
		- specularGlossBoost;
	const float damage = sample.shaderId == C_X3_SHADER_WEATHERED ? sample.damage : 0;
	const float roughness = rock ? max(0.82, cleanRoughness) : lerp(cleanRoughness, 0.84, 0.45 * damage);
	const float variance = min(0.018, 0.035 * sample.normalVariance + 0.08 * sample.bumpGradientSquared);
	const float alpha = roughness * roughness;

	const float bareMetalBrighteningThreshold = 0.6;
	X3PbsSurface surface;
	surface.albedo = sample.baseAlbedo + saturate(metal - bareMetalBrighteningThreshold);
	surface.metallic = sqrt(metal);
	surface.roughness = sqrt(sqrt(saturate(alpha * alpha + variance)));
	return surface;
}
