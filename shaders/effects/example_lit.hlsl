// example_lit.hlsl - the effect language in one small file (shaders/README.md). A textured material
// lit by the sun, with an alpha-tested variant and an unlit one; the game does not use it, x3shaderc and tests/shader
// build it like the others.

// The camera, the suns, the ambient light and the instance's place come from the renderer (the prelude: x3ClipPosition,
// x3WorldNormal, g_SunDirection0, g_SunColor0, g_Ambient ...): used by name, declared nowhere here. The effect declares
// only its own parameters, once, by how often they change; the code uses them by name, the engine sees them in the
// description and in gen/shaders/x3_shader_layouts.hpp (example_lit::Material).
#if !X3_EFFECT
#include "x3.hlsli" // the prelude the effect compiler puts in front
#else
#line 8
#endif
#if !X3_EFFECT
cbuffer X3_material_1 // the editor's view of the block
#else
#line 9
material
#line 9
#endif
{
	Texture2D t_Diffuse : DIFFUSE;
	float4	  g_Tint = {1, 1, 1, 1};
}

#if !X3_EFFECT
cbuffer X3_instance_1 // the editor's view of the block
#else
#line 15
instance
#line 15
#endif
{
	float g_AlphaValue : ALPHA = 1; // the node's transparency (the game writes it per draw)
}

// a variant is one line: the unlit one is compiled without the lighting code
#if !X3_EFFECT
static const bool g_Lit = true;
#else
#line 21
selection bool g_Lit = true : [true, false];
#line 21
#endif

struct Vertex
{
	float3 position : POSITION;
	float4 uv : TEXCOORD0;
	float3 normal : NORMAL;
};

struct Interpolants
{
	float4 position : SV_Position;
	float2 uv : TEXCOORD0;
	float3 normal : NORMAL;
};

Interpolants VS(Vertex v)
{
	Interpolants o;
	o.position = x3ClipPosition(v.position);
	o.uv = v.uv.xy;
	o.normal = x3WorldNormal(v.normal);
	return o;
}

float4 PS(Interpolants i)
{
	float4 color = t_Diffuse.Sample(SS_AnisoWrap, i.uv) * g_Tint;
	if (g_Lit)
		color.rgb *= g_Ambient + g_SunColor0 * saturate(dot(normalize(i.normal), g_SunDirection0));
	color.a *= g_AlphaValue;
	return color;
}

// RS_Material (the prelude): depth write, no blending, the alpha-test variant (g_AlphaTest), back faces, drawn as
// meshlets (its vertex function takes only what a pool vertex has)
#if X3_EFFECT
#line 57
technique Lit
{
	pass Main
	{
		VertexShader = VS();
		PixelShader = PS();
		RenderState = RS_Material;
		Vertices = true;  // and from its own vertices too (a mesh outside the pools): a second geometry path
		Precache = false; // an example: not among the pipelines the game builds at start
	}
}
#line 67
#endif
