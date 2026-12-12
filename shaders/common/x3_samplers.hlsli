// x3_samplers.hlsli - the samplers effects share (shaders/README.md, "Сэмплеры"). A sampler declared
// here is part of an effect only when its code samples with it (by name) or one of its own samplers starts from it
// ("SamplerState DiffuseTexSampler : SS_Material { Texture = t_DiffuseTexture; };"); an effect writes its own only for
// what none of these give. The renderer keeps one heap descriptor per distinct state. The prelude (x3.hlsli)
// includes it: an effect uses these by name without an include.

#pragma once

// the X3 material textures: filtering and addressing are the material's (t_* parameters, D3D9 numbers), the full mip
// chain
#if !X3_EFFECT
SamplerState SS_Material;
#else
#line 12
SamplerState SS_Material
{
	MinFilter = t_MinFilterTypeDiffuse;
	MagFilter = t_FilterTypeDiffuse;
	MipFilter = t_FilterTypeDiffuse;
	AddressU = t_SamplerAddressMode;
	AddressV = t_SamplerAddressMode;
	MaxAnisotropy = t_SamplerMaxAnisotropy;
	MaxMipLevel = 0;
};
#line 21
#endif

#if !X3_EFFECT
SamplerState SS_LinearWrap;
#else
#line 23
SamplerState SS_LinearWrap
{
	MinFilter = LINEAR;
	MagFilter = LINEAR;
	MipFilter = LINEAR;
	AddressU = WRAP;
	AddressV = WRAP;
	AddressW = WRAP;
};
#line 31
#endif

#if !X3_EFFECT
SamplerState SS_LinearClamp;
#else
#line 33
SamplerState SS_LinearClamp
{
	MinFilter = LINEAR;
	MagFilter = LINEAR;
	MipFilter = LINEAR;
	AddressU = CLAMP;
	AddressV = CLAMP;
	AddressW = CLAMP;
};
#line 41
#endif

#if !X3_EFFECT
SamplerState SS_PointClamp;
#else
#line 43
SamplerState SS_PointClamp
{
	MinFilter = POINT;
	MagFilter = POINT;
	MipFilter = POINT;
	AddressU = CLAMP;
	AddressV = CLAMP;
	AddressW = CLAMP;
};
#line 51
#endif

#if !X3_EFFECT
SamplerState SS_AnisoWrap;
#else
#line 53
SamplerState SS_AnisoWrap
{
	MinFilter = ANISOTROPIC;
	MagFilter = LINEAR;
	MipFilter = LINEAR;
	AddressU = WRAP;
	AddressV = WRAP;
	AddressW = WRAP;
	MaxAnisotropy = 8;
};
#line 62
#endif
