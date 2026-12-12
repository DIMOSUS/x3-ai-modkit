#pragma once

// surface.hlsli - the one lit surface material of X3 (ships, stations, asteroids, glass), shared by
// surface.hlsl (opaque and alpha-tested) and surface_transparent.hlsl (blended). It replaces the 25 surface effects of
// the original (argon, khaak, split, teladi, terran, standard_lighting, boron, paranid, xt_standard_lighting,
// xt_terraformer, xt_standard_lighting_damage, asteroid, glass and their *2s twins): every difference between them is a
// value or a feature switch of the material record, chosen per original effect and technique by the remap table
// effects/surface.remap. The converted originals (effects/<name>.hlsl) stay the equivalence-proven reference.
//
// The model, per pixel (all of it is the originals' maths; what changed is listed in bugs.md, "Шейдеры surface"):
//
//   albedo   = diffuse map [lerp with the detail map: asteroid] [QualityTint] [colour matrix] [decal from the occlusion map]
//   light    = (N.L0 * sun0 + N.L1 * sun1 * g_Sun1Weight) * g_DiffuseStrength
//            + (Phong0 * sun0 + Phong1 * sun1 * g_Sun1Weight) * (highlight mask * g_SpecularStrength)
//            + point lights and emissive (per vertex)
//   lit      = albedo [mixed with the pearl tint: boron, paranid, xt] * light
//            + cube map(R) * specular map * Fresnel * g_ReflectionStrength * g_EnvTint [* albedo]
//   colour   = lit [* occlusion alpha ^ g_OcclusionStrength] [+ light map] [+ occlusion rgb: terraformer]
//   alpha    = [light map alpha by g_Glow, else] diffuse alpha, times fog and the instance's alpha
//
// The original techniques DEFAULT / BUMPMAP / BUMPMAP_LOW are flags of the same record (one technique here): a flag is
// a real branch on a material value, uniform over the draw, so the texture reads inside it are skipped where it is off.
// The derivatives of both UV sets are taken once, before any branch; inside branches the 2D maps are read with
// SampleGrad and the cube map with SampleLevel (its mip is fixed, MipFilter NONE + MaxMipLevel of the originals), so
// nothing in the pixel shader needs implicit derivatives.

// ---------------------------------------------------------------------------------------------------------------------
// Parameters

