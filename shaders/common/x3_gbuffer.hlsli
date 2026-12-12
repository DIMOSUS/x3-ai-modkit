#pragma once

static const uint C_X3_FIRST_PRELIT_SHADER = 15; // x3_opaque_effect.hlsli X3_OPAQUE_EFFECT (13, 14 unused)
static const uint C_X3_LAST_PRELIT_SHADER = 18;

bool x3GBufferPrelit(uint shaderId)
{
	return shaderId >= C_X3_FIRST_PRELIT_SHADER && shaderId <= C_X3_LAST_PRELIT_SHADER;
}

struct X3GBuffer
{
	float3 albedo; // linear in shading, sRGB encoded in the 8-bit attachment
	float roughness;
	float metallic;
	float bakedAO;
	float3 normal;
	float2 velocity; // current minus previous, in unjittered viewport pixels
	float distanceChange; // log2 of the surface's distance from the previous frame's camera over its distance now
	float3 selfillumination; // linear HDR radiance
	uint shaderId;   // zero is the cleared background
	int id1;         // signed service ID, -127..127
};

struct X3GBufferOutput
{
	float4 albedo : SV_Target0;
	float4 shading : SV_Target1;
	float4 normal : SV_Target2;
	float4 velocity : SV_Target3; // xy: velocity, z: distanceChange
	float3 selfillumination : SV_Target4;
};

X3GBufferOutput x3PackGBuffer(X3GBuffer g)
{
	X3GBufferOutput o;
	o.albedo = float4(saturate(x3LinearToSrgb(g.albedo)), g.shaderId / 255.0);
	o.shading = float4(g.roughness, g.metallic, g.bakedAO, 0);
	o.normal = float4(g.normal, g.id1 / 127.0);
	o.velocity = float4(g.velocity, g.distanceChange, 0);
	o.selfillumination = max(g.selfillumination, 0);
	return o;
}

// the GBuffer's velocity target (motion, distance change) after the first: src/gpu/gpu_format.hpp C_GBUFFER_VELOCITY,
// which post.cpp static_asserts to be 3 (nothing checks this copy against it)
static const uint C_X3_GBUFFER_VELOCITY = 3;

float2 x3LoadVelocity(uint descriptor, int2 pixel)
{
	Texture2D<float2> velocity = ResourceDescriptorHeap[descriptor];
	return velocity.Load(int3(pixel, 0));
}

float x3LoadGBufferReverseDepth(uint first, int2 pixel)
{
	Texture2D<float> depth = ResourceDescriptorHeap[first + 5];
	return depth.Load(int3(pixel, 0));
}

float x3LoadGBufferDepth(uint first, int2 pixel)
{
	return 1 - x3LoadGBufferReverseDepth(first, pixel);
}

float x3LoadSunVisibility(uint descriptor, int2 pixel)
{
	if (descriptor == 0)
		return 1;
	Texture2D<float> visibility = ResourceDescriptorHeap[descriptor];
	return visibility.Load(int3(pixel, 0));
}

uint x3LoadGBufferShaderId(uint first, int2 pixel)
{
	Texture2D<float4> albedo = ResourceDescriptorHeap[first];
	return uint(round(albedo.Load(int3(pixel, 0)).a * 255.0));
}

float4 x3LoadGBufferNormalData(uint first, int2 pixel)
{
	Texture2D<float4> normal = ResourceDescriptorHeap[first + 2];
	return normal.Load(int3(pixel, 0));
}

float2 x3LoadGBufferVelocity(uint first, int2 pixel)
{
	return x3LoadVelocity(first + C_X3_GBUFFER_VELOCITY, pixel);
}

// the velocity texel: X3GBuffer::velocity (xy) and distanceChange (z)
float4 x3LoadGBufferMotion(uint first, int2 pixel)
{
	Texture2D<float4> velocity = ResourceDescriptorHeap[first + C_X3_GBUFFER_VELOCITY];
	return velocity.Load(int3(pixel, 0));
}

// X3GBuffer::distanceChange (a pixel with a velocity)
float x3LoadGBufferDistanceChange(uint first, int2 pixel)
{
	return x3LoadGBufferMotion(first, pixel).z;
}

X3GBuffer x3LoadGBuffer(uint first, int2 pixel)
{
	Texture2D<float4> albedo = ResourceDescriptorHeap[first];
	Texture2D<float4> shading = ResourceDescriptorHeap[first + 1];
	Texture2D<float3> selfillumination = ResourceDescriptorHeap[first + 4];
	const int3 p = int3(pixel, 0);
	const float4 a = albedo.Load(p), s = shading.Load(p), n = x3LoadGBufferNormalData(first, pixel);
	X3GBuffer g;
    g.albedo = x3LegacyColorToLinear(a.rgb);
	g.shaderId = uint(round(a.a * 255.0));
	g.roughness = s.r;
	g.metallic = s.g;
	g.bakedAO = s.b;
	g.normal = n.rgb * rsqrt(max(dot(n.rgb, n.rgb), 1e-8));
	g.id1 = int(round(n.a * 127.0));
	Texture2D<float4> motion = ResourceDescriptorHeap[first + C_X3_GBUFFER_VELOCITY];
	const float4 m = motion.Load(p);
	g.velocity = m.xy;
	g.distanceChange = m.z;
	g.selfillumination = selfillumination.Load(p);
	return g;
}

static const float C_X3_NO_VELOCITY = 65504.0;

float2 x3PixelVelocity(float2 pixel, float3 previousClip)
{
	if (previousClip.z <= 0)
		return C_X3_NO_VELOCITY;
	const float2 previousUv = previousClip.xy / previousClip.z * float2(0.5, -0.5) + 0.5;
	const float2 velocity = pixel - x3Frame.jitter - x3Frame.viewport.xy - previousUv / x3Frame.viewport.zw;
	return clamp(velocity, -65000, 65000);
}

// X3GBuffer::distanceChange from the camera-relative positions now and a frame ago (interpolated: both are linear in the
// object's position, their lengths are taken per pixel)
float x3PixelDistanceChange(float3 world, float3 previousWorld)
{
	return log2(max(length(previousWorld), 1e-20) / max(length(world), 1e-20));
}
