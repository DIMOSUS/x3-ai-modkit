// example_rayquery.hlsl - an example (the game does not load it): a screen compute pass of inline ray
// tracing (RayQuery; shaders/README.md "Лучи", "Экранный проход", "Попадание"). One ray per thread: thread i is the
// pixel (i % g_Width, i / g_Width) of the view's viewport, its ray the pixel's primary ray (x3PixelRay: from the camera
// through the pixel's point on the near plane), traced through the scene TLAS of the frame header (x3SceneTlas) or a
// TLAS of the dispatch record (t_Tlas) - the two forms the front-end generates. A hit is resolved to the scene's pools:
// its key, the triangle's corners, the barycentrics and their derivatives to the neighbouring pixels' rays
// (x3PixelRayDifferentials), the facing, and the hit point's projection back through x3WorldFromDepth.

#if !X3_EFFECT
#include "x3.hlsli" // the prelude the effect compiler puts in front
#else
#line 9
#endif
#if !X3_EFFECT
cbuffer X3_dispatch_1 // the editor's view of the block
#else
#line 10
dispatch
#line 10
#endif
{
	RaytracingAccelerationStructure t_Tlas;	 // the second form: a heap index of the record, like a texture
	RWByteAddressBuffer				o_Hits;	 // C_HIT_BYTES a ray (below)
	uint							g_Count; // rays
	uint							g_Width; // rays a row
}

#if !X3_EFFECT
static const bool g_SceneTlas = true;
#else
#line 18
selection bool g_SceneTlas = true : [true, false]; // x3SceneTlas() or t_Tlas
#line 18
#endif

// a ray's record, 24 uints: status, t, InstanceID, GeometryIndex, PrimitiveIndex; the key's meshlet and triangle, front
// face; the corners' positions as the pool holds them (9 floats); the barycentrics b, dx, dy (6 floats); the distance
// between the hit point and x3WorldFromDepth of its own projection (the inverse view-projection's round trip)
static const uint C_HIT_BYTES = 96;

[numthreads(64, 1, 1)]
void Trace(uint3 id : SV_DispatchThreadID, uniform bool sceneTlas)
{
	if (id.x >= g_Count)
		return;
	const float2 pixel = float2(id.x % g_Width, id.x / g_Width) + x3Frame.viewport.xy + 0.5;
	const RayDesc r = x3PixelRay(pixel);
	// opaque only (the alpha-tested candidates come with the Opacity state): one Proceed commits the closest hit
	RayQuery<RAY_FLAG_FORCE_OPAQUE> q;
	if (sceneTlas)
		q.TraceRayInline(x3SceneTlas(), RAY_FLAG_NONE, 0xff, x3TlasRay(r));
	else
		q.TraceRayInline(t_Tlas, RAY_FLAG_NONE, 0xff, x3TlasRay(r));
	q.Proceed();
	uint  out0[8] = {q.CommittedStatus(), 0, 0, 0, 0, 0, 0, 0};
	float out1[16] = {0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0};
	if (out0[0] == COMMITTED_TRIANGLE_HIT)
	{
		const X3HitKey		k = x3CommittedHitKey(q);
		const X3HitTriangle h = x3LoadHitTriangle(k);
		float3				w[3];
		for (uint i = 0; i < 3; ++i)
		{
			w[i] = x3HitWorldPosition(h, h.corners[i].position);
			out1[i * 3] = h.corners[i].position.x;
			out1[i * 3 + 1] = h.corners[i].position.y;
			out1[i * 3 + 2] = h.corners[i].position.z;
		}
		// the neighbouring pixels' rays: the same origin (the camera), their directions
		float3 dDirDx, dDirDy;
		x3PixelRayDifferentials(pixel, dDirDx, dDirDy);
		const X3HitBarycentrics b = x3HitBarycentrics(w[0], w[1], w[2], r.Origin, r.Direction, float3(0, 0, 0),
													  float3(0, 0, 0), dDirDx, dDirDy);
		// the hit point projected to its pixel and depth, and back
		const float3 hitPoint = r.Origin + r.Direction * q.CommittedRayT();
		const float4 clip = x3ClipFromWorld(hitPoint);
		const float2 ndc = clip.xy / clip.w;
		const float2 at = x3Frame.viewport.xy + (ndc * float2(0.5, -0.5) + 0.5) / x3Frame.viewport.zw;
		out1[15] = length(x3WorldFromDepth(at, clip.z / clip.w) - hitPoint);
		out1[9] = b.b.x;
		out1[10] = b.b.y;
		out1[11] = b.dx.x;
		out1[12] = b.dx.y;
		out1[13] = b.dy.x;
		out1[14] = b.dy.y;
		out0[1] = asuint(q.CommittedRayT());
		out0[2] = q.CommittedInstanceID();
		out0[3] = q.CommittedGeometryIndex();
		out0[4] = q.CommittedPrimitiveIndex();
		out0[5] = k.meshlet;
		out0[6] = k.meshletTriangle;
		out0[7] = x3HitFrontFace(w[0], w[1], w[2], r.Direction) ? 1 : 0;
	}
	const uint at = id.x * C_HIT_BYTES;
	o_Hits.Store4(at, uint4(out0[0], out0[1], out0[2], out0[3]));
	o_Hits.Store4(at + 16, uint4(out0[4], out0[5], out0[6], out0[7]));
	for (uint j = 0; j < 4; ++j)
		o_Hits.Store4(at + 32 + j * 16,
					  asuint(float4(out1[j * 4], out1[j * 4 + 1], out1[j * 4 + 2], out1[j * 4 + 3])));
}

#if X3_EFFECT
#line 86
technique Trace
{
	pass Main
	{
		ComputeShader = Trace(g_SceneTlas);
		Precache = false; // an example
	}
}
#line 93
#endif