#if !X3_EFFECT
#include "x3.hlsli" // the prelude the effect compiler puts in front
#else
#line 27
#endif
#include "../common/x3_gbuffer.hlsli"
#if !X3_EFFECT
cbuffer X3_material_1 // the editor's view of the block
#else
#line 28
material
#line 28
#endif
{
	// two-sidedness is data: the pass culls back faces when it is true (BackFaceCull below); the *2s originals and the
	// materials the game marks two-sided set it false. The pixel shader always lights the side it sees.
	bool g_OneSided = true;

	// the textures. One the material does not set is the game's built-in default, the one material.cpp
	// (bindMaterialTextures, bindEnvironmentMap) binds for the originals - the same file, so the same texels:
	//   NONE_GRAY (0.52, 0.51, 0.52, 1), NONE_WHITE (1, 1, 1, 1), NONE_BLACK (0, 0, 0, 0), NONE_OCCL_DECAL (0,0,0,1),
	//   NONE_ENVI a black cube, NONE_NORMAL (0.52, 0.51, 0.52, 0.5): flat read as .wy (BUMPMAP); read as rgb
	//   (BUMPMAP_LOW) it is the original's tilted (0.03, 0.02, 0.03), kept (bugs.md). NONE_NORMAL_LOW (the flat rgb
	//   one) is bound only by the ps_1_x renderer (hiResNormals 0, display.cpp); shader/3_0 binds NONE_NORMAL for every
	//   technique: one slot, one default.
#if !X3_EFFECT
	Texture2D	t_Diffuse : DIFFUSE;
#else
#line 41
	Texture2D	t_Diffuse : DIFFUSE = NONE_GRAY;		  // rgb albedo, a opacity
#line 41
#endif
#if !X3_EFFECT
	Texture2D	t_Specular : SPECULAR;
#else
#line 42
	Texture2D	t_Specular : SPECULAR = NONE_WHITE;		  // r: highlight and reflection mask
#line 42
#endif
#if !X3_EFFECT
	Texture2D	t_Normal : NORMAL;
#else
#line 43
	Texture2D	t_Normal : NORMAL = NONE_NORMAL;		  // tangent-space normal: x in a, y in g (z rebuilt), or rgb
#line 43
#endif
#if !X3_EFFECT
	Texture2D	t_Detail;
#else
#line 44
	Texture2D	t_Detail = NONE_BLACK;					  // xt: tiled normal xy + highlight mask a; asteroid: albedo
#line 44
#endif
#if !X3_EFFECT
	Texture2D	t_Occlusion : OCCLUSION;
#else
#line 45
	Texture2D	t_Occlusion : OCCLUSION = NONE_OCCL_DECAL; // 2nd UV: a occlusion, rgb decal; damage: r, b the mask
#line 45
#endif
#if !X3_EFFECT
	Texture2D	t_LightMap;
#else
#line 46
	Texture2D	t_LightMap = NONE_BLACK;				  // RGB emission, alpha for the legacy forward output
#line 46
#endif
#if !X3_EFFECT
	TextureCube t_Environment : ENVIRONMENT;
#else
#line 47
	TextureCube t_Environment : ENVIRONMENT = NONE_ENVI;  // the reflection cube map
#line 47
#endif

	// native filter and address modes of the 2D textures (read by name by the shared SS_Material)
	int t_FilterTypeDiffuse = 1;
	int t_MinFilterTypeDiffuse = 1;
	int t_SamplerAddressMode = 0;
	int t_SamplerMaxAnisotropy = 4;

	// the features (see the pixel shader for what each one switches)
	uint g_ShaderId = 1;              // original effect family, for the deferred lighting resolve
	bool g_NormalMap = false;		   // the normal map (the originals' BUMPMAP and BUMPMAP_LOW techniques)
	bool g_NormalMapRGB = false;	   // ... read as a plain rgb vector, z not rebuilt (BUMPMAP_LOW)
	bool g_DetailNormal = false;	   // ... plus the tiled detail normal; its alpha joins the highlight mask (xt BUMP)
	bool g_DamageNormal = false;	   // ... faded and scaled by the damage mask in the occlusion map (xt damage BUMP)
	bool g_DetailAlbedo = false;	   // the detail map blended over the albedo (asteroid)
	bool g_Occlusion = false;		   // the occlusion map at the second UV (xt)
	bool g_OcclusionEmissive = false;  // its rgb added as emission (xt_terraformer)
	bool g_Decal = false;			   // its rgb laid over the albedo as an overlay decal (xt; needs g_Occlusion)
	bool g_DecalMultiply = false;	   // ... multiplied instead of the overlay (xt damage BUMP)
	bool g_QualityTint = true;		   // the FL quality colour overlay of the albedo
	bool g_ColorMatrix = true;		   // brightness/contrast, saturation, hue of the albedo
	bool g_ColorMixing = false;		   // the pearl tint (boron, paranid, xt's g_bColor_Mixing)
	bool g_Environment = true;		   // the cube map reflection (all but asteroid)
	bool g_EnvironmentIsLinear = false; // set by the renderer for a baked HDR cube
	bool g_DiffuseIsLinear = false; // the sRGB SRV decodes RGB before filtering
	bool g_EnvNoAlbedo = false;		   // ... not multiplied by the albedo (glass)
	bool g_LightMap = true;			   // the light map and its glow alpha (all but asteroid and glass)
	bool g_ViewPerVertexUnit = false;  // the view vector normalised per vertex, then interpolated (as the VS of boron,
									   // paranid, glass, xt BUMPMAP/BUMPMAP_LOW); off: interpolated raw (exact)

	// lighting
	float4 g_Emissive : EMISSIVE;	   // rgb added to the vertex light
	float  g_DiffuseStrength = 1;	   // the suns' diffuse light
	float  g_SpecularPower = 10;	   // Phong exponent
	float  g_SpecularStrength = 1;	   // the suns' highlight, times the highlight mask
	float  g_Sun1Weight = 1;		   // the second sun (paranid: 0, it lights by one sun)

	// reflection: cube(R) * spec * F * strength * tint (* albedo), F = lerp(min, max, (1 - |N.V|) ^ exponent)
	float  g_ReflectionStrength = 1;
	float  g_CubeLod = 0;			   // the cube map's mip, truncated to a whole level like D3D9's MaxMipLevel DWORD
	float3 g_EnvTint = {1, 1, 1};
	float  g_FresnelMin = 1;		   // min = max: no Fresnel (argon family, standard_lighting)
	float  g_FresnelMax = 1;
	float  g_FresnelExponent = 2;

	// normal and detail maps
	float g_NormalStrength = 1;		   // scales the normal map's xy (xt; 1 elsewhere)
	float g_DetailTiling = 1;		   // detail UV = UV * tiling
	float g_DetailNormalStrength = 1;  // scales the detail normal's xy

	// occlusion, light map
	float g_OcclusionStrength = 1;	   // lit *= occlusion ^ strength

	// colour matrix inputs of the material: the renderer's, for g_ColorTransform below (the shader does not read them,
	// so they are not in the record; the remap feeds them like any other parameter)
	float g_Brightness = 1;
	float g_Contrast = 1;

	// pearl tint: albedo * lerp(1, tint, weight); tint = |R'| per axis colours + highlight (N.V ^ power) + lines
	// ((1 - |V.R|) ^ power). The defaults are xt_standard_lighting's.
	float3 g_MixColorX = {0.31, 0.3, 0.07};
	float3 g_MixColorY = {0.3, 0.28, 0.09};
	float3 g_MixColorZ = {0.1, 0.28, 0.3};
	float3 g_MixHighlightColor = {0.6, 0.1, 0.1};
	float  g_MixHighlightPower = 12;
	float3 g_MixLinesColor = {0.34, 0.29, 0};
	float  g_MixLinesPower = 9;
	float  g_MixWeight = 0.5;
	float  g_EnvironmentLodScale = 1;   // maps the material's roughness to the sector cube's mip count
}

