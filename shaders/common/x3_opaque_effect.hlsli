#pragma once

// The legacy opaque effects put their linear, prelit result in selfillumination.
#include "x3_gbuffer.hlsli"

struct X3OpaqueEffectVertex
{
	float4 position : SV_Position;
	float3 previousClip : TEXCOORD6;
	float3 world : TEXCOORD7;		  // camera-relative, this frame's and the previous one's (the distance change)
	float3 previousWorld : TEXCOORD8;
#if X3_OPAQUE_EFFECT == 17
	float3 Diffuse : COLOR0;
	float3 Specular : COLOR1;
	float2 Tex : TEXCOORD0;
	float2 Tex2 : TEXCOORD1;
	float Night : TEXCOORD2;
	float3 normal : TEXCOORD5;
#elif X3_OPAQUE_EFFECT == 18
	float3 Diffuse : COLOR0;
	float Night : COLOR1;
	float2 Tex : TEXCOORD0;
	float3 normal : TEXCOORD5;
#else
	float3 Tex : TEXCOORD0;
#endif
};

X3OpaqueEffectVertex VS_OpaqueEffect(VS_INPUT vertex)
{
#if X3_OPAQUE_EFFECT == 17 || X3_OPAQUE_EFFECT == 18
	const VS_OUTPUT legacy = VS_Default_Sat(vertex);
#else
	const VS_OUTPUT legacy = VS_DEFAULT(vertex);
#endif
	X3OpaqueEffectVertex o;
	o.position = legacy.Pos;
	o.previousClip = x3PrevClipPosition(vertex.Pos).xyw;
	o.world = x3WorldPosition(vertex.Pos);
	o.previousWorld = x3PrevWorldPosition(vertex.Pos.xyz);
	o.Tex = legacy.Tex;
#if X3_OPAQUE_EFFECT == 17 || X3_OPAQUE_EFFECT == 18
	o.Diffuse = legacy.Diffuse;
	o.Night = legacy.Night;
	o.normal = x3WorldNormal(vertex.Normal);
#if X3_OPAQUE_EFFECT == 17
	o.Specular = legacy.Specular;
	o.Tex2 = legacy.Tex2;
#endif
#endif
	return o;
}

X3GBufferOutput PS_OpaqueEffect(X3OpaqueEffectVertex i, bool frontFace : SV_IsFrontFace)
{
#if X3_OPAQUE_EFFECT == 17 || X3_OPAQUE_EFFECT == 18
	PS_INPUT source;
	source.Diffuse = i.Diffuse;
	source.Night = i.Night;
	source.Tex = i.Tex;
#if X3_OPAQUE_EFFECT == 17
	source.Specular = i.Specular;
	source.Tex2 = i.Tex2;
#endif
	const float4 color = PS_Default(source);
#elif X3_OPAQUE_EFFECT == 15
	const float4 color = PS_DEFAULT(i.Tex.xy);
#else
	const float4 color = PS_DEFAULT(i.Tex);
#endif
	// the alpha test's one rule (x3AlphaTestValue): the alpha is the diffuse map's times g_AlphaValue (nebula, moon,
	// planet); adeffects' is a constant (no map to cut)
	[branch] if (g_AlphaTest)
	{
#if X3_OPAQUE_EFFECT == 15
		clip(color.a - C_X3_ALPHA_CUT);
#else
		uint width, height, levels;
		t_DiffuseTexture.GetDimensions(0, width, height, levels);
		const uint2 size = uint2(width, height);
		const float2 uv = i.Tex.xy;
		clip(x3AlphaTestValue(t_DiffuseTexture, uv, size, x3AlphaMagnified(ddx(uv), ddy(uv), size), color.a,
							  g_AlphaValue));
#endif
	}
	X3GBuffer g = (X3GBuffer)0;
	g.roughness = 1;
	g.bakedAO = 1;
#if X3_OPAQUE_EFFECT == 17 || X3_OPAQUE_EFFECT == 18
	g.normal = (frontFace ? 1 : -1) * i.normal * rsqrt(max(dot(i.normal, i.normal), 1e-8));
#endif
	g.velocity = x3PixelVelocity(i.position.xy, i.previousClip);
	g.distanceChange = x3PixelDistanceChange(i.world, i.previousWorld);
	g.selfillumination = color.rgb;
	g.shaderId = X3_OPAQUE_EFFECT;
	g.id1 = 0;
	return x3PackGBuffer(g);
}

#if X3_EFFECT
// X3ShaderId: the effect's own shader id (the GBuffer's), read by the renderer for the ray hits' surface
// (src/render render_material.cpp raySurfaceWords)
technique DEFERRED < int X3ShaderId = X3_OPAQUE_EFFECT; >
{
	pass P0
	{
		VertexShader = VS_OpaqueEffect();
		PixelShader = PS_OpaqueEffect();
		Targets = TG_GBuffer;
		Blend = NONE;
		Meshlets = true;
#if X3_OPAQUE_EFFECT == 17
		CullMode = g_CullMode;
#endif
	}
}
#endif
