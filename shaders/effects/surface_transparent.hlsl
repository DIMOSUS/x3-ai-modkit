// surface_transparent.hlsl - the lit surface material blended (the material's factors, sorted, the
// pool path); the code is surface.hlsli. Glass is this effect with g_EnvNoAlbedo (effects/surface.remap): the renderer
// sorts it like any other transparent material.

#if !X3_EFFECT
#include "x3.hlsli" // the prelude the effect compiler puts in front
#else
#line 4
#endif
#define X3_BLEND_SURFACE_EMISSION
#include "surface.hlsli"

float4 PS_SurfaceTransparent(SurfaceInterpolants i, bool frontFace : SV_IsFrontFace)
{
	x3SetPixelFog(i.position);
	return PS_Surface(i, frontFace);
}

#if X3_EFFECT
#line 7
technique DEFAULT
{
	pass P0
	{
		VertexShader = VS_Surface();
		PixelShader = PS_SurfaceTransparent();
		RenderState = RS_Transparent;
		CullMode = NONE;
		BackFaceCull = g_OneSided;
	}
}
#line 17
#endif