#if !X3_EFFECT
cbuffer X3_instance_1 // the editor's view of the block
#else
#line 114
instance
#line 114
#endif
{
	// the game's per-draw values (src/render render_material.cpp fillPartRecords), the defaults its own
	float	 g_AlphaValue : ALPHA = 1;							// the node's transparency
	float3x2 g_TexMatrix : TEXMATRIX = {1, 0, 0, 1, 0, 0};		// the UV transform of the first UV set
	float4	 g_QualityColor : QUALITYCOLOR = {0.5, 0.5, 0.5, 1}; // FL quality colour; 0.5 grey: the albedo unchanged
	// what the game sets per node and draw, not per material (src/material/material.cpp): instance data, so a
	// material record stays the same frame after frame and across the LODs
	float g_DetailAlbedoWeight = 0; // asteroid: albedo = lerp(diffuse, detail, weight) - the detail fade by distance
	float g_Glow = 0; // legacy forward alpha interpolation, set per draw pass
	// a node of LOD > 0: the occlusion map reads as its default NONE_OCCL_DECAL (0, 0, 0, 1) - material.cpp binds that
	// one instead of the map on every node with lodIndex != 0
	bool g_OcclusionOff = false;
	// The colour matrix of the originals' ColorMatrix(), computed by the renderer (the originals: the preshader):
	// albedo' = mul(float4(albedo, 1), g_ColorTransform). Rows 0-2 = bc * S * H, row 3 = (off, off, off), where
	//   bc = g_Brightness * g_Contrast, off = 0.5 - 0.5 * g_Contrast           (the material's: the remap feeds them)
	//   S[i][j] = (1 - s) * w[i] + (i == j ? s : 0), w = (0.3086, 0.6094, 0.082)  (s: the node's saturation)
	//   H = {c + t, t - q, t + q;  t + q, c + t, t - q;  t - q, t + q, c + t}
	//   c = cos(a), t = (1 - c) / 3, q = sin(a) / sqrt(3), a = radians(hue)      (hue: the node's, in degrees)
	// The defaults (1, 1, 1, 0) give the identity. Read only where g_ColorMatrix is on.
	float4x3 g_ColorTransform = {1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0};
}

// ---------------------------------------------------------------------------------------------------------------------
// Vertex shader: what every original computed per vertex (point lights, emissive, fog), the rest is handed on

struct SurfaceVertex
{
	float3 position : POSITION;
	float4 uv : TEXCOORD0; // xy: the UV set, zw: the second UV set (the occlusion and decal map)
	float3 normal : NORMAL;
	float3 tangent : TANGENT;	// 0 in meshes without them: read only under g_NormalMap
	float3 binormal : BINORMAL;
};

// The superset of what the originals interpolated, minus what is now derived per pixel: the reflection vector, |R|
// and the Fresnel and highlight terms (boron, paranid, glass and xt passed them per vertex) come from View and Normal
// in the pixel shader, from the normal of the side being drawn. 20 floats.
struct SurfaceInterpolants
{
	float4 position : SV_Position;
	float4 color : COLOR0;		  // rgb: point lights + emissive; a: fog * the instance's alpha
	float4 uv : TEXCOORD0;		  // xy: g_TexMatrix * UV; zw: the raw second UV (no UV matrix, as in xt)
	float3 view : TEXCOORD1;	  // camera - world position (normalised under g_ViewPerVertexUnit)
	float3 normal : TEXCOORD2;	  // world normal of the front side
	float3 tangent : TEXCOORD3;
	float3 binormal : TEXCOORD4;
};

