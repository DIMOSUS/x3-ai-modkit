// surface.hlsl - the lit surface material drawn without blending (opaque, alpha-tested); the code is
// surface.hlsli, which original effect and technique set which of its values: effects/surface.remap.

#if !X3_EFFECT
#include "x3.hlsli" // the prelude the effect compiler puts in front
#else
#line 3
#endif
#include "surface.hlsli"
#include "../common/x3_legacy_pbr.hlsli"

struct DeferredSurfaceInterpolants
{
	float4 position : SV_Position;
	float4 uv : TEXCOORD0;
	float3 normal : TEXCOORD1;
	float3 tangent : TEXCOORD2;
	float3 binormal : TEXCOORD3;
	float3 previousClip : TEXCOORD4;
	float alpha : TEXCOORD5;
	float3 world : TEXCOORD6; // camera-relative, this frame's and the previous one's (the distance change)
	float3 previousWorld : TEXCOORD7;
};

DeferredSurfaceInterpolants VS_SurfaceDeferred(SurfaceVertex v)
{
	DeferredSurfaceInterpolants o;
	const float3 world = x3WorldPosition(v.position);
	o.position = x3ClipFromWorld(world);
	o.previousClip = x3PrevClipPosition(v.position).xyw;
	o.world = world;
	o.previousWorld = x3PrevWorldPosition(v.position.xyz);
	o.uv = float4(mul(float3(v.uv.xy, 1), g_TexMatrix), v.uv.zw);
	o.normal = x3WorldNormal(v.normal);
	o.tangent = x3WorldTangent(v.tangent);
	o.binormal = x3WorldTangent(v.binormal);
	o.alpha = g_AlphaValue;
	[branch] if (g_EnableFog)
		o.alpha *= saturate(g_FogClip.x - g_FogClip.y * length(x3CameraPosition() - world));
	return o;
}

X3GBufferOutput PS_SurfaceDeferred(DeferredSurfaceInterpolants i, bool frontFace : SV_IsFrontFace)
{
	const SurfaceSample sample = SampleSurface(i.uv, i.normal, i.tangent, i.binormal, frontFace, true);
	const float3 normal = dot(sample.normal, sample.normal) > 1e-8 ? normalize(sample.normal) : sample.geometricNormal;
	// Measure the bump variation across the pixel quad before alpha discard, excluding the geometry's curvature.
	const float3 bump = normal - sample.geometricNormal;
	const float3 dx = ddx(bump), dy = ddy(bump);
	const float alpha = sample.alpha * i.alpha;
	[branch] if (g_AlphaTest)
	{
		uint width, height, levels;
		t_Diffuse.GetDimensions(0, width, height, levels);
		const uint2 size = uint2(width, height);
		clip(x3AlphaTestValue(t_Diffuse, i.uv.xy, size, x3AlphaMagnified(ddx(i.uv.xy), ddy(i.uv.xy), size), alpha,
							  i.alpha));
	}

	X3LegacySurfaceSample legacy;
	legacy.shaderId = g_ShaderId;
	legacy.baseAlbedo = sample.albedo;
	legacy.authoredAlbedo = sample.authoredAlbedo;
	legacy.decalCoverage = sample.decalCoverage;
	legacy.specularMask = sample.specular;
	legacy.specularStrength = g_SpecularStrength;
	legacy.specularPower = g_SpecularPower;
	legacy.detailSpecular = sample.detailSpecular;
	legacy.damage = sample.damage;
	legacy.normalVariance = sample.normalVariance;
	legacy.bumpGradientSquared = dot(dx, dx) + dot(dy, dy);
	legacy.environment = g_Environment;
	legacy.reflectionStrength = g_ReflectionStrength;
	legacy.colorMixing = g_ColorMixing;
	const X3PbsSurface surface = x3old2pbs(legacy);
	X3GBuffer g;
	g.albedo = surface.albedo;
	g.roughness = surface.roughness;
	g.metallic = surface.metallic;
	g.bakedAO = sample.ao;
	g.normal = normal;
	g.velocity = x3PixelVelocity(i.position.xy, i.previousClip);
	g.distanceChange = x3PixelDistanceChange(i.world, i.previousWorld);
	g.selfillumination = sample.emission;
	[branch] if (any(g_Emissive.rgb > 0))
		g.selfillumination += sample.albedo * x3LegacyColorToLinear(g_Emissive.rgb);
	g.selfillumination *= x3EmissiveScale();
	g.shaderId = g_ShaderId;
	g.id1 = 0;
	return x3PackGBuffer(g);
}

// One technique for what were the originals' DEFAULT, BUMPMAP and BUMPMAP_LOW: the material record's flags choose.
// Two-sidedness is data too: the pipeline never culls, the pass culls back faces per primitive when the material is
// one-sided (BackFaceCull), so one-sided and two-sided materials share the pipelines (the alpha-test variant x 1).
#if X3_EFFECT
#line 9
technique DEFAULT
{
	pass P0
	{
		VertexShader = VS_Surface();
		PixelShader = PS_Surface();
		RenderState = RS_Material;
		CullMode = NONE;
		BackFaceCull = g_OneSided;
	}
}
#line 19
technique DEFERRED
{
	pass P0
	{
		VertexShader = VS_SurfaceDeferred();
		PixelShader = PS_SurfaceDeferred();
		Targets = TG_GBuffer;
		Blend = NONE;
		Meshlets = true;
		CullMode = NONE;
		BackFaceCull = g_OneSided;
	}
}
#endif
