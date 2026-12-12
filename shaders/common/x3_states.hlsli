// x3_states.hlsli - the pass states effects share (shaders/README.md, "Состояния"). The prelude
// includes it: an effect writes "RenderState = RS_Material;" without an include. A selection nothing uses (g_AlphaTest
// in an effect without RS_Material) is not part of the effect.
//
// What the game really sets (src/material/material.cpp): depth test always on, the colour mask never changed. Opaque
// and transparent content are separate effects: an opaque material (with or without alpha test) writes depth and does
// not blend; a material that blends is drawn by the effect's <name>_transparent twin (no depth write, the one
// dual-source blend state, the factors from the material record), sorted, by the vertex path.

#pragma once

// The render-target sets a pass is drawn into ("Targets = TG_Scene;" - a pass without one: TG_Scene); with the states
// and the shaders they make the pipeline. One sample: no MSAA (anti-aliasing will be TAA).
#if X3_EFFECT
#line 15
TargetSet TG_Scene // forward scene passes: HDR colour and depth
{
	Color0 = RGBA16_FLOAT;
	Depth = D32_FLOAT;
};
#line 19
#endif
#if X3_EFFECT
#line 20
TargetSet TG_SceneBlend // what blends over the scene (dual-source blending writes one target): HDR colour, depth
{
	Color0 = RGBA16_FLOAT;
	Depth = D32_FLOAT;
};
#line 24
#endif
#if X3_EFFECT
#line 25
TargetSet TG_Post // full-screen passes over the scene's images (bloom's glow maps, the scene itself)
{
	Color0 = RGBA16_FLOAT;
};
#line 28
#endif
#if X3_EFFECT
#line 29
TargetSet TG_Ui // 2D over the scene image
{
	Color0 = RGBA16_FLOAT;
};
#line 32
#endif
#if X3_EFFECT
#line 33
TargetSet TG_Final // the swap chain (BGRA8_UNORM containing display-encoded sRGB)
{
	Color0 = BGRA8_UNORM;
};
#line 36
#endif

#if X3_EFFECT
TargetSet TG_GBuffer
{
	Color0 = RGBA8_UNORM;
	Color1 = RGBA8_UNORM;
	Color2 = RGBA8_SNORM;
	Color3 = RGBA16_FLOAT; // velocity, distance change (x3_gbuffer.hlsli)
	Color4 = R11G11B10_FLOAT;
	Depth = D32_FLOAT;
};

TargetSet TG_Temporal
{
	Color0 = RGBA16_FLOAT;
	Color1 = RGBA16_FLOAT;
};

TargetSet TG_DeferredLighting
{
	Color0 = RGBA16_FLOAT;
	Depth = D32_FLOAT;
};

TargetSet TG_SunShadow
{
	Color0 = R8_UNORM;
};

TargetSet TG_BrdfLut
{
	Color0 = RG16_FLOAT;
};
#endif

// alpha test (alpha >= 1/255, D3D9's AlphaRef 1 GREATEREQUAL): a variant of the pixel shader, nothing else
#if !X3_EFFECT
static const bool g_AlphaTest = false;
#else
#line 39
selection bool g_AlphaTest = false : [false, true];
#line 39
#endif

// an opaque material pass: depth write, one output (no blending), the alpha-test variant, back faces; also drawn as
// meshlets where its vertex function can be fed from the pools (opaque content: meshlets, or its own vertices)
#if X3_EFFECT
#line 43
RenderState RS_Material
{
	Blend = NONE;
	ColorWriteMask = g_AlphaTest ? 7 : 15;
	AlphaTest = g_AlphaTest;
	AlphaRef = 1;
	Meshlets = true;
};
#line 50
#endif

// the same for the two-sided effects (<name>2s: the game chooses them for the materials whose CullMode is 1)
#if X3_EFFECT
#line 53
RenderState RS_Material2s : RS_Material
{
	CullMode = NONE;
};
#line 56
#endif

// a transparent material pass (the <name>_transparent effects): no depth write, the blend factors from the material
// record (A + dst * B), the vertex path (sorted instances; from the pools where the vertex function allows it)
#if X3_EFFECT
#line 60
RenderState RS_Transparent
{
	Targets = TG_SceneBlend;
	DepthWrite = false;
	ColorWriteMask = 7;
	PoolVertices = true;
};
#line 66
#endif

#if X3_EFFECT
#line 68
RenderState RS_Transparent2s : RS_Transparent
{
	CullMode = NONE;
};
#line 71
#endif