// Sum of the instance's point lights (up to 8): N.L times 1 / (c + l*d + q*d*d), each factor saturated.
float3 PointLights(float3 worldPos, float3 n)
{
	float3 light = 0;
	const uint count = x3InstanceLightCount();
	for (uint k = 0; k < count; k++)
	{
		const X3Light l = x3InstanceLight(k);
		float3		  toLight = l.position - worldPos;
		const float	  d2 = dot(toLight, toLight);
		const float	  inv = rsqrt(d2);
		toLight *= inv;
		const float att = saturate(1 / dot(l.atten.xyz, float3(1, d2 * inv, d2)));
		light += saturate(dot(n, toLight)) * x3LegacyColorForDraw(l.color) * att;
	}
	return light;
}

SurfaceInterpolants VS_Surface(SurfaceVertex v)
{
	SurfaceInterpolants o;
	const float3 worldPos = x3WorldPosition(v.position);
	const float3 n = x3WorldNormal(v.normal);
	const float3 view = x3CameraPosition() - worldPos;
	o.position = x3ClipPosition(v.position);
	o.color.rgb = PointLights(worldPos, n);
	o.color.a = g_AlphaValue;
	[branch] if (g_EnableFog)
		o.color.a *= saturate(g_FogClip.x - g_FogClip.y * length(view));
	o.uv.xy = mul(float3(v.uv.xy, 1), g_TexMatrix);
	o.uv.zw = v.uv.zw;
	o.view = view;
	[branch] if (g_ViewPerVertexUnit)
		o.view = normalize(view); // as those originals: the interpolated direction drifts from the exact one by up to
								  // ~0.8 deg on a triangle of edge 1 seen from 3 (README "surface")
	o.normal = n;
	o.tangent = x3WorldTangent(v.tangent);
	o.binormal = x3WorldTangent(v.binormal);
	return o;
}

// ---------------------------------------------------------------------------------------------------------------------
// Pixel shader

// Phong highlight of one directional light (towards the light), faded in over N.L in 0..1/3.
float Highlight(float3 toLight, float3 n, float3 v, float nDotL)
{
	return pow(saturate(dot(reflect(-toLight, n), v)), g_SpecularPower) * saturate(nDotL * 3);
}

// FL quality colour: dark texels (Rec.601 luminance below 0.45) multiplied by 2q, bright ones screened by q, a soft step
// of width 0.1 between them; q = 0.5 leaves the colour unchanged.
float3 QualityTint(float3 c)
{
	const float3 q = g_QualityColor.rgb;
	const float	 t = saturate((dot(c, float3(0.299, 0.587, 0.114)) - 0.45) * 10);
	return lerp(2 * c * q, 1 - 2 * (1 - q) * (1 - c), t);
}

// xt's overlay decal: dark albedo (luminance below 0.45) multiplied by 2*decal, bright screened, a soft step between;
// laid over by the decal's brightness (sum of rgb, times 2, saturated).
float3 DecalOverlay(float3 c, float3 decal)
{
	const float	 t = saturate((dot(c, float3(0.299, 0.587, 0.114)) - 0.45) * 10);
	return lerp(2 * c * decal, 1 - 2 * (1 - decal) * (1 - c), t);
}

struct SurfaceSample
{
	float3 albedo;
	float3 authoredAlbedo;
	float3 geometricNormal;
	float3 normal;
	float specular;
	float highlightMask;
	float detailSpecular;
	float normalVariance;
	float decalCoverage;
	float damage;
	float ao;
	float3 emission;
	float alpha;
};

SurfaceSample SampleSurface(float4 texcoord, float3 normal, float3 tangent, float3 binormal, bool frontFace,
							bool deferred)
{
	// derivatives of both UV sets, once, in uniform control flow: every 2D read below is a SampleGrad with them
	const float2 uv = texcoord.xy, uv2 = texcoord.zw;
	const float2 uvDx = ddx(uv), uvDy = ddy(uv);
	const float2 uv2Dx = ddx(uv2), uv2Dy = ddy(uv2);
	const float2 detailUv = uv * g_DetailTiling;

	// the side being drawn: its geometric normal (interpolated, flipped on a back face) and the view direction
	const float	 side = frontFace ? 1 : -1;
	const float3 ng = normalize(normal) * side;

	// occlusion (a), decal (rgb), damage mask (r: detail fade, b: normal scale). Not read: NONE_OCCL_DECAL's texel
	// (0, 0, 0, 1), the map's default - what the originals see on a node of LOD > 0 (g_OcclusionOff)
	float4 occl = float4(0, 0, 0, 1);
	[branch] if (g_Occlusion && !g_OcclusionOff)
		occl = t_Occlusion.SampleGrad(SS_Material, uv2, uv2Dx, uv2Dy);

	float4 detail = 0;
	[branch] if (g_DetailNormal || g_DetailAlbedo)
		detail = t_Detail.SampleGrad(SS_Material, detailUv, uvDx * g_DetailTiling, uvDy * g_DetailTiling);

	// the shading normal: the geometric one, or the normal map (+ detail normal) in the interpolated tangent frame
	float3 n = ng;
	float normalVariance = 0;
	[branch] if (g_NormalMap)
	{
		const float4 map = t_Normal.SampleGrad(SS_Material, uv, uvDx, uvDy);
		float2		 detailXy = 0;
		[branch] if (g_DetailNormal)
		{
			detailXy = (detail.xy * 2 - 1) * g_DetailNormalStrength;
			[branch] if (g_DamageNormal)
				detailXy *= max(1 - 2 * occl.x, 0); // damaged areas lose the detail
		}
		float2 xy;
		float  z;
		[branch] if (g_NormalMapRGB)
		{
			const float3 rgb = map.xyz * 2 - 1;
			xy = rgb.xy * g_NormalStrength + detailXy;
			z = rgb.z;
			// Filtering an RGB normal map shortens the mean normal. DXT5nm reconstructs Z and loses this signal.
			normalVariance = saturate(1 - dot(rgb, rgb));
		}
		else
		{
			xy = (map.wy * 2 - 1) * g_NormalStrength + detailXy;
			z = sqrt(abs(1 - dot(xy, xy))); // abs: D3D9's rsq(|x|), no NaN where |xy| > 1
		}
		// (a vertex without a tangent frame: T = B = 0, n = normalize(z * N) as the originals; a bent vector of length
		// 0 - z = 0 there, or a degenerate frame - keeps the geometric normal instead of NaN: the RGBA16F scene does
		// not clamp NaN as the originals' 8-bit target did, and bloom would spread it)
		const float3 bent = xy.y * tangent + xy.x * binormal + z * normal;
		n = dot(bent, bent) > 0 ? normalize(bent) * side : ng;
		[branch] if (g_DamageNormal)
			n *= occl.z; // kept: the damage mask shortens the normal (darker light, bent reflection)
	}

	// albedo
	const bool displayReferred = !deferred && x3DisplayReferred();
	const float4 diffuse = t_Diffuse.SampleGrad(SS_Material, uv, uvDx, uvDy);
	const float3 authoredAlbedo = g_DiffuseIsLinear ? x3EncodeSrgb(diffuse.rgb) : diffuse.rgb;
	float3 baseColor = authoredAlbedo;
	// These authored colour adjustments were defined on sRGB code values.
	[branch] if (g_QualityTint)
		baseColor = QualityTint(baseColor);
	[branch] if (g_ColorMatrix)
		baseColor = mul(float4(baseColor, 1), g_ColorTransform);
	float3 albedo = g_DiffuseIsLinear && !g_QualityTint && !g_ColorMatrix
		? x3Rec709ToWorking(diffuse.rgb) : x3LegacyColorForDraw(baseColor, displayReferred);
	[branch] if (g_DetailAlbedo)
		albedo = lerp(albedo, x3LegacyColorForDraw(detail.rgb, displayReferred), g_DetailAlbedoWeight);
	const float decalCoverage = g_Decal && !g_DecalMultiply ? saturate(dot(occl.rgb, 1) * 2) : 0;
	[branch] if (g_Decal)
		albedo = g_DecalMultiply ? albedo * occl.rgb
			: lerp(albedo, x3LegacyColorForDraw(DecalOverlay(baseColor, occl.rgb), displayReferred), decalCoverage);

	SurfaceSample sample;
    sample.albedo = albedo;
	sample.authoredAlbedo = authoredAlbedo;
	sample.geometricNormal = ng;
	sample.normal = n;
	sample.specular = t_Specular.SampleGrad(SS_Material, uv, uvDx, uvDy).x;
	sample.highlightMask = g_DetailNormal ? max(detail.a, sample.specular) : sample.specular;
	sample.detailSpecular = g_DetailNormal ? detail.a : 0;
	sample.normalVariance = normalVariance;
	sample.decalCoverage = decalCoverage;
	sample.damage = saturate(2 * occl.x);
	sample.ao = g_Occlusion ? pow(occl.a, g_OcclusionStrength) : 1;
	sample.emission = 0;
	sample.alpha = diffuse.a;
	[branch] if (g_LightMap)
	{
		const float4 lightMap = t_LightMap.SampleGrad(SS_Material, uv, uvDx, uvDy);
		sample.emission = x3LegacyColorForDraw(lightMap.rgb, displayReferred);
		if (!deferred)
			sample.alpha = lerp(diffuse.a, lightMap.a, g_Glow);
	}
	[branch] if (g_OcclusionEmissive)
		sample.emission += x3LegacyColorForDraw(occl.rgb, displayReferred);
	return sample;
}

float4 PS_Surface(SurfaceInterpolants i, bool frontFace : SV_IsFrontFace)
{
	const SurfaceSample sample = SampleSurface(i.uv, i.normal, i.tangent, i.binormal, frontFace, false);
	const float3 albedo = sample.albedo, n = sample.normal, ng = sample.geometricNormal;
	const float3 v = normalize(i.view);
	const float nv = abs(dot(ng, v));
	const float3 r = reflect(-v, n);
	const float spec = sample.specular, highlightMask = sample.highlightMask;
	const bool displayReferred = x3DisplayReferred();
	const float3 sun0 = x3LegacySunColor(g_SunColor0, displayReferred);
	const float3 sun1 = x3LegacySunColor(g_SunColor1, displayReferred) * g_Sun1Weight;
	const float	 nDotL0 = saturate(dot(n, g_SunDirection0)), nDotL1 = saturate(dot(n, g_SunDirection1));
	const float3 diffuseLight = nDotL0 * sun0 + nDotL1 * sun1;
	const float3 specularLight = Highlight(g_SunDirection0, n, v, nDotL0) * sun0 + Highlight(g_SunDirection1, n, v, nDotL1) * sun1;
	const float3 light = diffuseLight * g_DiffuseStrength + specularLight * (highlightMask * g_SpecularStrength) + i.color.rgb;

	// the pearl tint: axis colours by |R| of the geometric normal, a highlight towards the viewer, lines at grazing R
	float3 surface = albedo;
	[branch] if (g_ColorMixing)
	{
		const float3 axes = abs(reflect(-v, ng));
		const float3 tint = axes.x * x3LegacyColorForDraw(g_MixColorX) + axes.y * x3LegacyColorForDraw(g_MixColorY)
			+ axes.z * x3LegacyColorForDraw(g_MixColorZ) + pow(nv, g_MixHighlightPower) * x3LegacyColorForDraw(g_MixHighlightColor)
			+ pow(abs(1 - abs(dot(v, r))), g_MixLinesPower) * x3LegacyColorForDraw(g_MixLinesColor);
		surface = lerp(albedo, albedo * tint, g_MixWeight);
	}
	float3 lit = surface * light;

	// the reflection, masked by the specular map
	[branch] if (g_Environment)
	{
		const float environmentLod = floor(max(g_CubeLod, 0)) * g_EnvironmentLodScale;
		const float3 cube = t_Environment.SampleLevel(SS_LinearClamp, r, environmentLod).rgb;
		const float3 env = g_EnvironmentIsLinear ? (x3DisplayReferred() ? x3LinearToSrgb(cube) : cube) : x3LegacyColorForDraw(cube);
		const float	 fresnel = lerp(g_FresnelMin, g_FresnelMax, pow(abs(1 - nv), g_FresnelExponent));
		const float3 base = g_EnvNoAlbedo ? float3(1, 1, 1) : albedo;
		lit += env * (spec * fresnel * g_ReflectionStrength) * (base * x3LegacyColorForDraw(g_EnvTint));
	}

	const float3 emission = sample.emission + surface * x3LegacyColorForDraw(g_Emissive.rgb) * sample.ao;
#ifdef X3_BLEND_SURFACE_EMISSION
	x3PixelEmission = emission;
	return float4(lit * sample.ao + emission, sample.alpha * i.color.a);
#else
	return float4(lit * sample.ao + emission * x3EmissiveScale(), sample.alpha * i.color.a);
#endif
}
