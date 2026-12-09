// COPYRIGHT 2009, 2010, 2011, 2012, 2013 by the Open Rails project.
// 
// This file is part of Open Rails.
// 
// Open Rails is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, either version 3 of the License, or
// (at your option) any later version.
// 
// Open Rails is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
// GNU General Public License for more details.
// 
// You should have received a copy of the GNU General Public License
// along with Open Rails.  If not, see <http://www.gnu.org/licenses/>.

////////////////////////////////////////////////////////////////////////////////
//                 S C E N E R Y   O B J E C T   S H A D E R                  //
////////////////////////////////////////////////////////////////////////////////

//#define DEBUG_SHADOW_COLORS
#define CLEARCOAT
#define IOR_SPECULAR

#define VERTEX_OPTION_NONE                          0u
#define VERTEX_OPTION_HAS_SKIN                  (1u << 0)
#define VERTEX_OPTION_NORM_USHORT_WEIGHT        (1u << 1)
#define VERTEX_OPTION_NORM_USHORT_COLOR         (1u << 2)
#define VERTEX_OPTION_NORM_USHORT_POSITION      (1u << 3)
#define VERTEX_OPTION_NORM_USHORT_TEXCOORD      (1u << 4)
#define VERTEX_OPTION_NORM_SBYTE_NORMAL         (1u << 5)
#define VERTEX_OPTION_NORM_SBYTE_TANGENT        (1u << 6)
#define VERTEX_OPTION_NORM_SBYTE_POSITION       (1u << 7)
#define VERTEX_OPTION_NORM_SBYTE_TEXCOORD       (1u << 8)
#define VERTEX_OPTION_INT_SBYTE_POSITION        (1u << 9)
#define VERTEX_OPTION_INT_SBYTE_TEXCOORD        (1u << 10)
#define VERTEX_OPTION_INT_USHORT_POSITION       (1u << 11)
#define VERTEX_OPTION_INT_USHORT_TEXCOORD       (1u << 12)
#define VERTEX_OPTION_SKIN_JOINT_SINGLE         (1u << 13)
#define VERTEX_OPTION_SKIN_JOINT_DOUBLE         (1u << 14)

#define PIXEL_OPTION_NONE                           0u
#define PIXEL_OPTION_HAS_NORMALS                (1u << 0)
#define PIXEL_OPTION_HAS_TANGENTS               (1u << 1)
#define PIXEL_OPTION_UNLIT                      (1u << 2)
#define PIXEL_OPTION_REVERSED_NORMAL_MAP        (1u << 3)
#define PIXEL_OPTION_MSTS_IS_NIGHT              (1u << 4)

////////////////////    G L O B A L   V A L U E S    ///////////////////////////

cbuffer PerFrameVS
{
    float4x4 View; // world -> view
    float4x4 Projection; // view -> projection
    float4 ViewerPos; // xyz: viewer's world coordinates, w: fog 1 / distance
    float4 EyeVector;
    float3 SideVector;
};

cbuffer PerFramePS
{
    float4x4 ShadowMatrices[4]; // world -> light view -> light projection -> shadow map projection
    float4 ShadowMapLimit;
    float3 Fog; // msts .s color of fog
    float3 FogPbr; // pbr linear color of fog
    float3 Overcast; // lower saturation & brightness when overcast, x: overcast, y: ambient intensity, z: day-night blend factor
    float ZFar;
    float NumLights; // The number of the lights used
    float NightColorModifier;
    float HalfNightColorModifier;
    float TerrainPuddleWetness;
    
    // These might be changeable per material in the future
    float4x4 ShRed; // spherical harmonics coefficients
    float4x4 ShGreen;
    float4x4 ShBlue;
};

// PS only
cbuffer PerMaterial
{
    float VegetationAmbientModifier;
    float ReferenceAlpha;
    float OverlayScale;
    float4 TerrainMaterialData; // x = inverse patch size, y = map scale, zw = map offset
    float TerrainMaterialMapSide;
    int PixelShaderOptions;

    float4 BaseColorFactor; // linear color multiplier
    float4 OcclusionFactor; // x: occlusion strength, y: roughness factor, z: metallic factor, w: normal scale
    float4 EmissiveIorFactor; // xyz: linear emissive multiplier, w: ((ior - 1) / (ior + 1))^2 precalculated
    float ClearcoatFactor;
    float ClearcoatRoughnessFactor;
    float ClearcoatNormalScale;
    float4 SpecularFactor; // xyz: color, w: factor
    float4 TextureCoordinates1; // x: baseColor, y: roughness-metallic, z: normal, w: emissive
    float4 TextureCoordinates2; // x: clearcoat, y: clearcoat-roughness, z: clearcoat-normal, w: occlusion
    float4 TextureCoordinates3; // x: specular, y: specular-color, z: transmission (not implemented), w: texture-packing 0: occlusion (R) and roughnessMetallic (GB) separate, 1: roughnessMetallicOcclusion, 2: normalRoughnessMetallic (RG+B+A), 3: occlusionRoughnessMetallic, 4: roughnessMetallicOcclusion + normal (RG) 2 channel separate, 5: occlusionRoughnessMetallic + normal (RG) 2 channel separate
    float2 LightingSpecular; // x = specular, y = step(1, x)
//};
// The current MonoGame implementation seems not to handle so many constant buffers effectively, merging these seems to be faster currently.
// Hopefully this will be improved in future MonoGame versions, and a more modern way of passing data to shaders can be implemented, by splitting these two buffers. 

// VS only (except SignalLightIntensity, but at signals there is no PerMaterial buffer at all)
//cbuffer PerObject
//{
    float4x4 World; // model -> world [max number of bones]
    float4 MorphConfig[2]; // 0.x: POS, 0.y: NORM, 0.z: TANG, 0.w: TEX0, 1.x: TEX1, 1.y: COL0, 1.z: targets count, 1.w: attributes count
    float4 MorphWeights[2];
    float4 TextureScale; // xy: texCoords_0, zw: texCoords_1
    float4 TextureOffset; // xy: texCoords_0, zw: texCoords_1
    float2 TextureRotation; // x: texCoords_0, y: texCoords_1
    int VertexShaderOptions;
    float ZBias; // to reduce and eliminate z-fighting on track ballast. ZBias is 0 or 1
    
    float SignalLightIntensity;
};


static const float M_PI = 3.141592653589793;
static const float RECIPROCAL_PI = 0.31830988618;
static const float RECIPROCAL_PI2 = 0.15915494;
static const float MinRoughness = 0.04;
static const float MaxRoughness = 0.99; // at 1.0 the calculation becomes wrong, see MetalRoughSpheres

static const float FullBrightness = 1.0;
static const float ShadowBrightness = 0.5;

Texture2D    ImageTexture; // .s: linear RGBA, glTF (PBR): 8 bit sRGB + linear A
SamplerState ImageSampler;

Texture2D    OverlayTexture;
SamplerState OverlaySampler;

Texture2D    NormalTexture; // linear RGB
SamplerState NormalSampler;

Texture2D    EmissiveTexture; // 8 bit sRGB
SamplerState EmissiveSampler;

Texture2D    OcclusionTexture; // r = occlusion, can be combined with the MetallicRoughnessTexture
SamplerState OcclusionSampler;

Texture2D    MetallicRoughnessTexture; // g = roughness, b = metalness
SamplerState MetallicRoughnessSampler;

Texture2D    ClearcoatTexture;
SamplerState ClearcoatSampler;

Texture2D    ClearcoatRoughnessTexture;
SamplerState ClearcoatRoughnessSampler;

Texture2D    ClearcoatNormalTexture;
SamplerState ClearcoatNormalSampler;

Texture2D    SpecularTexture; // rgb: unused, a: specular factor in linear color space
SamplerState SpecularSampler;

Texture2D    SpecularColorTexture; // rgb: specular color in sRGB, a: unused
SamplerState SpecularColorSampler;

Texture2D    TerrainMaterialMapTexture;
SamplerState TerrainMaterialMapSampler;

Texture2D    TerrainMaterialNoiseTexture;
SamplerState TerrainMaterialNoiseSampler;

Texture2DArray ShadowMapArray;
SamplerState LinearClampSampler
{
    Filter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
    AddressW = Clamp;
};

const float EnvironmentTextureMipCount = 8;

TextureCube<float4> EnvironmentMapDaySpecularTexture;
TextureCube<float4> EnvironmentMapNightSpecularTexture;
Texture2D BrdfLutTexture;
Texture2D BonesTexture; // 4 channels of 32 bit float, containing the 4x4 matrix palette for skinned models
Texture2D LightsTexture; // 4 channels of 32 bit float, 3 pixels in a row containing 1 light source, row 0 is always the sun/moon.
                         // pixel 0 xyz: position, w: 1 / range
                         // pixel 1 xyz: direction (for point light = (0, 0, 0)), w: innerConeCos (in range 0-1: spot light; > 1: msts headlight; < 1: point or directional light)
                         // pixel 2 xyz: color pre-multiplied by intensity, w: outerConeCos (in range 0-1)

Texture2D WaterNormalTexture;
SamplerState WaterNormalSampler
{
    Filter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

Texture2D WaterBaseTexture;
SamplerState WaterBaseSampler
{
    Filter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

Texture2D WaterRoughnessTexture;
SamplerState WaterRoughnessSampler
{
    Filter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

Texture2D WaterDistortionTexture;
SamplerState WaterDistortionSampler
{
    Filter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

Texture2D WaterReflectionTexture;
SamplerState WaterReflectionSampler
{
    Filter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D TerrainPuddleTexture;
SamplerState TerrainPuddleSampler
{
    Filter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};
float2 TerrainPuddleWorldOffset;

Texture2D TerrainPuddleReflectionTexture;
SamplerState TerrainPuddleReflectionSampler
{
    Filter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

float4x4 TerrainPuddleReflectionViewProjection;
float TerrainPuddleReflectionEnabled;

float4x4 WaterReflectionViewProjection;
float4 WaterReflectionClipPlane;
float WaterReflectionClipEnabled;
float3 WaterReflectionViewerPos;
float WaterTime;
float3 WaterSunDirection;
float3 WaterSunColor;
float2 WaterFlowDirection;
float WaterFlowSpeed;
float WaterUvScale;
float WaterDistortionScale;
float WaterWaveDistortionScale;
float WaterNormalStrength;
float WaterReflectionEdgeFade;
float WaterReflectionBlurBase;
float WaterReflectionBlurRoughness;
float WaterBaseColorMix;
float WaterNoReflectionBrightness;
float WaterReflectionStrength;
float WaterReflectionFresnelStrength;
float WaterRoughnessBlurMix;
float WaterFresnelBias;
float WaterFresnelStrength;
float WaterFresnelPower;
float WaterSunGlintPower;
float WaterSunGlintStrength;
float WaterSunGlintRoughness;
float WaterAlpha;


////////////////////    V E R T E X   I N P U T S    ///////////////////////////

struct VERTEX_INPUT
{
	float4 Position  : POSITION;
	float2 TexCoords : TEXCOORD0;
	float3 Normal    : NORMAL;
	float4x4 Instance : TEXCOORD1;
};

struct VERTEX_INPUT_FOREST
{
	float4 Position  : POSITION;
	float2 TexCoords : TEXCOORD0;
	float3 Normal    : NORMAL;
};

struct VERTEX_INPUT_SIGNAL
{
	float4 Position  : POSITION;
	float2 TexCoords : TEXCOORD0;
	float4 Color     : COLOR0;
};

struct VERTEX_INPUT_TRANSFER
{
	float4 Position  : POSITION;
	float2 TexCoords : TEXCOORD0;
};

struct VERTEX_INPUT_NORMALMAP
{
	float4 Position    : POSITION;
	float2 TexCoords   : TEXCOORD0;
	float3 Normal      : NORMAL;
	float4 Tangent     : TANGENT;
	float2 TexCoordsPbr: TEXCOORD1;
	float4 Color       : COLOR0;
	float4x4 Instance  : TEXCOORD2;
};

struct VERTEX_INPUT_SKINNED
{
	float4 Position    : POSITION;
	float2 TexCoords   : TEXCOORD0;
	float3 Normal      : NORMAL;
    float4 Tangent     : TANGENT;
	float2 TexCoordsPbr: TEXCOORD1;
    int4   Joints      : BLENDINDICES0;
	float4 Weights     : BLENDWEIGHT0;
	float4 Color       : COLOR0;
	float4x4 Instance  : TEXCOORD2;
};

struct VERTEX_INPUT_MORPHED
{
	float4 Position    : POSITION;
	float2 TexCoords   : TEXCOORD0;
	float3 Normal      : NORMAL;
    float4 Tangent     : TANGENT;
	float2 TexCoordsPbr: TEXCOORD1;
    int4   Joints      : BLENDINDICES0;
	float4 Weights     : BLENDWEIGHT0;
	float4 Color       : COLOR0;
    float4 MorphTargets[8] : POSITION1;
};

////////////////////    V E R T E X   O U T P U T S    /////////////////////////

struct VERTEX_OUTPUT
{
	float4 Position     : POSITION;  // position x, y, z, w
	float4 Color        : COLOR0;    // color r, g, b, a
	float4 RelPosition  : TEXCOORD0; // rel position x, y, z; position z
	float4 TexCoords    : TEXCOORD1; // tex coords x, y; metallic-roughness tex coords z, w
	float4 Normal_Light : TEXCOORD2; // normal x, y, z; light dot
	float4 Shadow       : TEXCOORD3; // Level9_1<shadow map texture and depth x, y, z> Level9_3<abs position x, y, z, w>
	float  Fog          : TEXCOORD4; // fog fade
	float2 TerrainCoords : TEXCOORD5; // patch-local coordinates for procedural terrain
};

struct VERTEX_OUTPUT_PBR
{
	float4 Position     : POSITION;  // position x, y, z, w
	float4 Color        : COLOR0;    // color r, g, b, a
	float4 RelPosition  : TEXCOORD0; // rel position x, y, z; position z
	float4 TexCoords    : TEXCOORD1; // tex coords x, y; metallic-roughness tex coords z, w
	float4 Normal_Light : TEXCOORD2; // normal x, y, z; light dot
	float4 Shadow       : TEXCOORD3; // Level9_1<shadow map texture and depth x, y, z> Level9_3<abs position x, y, z, w>
    float4 Tangent      : TEXCOORD4; // normal map tangents xyz, fog w
    float3 Bitangent    : TEXCOORD5; // normal map bitangents
};

struct WATER_VERTEX_OUTPUT
{
    float4 Position : SV_POSITION;
    float2 TexCoords : TEXCOORD0;
    float3 WorldPosition : TEXCOORD1;
    float4 ReflectionPosition : TEXCOORD2;
    float4 Shadow : TEXCOORD3;
    float Fog : TEXCOORD4;
};

struct PIXEL_OUTPUT
{
    float4 Color : SV_Target0;
    float4 Bloom : SV_Target1;
};

////////////////////    V E R T E X   S H A D E R S    /////////////////////////

void _VSNormalProjection(in float3 InNormal, in float4x4 WorldTransform, inout float4 OutPosition, inout float4 OutRelPosition, inout float4 OutNormal_Light)
{
    float4 worldPosition = mul(OutPosition, WorldTransform);
	OutRelPosition.xyz = worldPosition.xyz - (WaterReflectionClipEnabled > 0.5 ? WaterReflectionViewerPos : ViewerPos.xyz);
	OutPosition = mul(mul(mul(OutPosition, WorldTransform), View), Projection);
	OutRelPosition.w = OutPosition.z;
	OutNormal_Light.xyz = normalize(mul(InNormal, (float3x3)WorldTransform).xyz);

    float3 sunDirection = LightsTexture.Load(int3(1, 0, 0)).xyz; // light[0] is always the sun/moon
    OutNormal_Light.w = dot(OutNormal_Light.xyz, sunDirection) * 0.5 + 0.5; // Normal lighting (range 0.0 - 1.0)
}

void _VSSignalProjection(uniform bool Glow, in VERTEX_INPUT_SIGNAL In, inout VERTEX_OUTPUT Out)
{
	// Project position, normal and copy texture coords
	float3 relPos = mul(In.Position, World).xyz - (WaterReflectionClipEnabled > 0.5 ? WaterReflectionViewerPos : ViewerPos.xyz);
	// Position 1.5cm in front of signal.
	In.Position.z += 0.015;
	if (Glow) {
		// Position glow a further 1.5cm in front of the light.
		In.Position.z += 0.015;
		// The glow around signal lights scales according to distance; there is a cut-off which controls when the glow
		// starts, a scaling factor which determines how quickly it expands (logarithmically), and ZBias is
		// an overall "glow power" control which determines the effectiveness of glow on any individual light. This is
		// used to have different glows in the day and night, and to prevent theatre boxes from glowing!
		const float GlowCutOffM = 100;
		const float GlowScalingFactor = 40;
		In.Position.xyz *= log(1 + max(0, length(relPos) - GlowCutOffM) / GlowScalingFactor) * ZBias;
	}
	Out.Position = mul(mul(mul(In.Position, World), View), Projection);
	Out.RelPosition.xyz = relPos;
	Out.RelPosition.w = Out.Position.z;
	Out.TexCoords.xy = In.TexCoords;
	Out.Color = In.Color;
}

void _VSTransferProjection(in VERTEX_INPUT_TRANSFER In, inout VERTEX_OUTPUT Out)
{
    float4 worldPosition = mul(In.Position, World);
    Out.RelPosition.xyz = worldPosition.xyz - (WaterReflectionClipEnabled > 0.5 ? WaterReflectionViewerPos : ViewerPos.xyz);
	Out.Position = mul(mul(mul(In.Position, World), View), Projection);
	Out.RelPosition.w = Out.Position.z;
	Out.TexCoords.xy = In.TexCoords;
	Out.Normal_Light.w = 1;
}

void _VSLightsAndShadows(in float4 InPosition, in float4x4 WorldTransform, in float distance, inout float fog, inout float4 shadow)
{
	// Fog fading
    float c = distance * ViewerPos.w;
    fog = saturate(1.0 - exp(-c * c));

	// Absolute position for shadow mapping
	shadow = mul(InPosition, WorldTransform);
}

void _VSRotateUV(inout float2 uv, float rotation)
{
    if (rotation == 0.0)
        return;
    
    float2 c = uv;
    float a = sin(rotation);
    float b = cos(rotation);

    uv = float2(c.x * b - c.y * a, c.x * a + c.y * b);
}

void _VSTransformUV(inout float4 texCoords)
{
    texCoords *= TextureScale;

    _VSRotateUV(texCoords.xy, TextureRotation.x);
    _VSRotateUV(texCoords.zw, TextureRotation.y);

    texCoords += TextureOffset;
}

float4x4 _VSBoneMatrix(int index)
{
    float4 row1 = BonesTexture.Load(int3(0, index, 0));
    float4 row2 = BonesTexture.Load(int3(1, index, 0));
    float4 row3 = BonesTexture.Load(int3(2, index, 0));
    float4 row4 = BonesTexture.Load(int3(3, index, 0));

    return float4x4(row1, row2, row3, row4);
}

float4x4 _VSSkinTransform(in int4 Joints, in float4 Weights)
{
    float4x4 skinTransform = (float4x4) 0;
    
    skinTransform += _VSBoneMatrix(Joints.x) * (float) Weights.x;
    skinTransform += _VSBoneMatrix(Joints.y) * (float) Weights.y;
    skinTransform += _VSBoneMatrix(Joints.z) * (float) Weights.z;
    skinTransform += _VSBoneMatrix(Joints.w) * (float) Weights.w;

    return skinTransform;
}

void _VSInstances(inout float4 Position, inout float3 Normal, in float4x4 Instance)
{
    if (determinant(Instance) != 0) {
        Position = mul(Position, transpose(Instance));
        Normal = mul(Normal, (float3x3)transpose(Instance));
    }
}

void _VSNormalMapTransform(in float4 Tangent, in float3 Normal, float4x4 WorldTransform, inout VERTEX_OUTPUT_PBR Out)
{
    Out.Tangent.xyz = mul(normalize(Tangent.xyz), (float3x3)WorldTransform).xyz;
    // Note: to be called after the normal map projection, so the Out.Normal_Light.xyz is already available:
    Out.Bitangent.xyz = cross(Out.Normal_Light.xyz, Out.Tangent.xyz) * Tangent.w;
}

float4 _VSUnpackUshort(float2 value)
{
    uint u1 = asuint(value.x);
    uint u2 = asuint(value.y);
    uint4 ushortUint;
    ushortUint.x = u1 & 0xFFFF;
    ushortUint.y = u1 >> 16;
    ushortUint.z = u2 & 0xFFFF;
    ushortUint.w = u2 >> 16;
    return float4(ushortUint);
}

float4 _VSUnpackSByte(float value)
{
    uint u = asuint(value);
    // Left shift moves the sign byte to the most significant bits,
    // then a signed int right shift performs the sign extension.
    int4 sbyteInt;
    sbyteInt.x = int(u << 24) >> 24;
    sbyteInt.y = int(u << 16) >> 24;
    sbyteInt.z = int(u << 8) >> 24;
    sbyteInt.w = int(u) >> 24;
    
    return float4(sbyteInt);
}

VERTEX_OUTPUT_PBR _VSPbr(float4 position, float3 normal, float4 tangent,
                        float2 texCoordsBase, float2 texCoordsPbr, float4 color,
                        int4 joints, float4 weights,
                        float4x4 instance, float4 morphTargets[8])
{
    // Workaround for the MonoGame limitation of not being able to supply these vertex attribute formats...
    if ((VertexShaderOptions & VERTEX_OPTION_NORM_SBYTE_POSITION) != 0u)
        position.xyz = max(_VSUnpackSByte(position.x).xyz / 127.0, -1.0);
    else if ((VertexShaderOptions & VERTEX_OPTION_NORM_USHORT_POSITION) != 0u)
        position.xyz = _VSUnpackUshort(position.xy).xyz / 65535.0;
    else if ((VertexShaderOptions & VERTEX_OPTION_INT_SBYTE_POSITION) != 0u)
        position.xyz = _VSUnpackSByte(position.x).xyz;
    else if ((VertexShaderOptions & VERTEX_OPTION_INT_USHORT_POSITION) != 0u)
        position.xyz = _VSUnpackUshort(position.xy).xyz;

    if ((VertexShaderOptions & VERTEX_OPTION_NORM_SBYTE_NORMAL) != 0u)
        normal.xyz = max(_VSUnpackSByte(normal.x).xyz / 127.0, -1.0);

    if ((VertexShaderOptions & VERTEX_OPTION_NORM_SBYTE_TANGENT) != 0u)
    {
        tangent = max(_VSUnpackSByte(tangent.x) / 127.0, -1.0);
        tangent.w = sign(tangent.w);
    }

    if ((VertexShaderOptions & VERTEX_OPTION_NORM_USHORT_WEIGHT) != 0u)
        weights = _VSUnpackUshort(weights.xy) / 65535.0;

    if ((VertexShaderOptions & VERTEX_OPTION_NORM_USHORT_COLOR) != 0u)
        color = _VSUnpackUshort(color.xy) / 65535.0;
    
    if ((VertexShaderOptions & VERTEX_OPTION_NORM_SBYTE_TEXCOORD) != 0u)
    {
        texCoordsBase = max(_VSUnpackSByte(texCoordsBase.x).xy / 127.0, -1.0);
        texCoordsPbr = max(_VSUnpackSByte(texCoordsPbr.x).xy / 127.0, -1.0);
    }
    else if ((VertexShaderOptions & VERTEX_OPTION_NORM_USHORT_TEXCOORD) != 0u)
    {
        float4 texCoords = _VSUnpackUshort(float2(texCoordsBase.x, texCoordsPbr.x)) / 65535.0;
        texCoordsBase = texCoords.xy;
        texCoordsPbr = texCoords.zw;
    }
    else if ((VertexShaderOptions & VERTEX_OPTION_INT_SBYTE_TEXCOORD) != 0u)
    {
        texCoordsBase = _VSUnpackSByte(texCoordsBase.x).xy;
        texCoordsPbr = _VSUnpackSByte(texCoordsPbr.x).xy;
    }
    else if ((VertexShaderOptions & VERTEX_OPTION_INT_USHORT_TEXCOORD) != 0u)
    {
        float4 texCoords = _VSUnpackUshort(float2(texCoordsBase.x, texCoordsPbr.x));
        texCoordsBase = texCoords.xy;
        texCoordsPbr = texCoords.zw;
    }

    VERTEX_OUTPUT_PBR Out = (VERTEX_OUTPUT_PBR) 0;

    _VSInstances(position, normal, instance);

    Out.Position = position;
    Out.Color = color;
    Out.TexCoords.xy = texCoordsBase;
    Out.TexCoords.zw = texCoordsPbr;
    _VSTransformUV(Out.TexCoords);

    int attrCount = MorphConfig[1].w;

    [unroll(8)]
    for (int i = 0; i < MorphConfig[1].z; i++)
    {
        float weight = MorphWeights[i / 4][i % 4];
        int offset = attrCount * i;

        if (MorphConfig[0].x != -1)
            Out.Position.xyz += morphTargets[offset + MorphConfig[0].x].xyz * weight;
        if (MorphConfig[0].y != -1)
            normal.xyz += morphTargets[offset + MorphConfig[0].y].xyz * weight;
        if (MorphConfig[0].z != -1)
            tangent.xyz += morphTargets[offset + MorphConfig[0].z].xyz * weight;
        if (MorphConfig[0].w != -1)
            Out.TexCoords.xy += morphTargets[offset + MorphConfig[0].w].xy * weight;
        if (MorphConfig[1].x != -1)
            Out.TexCoords.zw += morphTargets[offset + MorphConfig[1].x].xy * weight;
        if (MorphConfig[1].y != -1)
            Out.Color += morphTargets[offset + MorphConfig[1].y] * weight;
    }

    float4x4 worldTransform = World;
    if ((VertexShaderOptions & VERTEX_OPTION_HAS_SKIN) != 0u)
    {
        if ((VertexShaderOptions & VERTEX_OPTION_SKIN_JOINT_SINGLE) != 0u)
            worldTransform = _VSBoneMatrix(joints.x);
        else
            worldTransform = _VSSkinTransform(joints, weights);
    }

    _VSNormalProjection(normal, worldTransform, Out.Position, Out.RelPosition, Out.Normal_Light);
    _VSLightsAndShadows(position, worldTransform, length(Out.Position.xyz), Out.Tangent.w, Out.Shadow);

    _VSNormalMapTransform(tangent, normal, worldTransform, Out);

    Out.Position.z -= ZBias * saturate(texCoordsBase.x) / 1000;

    return Out;
}

VERTEX_OUTPUT_PBR VSPbrBaseColorMap(in VERTEX_INPUT In)
{
    return _VSPbr(In.Position, In.Normal, float4(0, 0, 0, 1), In.TexCoords, float2(0, 0), float4(1, 1, 1, 1), min16uint4(0, 0, 0, 0), float4(0, 0, 0, 0), In.Instance, (float4[8]) 0);
}

VERTEX_OUTPUT_PBR VSNormalMap(in VERTEX_INPUT_NORMALMAP In)
{
    return _VSPbr(In.Position, In.Normal, In.Tangent, In.TexCoords, In.TexCoordsPbr, In.Color, min16uint4(0, 0, 0, 0), float4(0, 0, 0, 0), In.Instance, (float4[8]) 0);
}

VERTEX_OUTPUT_PBR VSSkinned(in VERTEX_INPUT_SKINNED In)
{
    return _VSPbr(In.Position, In.Normal, In.Tangent, In.TexCoords, In.TexCoordsPbr, In.Color, In.Joints, In.Weights, In.Instance, (float4[8]) 0);
}

VERTEX_OUTPUT_PBR VSMorphing(in VERTEX_INPUT_MORPHED In)
{
    return _VSPbr(In.Position, In.Normal, In.Tangent, In.TexCoords, In.TexCoordsPbr, In.Color, In.Joints, In.Weights, (float4x4) 0, In.MorphTargets);
}

VERTEX_OUTPUT VSGeneral(in VERTEX_INPUT In)
{
    VERTEX_OUTPUT Out = (VERTEX_OUTPUT) 0;
	
    _VSInstances(In.Position, In.Normal, In.Instance);

    Out.Position = In.Position;
    _VSNormalProjection(In.Normal, World, Out.Position, Out.RelPosition, Out.Normal_Light);
    _VSLightsAndShadows(In.Position, World, length(Out.Position.xyz), Out.Fog, Out.Shadow);

    Out.Position.z -= ZBias * saturate(In.TexCoords.x) / 1000;
    Out.TexCoords.xy = In.TexCoords;

    return Out;
}

WATER_VERTEX_OUTPUT VSWater(in VERTEX_INPUT In)
{
    WATER_VERTEX_OUTPUT Out = (WATER_VERTEX_OUTPUT) 0;
    float4 position = In.Position;
    float3 normal = In.Normal;
    _VSInstances(position, normal, In.Instance);

    float4 worldPosition = mul(position, World);
    Out.Position = mul(mul(worldPosition, View), Projection);
    Out.WorldPosition = worldPosition.xyz;
    Out.ReflectionPosition = mul(worldPosition, WaterReflectionViewProjection);
    Out.TexCoords = In.TexCoords;
    _VSLightsAndShadows(position, World, length(Out.Position.xyz), Out.Fog, Out.Shadow);
    return Out;
}

VERTEX_OUTPUT VSTransfer(in VERTEX_INPUT_TRANSFER In)
{
	VERTEX_OUTPUT Out = (VERTEX_OUTPUT)0;
	_VSTransferProjection(In, Out);
	_VSLightsAndShadows(In.Position, World, length(Out.Position.xyz), Out.Fog, Out.Shadow);

	Out.Position.z -= ZBias * saturate(In.TexCoords.x) / 1000;

	return Out;
}

VERTEX_OUTPUT VSTerrain(in VERTEX_INPUT In)
{
	VERTEX_OUTPUT Out = (VERTEX_OUTPUT)0;
    Out.Position = In.Position;
	_VSNormalProjection(In.Normal, World, Out.Position, Out.RelPosition, Out.Normal_Light);
	_VSLightsAndShadows(In.Position, World, length(Out.Position.xyz), Out.Fog, Out.Shadow);
	Out.TexCoords.xy = In.TexCoords;
	return Out;
}

VERTEX_OUTPUT VSProceduralTerrain(in VERTEX_INPUT In)
{
	VERTEX_OUTPUT Out = VSTerrain(In);
	Out.TerrainCoords = In.Position.xz * TerrainMaterialData.x + 0.5;
	return Out;
}

VERTEX_OUTPUT VSForest(in VERTEX_INPUT_FOREST In)
{
	VERTEX_OUTPUT Out = (VERTEX_OUTPUT)0;

	// Start with the three vectors of the view.
	float3 upVector = float3(0, -1, 0); // This constant is also defined in Shareds.cs

	// Move the vertex left/right/up/down based on the normal values (tree size).
	float3 newPosition = In.Position.xyz;
	newPosition += (In.TexCoords.x - 0.5f) * SideVector * In.Normal.x;
	newPosition += (In.TexCoords.y - 1.0f) * upVector * In.Normal.y;
	In.Position = float4(newPosition, 1);

	// Project vertex with fixed w=1 and normal=eye.
	Out.Position = mul(mul(mul(In.Position, World), View), Projection);
    float4 worldPosition = mul(In.Position, World);
	Out.RelPosition.xyz = worldPosition.xyz - (WaterReflectionClipEnabled > 0.5 ? WaterReflectionViewerPos : ViewerPos.xyz);
	Out.RelPosition.w = Out.Position.z;
	Out.TexCoords.xy = In.TexCoords;
	Out.Normal_Light = EyeVector;

	_VSLightsAndShadows(In.Position, World, length(Out.Position.xyz), Out.Fog, Out.Shadow);

	return Out;
}

VERTEX_OUTPUT VSSignalLight(in VERTEX_INPUT_SIGNAL In)
{
	VERTEX_OUTPUT Out = (VERTEX_OUTPUT)0;
	_VSSignalProjection(false, In, Out);
	return Out;
}

VERTEX_OUTPUT VSSignalLightGlow(in VERTEX_INPUT_SIGNAL In)
{
	VERTEX_OUTPUT Out = (VERTEX_OUTPUT)0;
	_VSSignalProjection(true, In, Out);
	return Out;
}

////////////////////    P I X E L   S H A D E R S    ///////////////////////////

float pow4(float x)
{
    float x2 = x * x;
    return x2 * x2;
}

float pow5(float x)
{
    // x^5 = x * x^2 * x^2
    float x2 = x * x;
    float x4 = x2 * x2;
    return x4 * x;
}

float pow50(float x)
{
    // x^50 = x^(32+16+2) = x32 * x16 * x2
    float x2 = x * x;
    float x4 = x2 * x2;
    float x8 = x4 * x4;
    float x16 = x8 * x8;
    float x32 = x16 * x16;
    return x32 * x16 * x2;
}

// Gets the ambient light effect.
float _PSGetAmbientEffect(in VERTEX_OUTPUT In)
{
    float diffuse = (PixelShaderOptions & PIXEL_OPTION_UNLIT) ? 0.0 : 1.0;
	return In.Normal_Light.w * diffuse;
}

float3 _PSGetShadowEffectMoments(in VERTEX_OUTPUT In)
{
	float depth = In.RelPosition.w;
    
    uint index = 3;
    if (depth < ShadowMapLimit.x)
        index = 0;
    else if (depth < ShadowMapLimit.y)
        index = 1;
    else if (depth < ShadowMapLimit.z)
        index = 2;
    else if (depth >= ShadowMapLimit.w)
        return (float3)0;

    float3 pos = mul(In.Shadow, ShadowMatrices[index]).xyz;

    float2 uv = pos.xy;
    float2 dx = ddx(uv);
    float2 dy = ddy(uv);

    float2 moments = ShadowMapArray.SampleGrad(LinearClampSampler, float3(uv, index), dx, dy).xy;

    return float3(moments, pos.z);
}

#ifdef DEBUG_SHADOW_COLORS
void _PSApplyShadowColor(inout float3 Color, in VERTEX_OUTPUT In)
{
	float depth = In.RelPosition.w;
	if (depth < ShadowMapLimit.x) {
		Color.rgb *= 0.9;
		Color.r += 0.1;
	} else {
		if (depth < ShadowMapLimit.y) {
			Color.rgb *= 0.9;
			Color.g += 0.1;
		} else {
			if (depth < ShadowMapLimit.z) {
				Color.rgb *= 0.9;
				Color.b += 0.1;
			} else {
				if (depth < ShadowMapLimit.w) {
					Color.rgb *= 0.9;
					Color.rg += 0.1;
				}
			}
		}
	}
}
#endif

float _PSGetShadowEffect(uniform bool NormalLighting, in VERTEX_OUTPUT In)
{
	float3 moments = _PSGetShadowEffectMoments(In);
	float E_x2 = moments.y;
	float Ex_2 = moments.x * moments.x;
	float variance = max(E_x2 - Ex_2, 0.00005);
	float distance = moments.z - moments.x;
    float not_shadowed = step(distance, 0.00005);
    
	float p = pow50(variance / (variance + distance * distance));
    p = saturate((p - 0.2) / (1.0 - 0.2));
    
    float shadow = saturate(not_shadowed + p);
    float lightFactor = saturate(In.Normal_Light.w * 5.0 - 2.0);
    float finalMultiplier = lerp(1.0, lightFactor, NormalLighting);

    return shadow * finalMultiplier;
}

// Gets the overcast color.
float3 _PSGetOvercastColor(in float4 Color, in VERTEX_OUTPUT In)
{
	// Value used to determine equivalent grayscale color.
	const float3 LumCoeff = float3(0.2125, 0.7154, 0.0721);

	float intensity = dot(Color.rgb, LumCoeff);
	return lerp(intensity, Color.rgb, 0.8) * 0.5;
}

float3 _PSApplyMstsLights(in float3 diffuseColor, in VERTEX_OUTPUT In, float shadowFactor)
{
	float diffuseShadowFactor = lerp(ShadowBrightness, FullBrightness, saturate(shadowFactor));
	
	float3 n = In.Normal_Light.xyz;
	float3 v = normalize(-In.RelPosition.xyz);
    
    if ((PixelShaderOptions & PIXEL_OPTION_HAS_NORMALS) == 0)
        n = cross(ddx(In.RelPosition.xyz), ddy(In.RelPosition.xyz));
    n = normalize(n);

    float4 lightDirectionInner = LightsTexture.Load(int3(1, 0, 0));
    float4 lightColorOuter = LightsTexture.Load(int3(2, 0, 0));

	float3 diffuseContrib = (float3)0;
	float3 specContrib = (float3)0;
    float3 l = lightDirectionInner.xyz; // normalized point-to-light
	float attenuation = 1;

	[loop]
	for (int i = 0; i < NumLights; i++)
	{
        if (i > 0) // non-directional lights, only the light[0] is directional, the sun-moon
        {
            float4 lightPositionRangeRcp = LightsTexture.Load(int3(0, i, 0));
            lightDirectionInner = LightsTexture.Load(int3(1, i, 0));
            lightColorOuter = LightsTexture.Load(int3(2, i, 0));

            float3 pointToLight = lightPositionRangeRcp.xyz - In.Shadow.xyz; // In.Shadow.xyz is the absolute world position of the point
            float pointLightDistance = length(pointToLight);
            l = pointToLight / pointLightDistance; // normalize(pointToLight)
            attenuation = 1;
            if (lightDirectionInner.w > 1) // type is headlight
            {
                attenuation *= clamp(1 - pointLightDistance * lightPositionRangeRcp.w, 0, 1); // The pre-PBR headlight used linear range attenuation.
            }
            else
            {
                attenuation /= pow(pointLightDistance, 2); // The realistic range attenuation is inverse-squared.
                attenuation *= clamp(1 - pow4(pointLightDistance * lightPositionRangeRcp.w), 0, 1);
            }

            if (lightDirectionInner.w >= 0) // type is spot or headlight
                attenuation *= smoothstep(lightColorOuter.w, lightDirectionInner.w, dot(lightDirectionInner.xyz, l));
        
            // Light 0 is the sun, the shadow factors are needed only for that one. For other lights they do not apply, they no longer needed.
            shadowFactor = 1;
            diffuseShadowFactor = 1;
        }

        if (attenuation <= 0)
            continue;

        float3 intensity = lightColorOuter.xyz * attenuation;

        float NdotL = dot(n, l);
        if (lightDirectionInner.w > 1) // type is headlight
            NdotL = step(0, NdotL); // full lit pixels within the headlight's range everywhere.
        else
            NdotL = clamp(NdotL, 0.0, 1.0); // Use realistic lighting.
 
        float3 h = normalize(l + v);
        float NdotH = clamp(dot(n, h), 0.0, 1.0);

		diffuseContrib += intensity * NdotL * diffuseColor / M_PI * diffuseShadowFactor;
		specContrib += intensity * NdotL * LightingSpecular.y * pow(NdotH, LightingSpecular.x) * shadowFactor;
    }
	return diffuseContrib + specContrib;
}

// Applies distance fog to the pixel.
void _PSApplyFog(inout float3 Color, in VERTEX_OUTPUT In)
{
	Color = lerp(Color, Fog.rgb, In.Fog);
}

void _PSSceneryFade(inout float4 Color, in VERTEX_OUTPUT In)
{
	Color.a *= saturate((ZFar - length(In.RelPosition.xyz)) / 50);
}

float2 _PSUV(float4 inTexCoords, float texCoordsSelector)
{
    return lerp(inTexCoords.xy, inTexCoords.zw, texCoordsSelector);
}

float3 _PSGetNormal(in VERTEX_OUTPUT_PBR In, float normalScale, float3 normalSample, bool isBackFace, bool hasNormalTexture)
{
    float3 n = In.Normal_Light.xyz;
    if ((PixelShaderOptions & PIXEL_OPTION_HAS_NORMALS) == 0)
        n = cross(ddx(In.RelPosition.xyz), ddy(In.RelPosition.xyz));
    n = normalize(n);
    if (!hasNormalTexture)
    {
        if (isBackFace)
            n = -n;
        return n * normalScale;
    }
    
    float3 t = In.Tangent.xyz;
    float3 b = In.Bitangent.xyz;
    if ((PixelShaderOptions & PIXEL_OPTION_HAS_TANGENTS) == 0)
    {
        float3 pos_dx = ddx(In.RelPosition.xyz);
        float3 pos_dy = ddy(In.RelPosition.xyz);
        float2 tex_dx = ddx(In.TexCoords.xy);
        float2 tex_dy = ddy(In.TexCoords.xy);

        if (isBackFace)
        {
            pos_dy = -pos_dy;
            tex_dy = -tex_dy;
        }

        float det = tex_dx.x * tex_dy.y - tex_dy.x * tex_dx.y;

        t = (tex_dy.y * pos_dx - tex_dx.y * pos_dy) / det;
        t = t - n * dot(n, t);
        b = sign(det) * cross(n, t);
    }
    t = normalize(t);
    b = normalize(b);
    
    float3x3 tbn = float3x3(t, b, n);
    
    float3 tangentNormal = normalSample * 2.0 - 1.0;
    tangentNormal.y *= (PixelShaderOptions & PIXEL_OPTION_REVERSED_NORMAL_MAP) ? -1.0 : 1.0;
    tangentNormal.z = sqrt(saturate(1.0 - dot(tangentNormal.xy, tangentNormal.xy)));
    tangentNormal.xy *= normalScale;

    n = mul(tangentNormal, tbn);
    if (isBackFace)
    {
        n = -n;
    }
    return normalize(n);
}

float2 _PSCartesianToPolar(float3 n)
{
	float2 uv;
	uv.x = atan2(n.z, n.x) * RECIPROCAL_PI2 + 0.5;
	uv.y = -asin(n.y) * RECIPROCAL_PI + 0.5;
	return uv;
}

float3 _PSSrgbToLinear(float3 color)
{
	return pow(color.rgb, 2.2);
}

float3 _PSLinearToSrgb(float3 color)
{
	return pow(color.rgb, 1.0 / 2.2);
}

float3 _PSRgbdToLinear(float4 value)
{
    return value.xyz / max(value.w, 0.0001);
}

float3 _PSGetIBLSpecular(float3 specularColor, float NdotV, float perceptualRoughness, float3 reflection)
{
	float2 val = float2(NdotV, 1.0 - perceptualRoughness);
    float3 brdf = BrdfLutTexture.Sample(LinearClampSampler, val).rgb;

    float lod = perceptualRoughness * EnvironmentTextureMipCount;
    float3 specularLight;

    if (Overcast.z >= 0.999)
    {
        specularLight = EnvironmentMapDaySpecularTexture.SampleLevel(LinearClampSampler, reflection, lod).rgb;
    }
    else if (Overcast.z <= 0.001)
    {
        specularLight = EnvironmentMapNightSpecularTexture.SampleLevel(LinearClampSampler, reflection, lod).rgb;
    }
    else
    {
        float3 specularLightDay = EnvironmentMapDaySpecularTexture.SampleLevel(LinearClampSampler, reflection, lod).rgb;
        float3 specularLightNight = EnvironmentMapNightSpecularTexture.SampleLevel(LinearClampSampler, reflection, lod).rgb;
        specularLight = lerp(specularLightNight, specularLightDay, Overcast.z);
    }

	return specularLight * (specularColor * brdf.x + brdf.y);
}

float3 _PSGetIBLDiffuseIrradiance(float3 n)
{
    float4 n4 = float4(n, 1.0);

    float3 irradiance;
    irradiance.r = dot(n4, mul(ShRed, n4));
    irradiance.g = dot(n4, mul(ShGreen, n4));
    irradiance.b = dot(n4, mul(ShBlue, n4));

    return max(irradiance, 0.0);
}

void _PSApplyWaterReflectionClip(float3 worldPosition)
{
	if (WaterReflectionClipEnabled > 0.5)
	    clip(dot(float4(worldPosition, 1), WaterReflectionClipPlane));
}

float3 _PSGetViewerPosition()
{
    return WaterReflectionClipEnabled > 0.5 ? WaterReflectionViewerPos : ViewerPos.xyz;
}

float3 _PSApplyTerrainPuddles(float3 color, in VERTEX_OUTPUT In)
{
    if (TerrainPuddleWetness <= 0 || WaterReflectionClipEnabled > 0.5)
        return color;

    float distanceSquared = dot(In.RelPosition.xyz, In.RelPosition.xyz);
    const float puddleFadeStart = 200.0;
    const float puddleRenderDistance = 500.0;
    if (distanceSquared >= puddleRenderDistance * puddleRenderDistance)
        return color;

    float3 normal = normalize(In.Normal_Light.xyz);
    float levelness = smoothstep(0.96, 0.995, normal.y);
    if (levelness <= 0)
        return color;

    float2 puddleMapPosition = In.RelPosition.xz + _PSGetViewerPosition().xz + TerrainPuddleWorldOffset;
    float puddleMask = 1.0 - TerrainPuddleTexture.Sample(TerrainPuddleSampler, puddleMapPosition * 0.02).r;
    float distanceFade = 1.0 - smoothstep(puddleFadeStart * puddleFadeStart,
        puddleRenderDistance * puddleRenderDistance, distanceSquared);
    float wetness = TerrainPuddleWetness * levelness * puddleMask * distanceFade;
    color *= lerp(1.0, 0.68, wetness);

    float3 viewDirection = normalize(-In.RelPosition.xyz);
    float3 reflectionDirection = normalize(reflect(-viewDirection, normal));
    float nDotV = saturate(dot(normal, viewDirection));
    float3 environmentReflection = _PSGetIBLSpecular(float3(0.14, 0.14, 0.14),
        nDotV, 0.22, reflectionDirection);
    color += environmentReflection * wetness * 1.5;

    const float puddleSceneReflectionDistance = 200.0;
    if (TerrainPuddleReflectionEnabled > 0.5 &&
        distanceSquared < puddleSceneReflectionDistance * puddleSceneReflectionDistance)
    {
        float3 puddleWorldPosition = In.RelPosition.xyz + ViewerPos.xyz;
        float4 reflectionPosition = mul(float4(puddleWorldPosition, 1), TerrainPuddleReflectionViewProjection);
        float reflectionW = max(reflectionPosition.w, 0.0001);
        float2 reflectionUV = float2(reflectionPosition.x / reflectionW * 0.5 + 0.5,
            -reflectionPosition.y / reflectionW * 0.5 + 0.5);
        reflectionUV += (TerrainPuddleTexture.Sample(TerrainPuddleSampler, puddleMapPosition * 0.004).gb - 0.5) * 0.008;
        float2 reflectionEdgeFade = smoothstep(0.0, 0.04, reflectionUV) *
            (1.0 - smoothstep(0.96, 1.0, reflectionUV));
        float reflectionInBounds = step(0.0001, reflectionPosition.w) *
            reflectionEdgeFade.x * reflectionEdgeFade.y;
        float3 sceneReflection = TerrainPuddleReflectionTexture.Sample(
            TerrainPuddleReflectionSampler, saturate(reflectionUV)).rgb;
        color = lerp(color, sceneReflection, wetness * reflectionInBounds * 0.72);
    }

    float3 sunDirection = normalize(LightsTexture.Load(int3(1, 0, 0)).xyz);
    float3 halfVector = normalize(viewDirection + sunDirection);
    float3 sunColor = LightsTexture.Load(int3(2, 0, 0)).rgb;
    color += sunColor * pow(saturate(dot(normal, halfVector)), 32) * wetness * 1.5;
    return color;
}

PIXEL_OUTPUT PSImage(uniform bool ClampTexCoords, in VERTEX_OUTPUT In)
{
	_PSApplyWaterReflectionClip(In.RelPosition.xyz + _PSGetViewerPosition());
	float4 Color = ImageTexture.Sample(ImageSampler, In.TexCoords.xy);

	// Do we still need this?
	if (ClampTexCoords) {
		// We need to clamp the rendering to within the [0..1] range only.
		if (saturate(In.TexCoords.x) != In.TexCoords.x || saturate(In.TexCoords.y) != In.TexCoords.y) {
			Color.a = 0;
		}
	}

	// Alpha testing:
	clip(Color.a - ReferenceAlpha);
	
	float shadowFactor = _PSGetShadowEffect(true, In);
	
	// Ambient and shadow effects apply first; night-time textures cancel out all normal lighting.
    float3 litColor = Color.rgb * lerp(ShadowBrightness, FullBrightness, saturate(_PSGetAmbientEffect(In) * shadowFactor + (PixelShaderOptions & PIXEL_OPTION_MSTS_IS_NIGHT)));
	// Specular effect next.
	// 
	// Overcast blanks out ambient, shadow and specular effects (so use original Color).
	litColor = lerp(litColor, _PSGetOvercastColor(Color, In), Overcast.x);
	// Night-time darkens everything, except night-time textures.
	litColor *= NightColorModifier;
	// Headlights effect use original Color.
	litColor += _PSApplyMstsLights(Color.rgb, In, shadowFactor);
	// And fogging is last.
	_PSApplyFog(litColor, In);
	_PSSceneryFade(Color, In);
#ifdef DEBUG_SHADOW_COLORS
	_PSApplyShadowColor(litColor, In);
#endif
    
    PIXEL_OUTPUT Out;
    Out.Color = float4(litColor, Color.a);
    Out.Bloom = float4(0, 0, 0, 1);
	return Out;
}

PIXEL_OUTPUT PSImageNoClamp(in VERTEX_OUTPUT In)
{
    return PSImage(false, In);
}

PIXEL_OUTPUT PSImageClamp(in VERTEX_OUTPUT In)
{
    return PSImage(true, In);
}

PIXEL_OUTPUT PSPbr(in VERTEX_OUTPUT_PBR In, bool isBackFace : SV_IsFrontFace)
{
    _PSApplyWaterReflectionClip(In.RelPosition.xyz + _PSGetViewerPosition());
    // We get isBackFace from SV_isFrontFace

	// This is for being able to call the original functions for the ambient lighting:
	VERTEX_OUTPUT InGeneral = (VERTEX_OUTPUT)0;
	InGeneral.Position = In.Position;
	InGeneral.Color = In.Color;
	InGeneral.RelPosition = In.RelPosition;
	InGeneral.TexCoords = In.TexCoords;
	InGeneral.Normal_Light = In.Normal_Light;
	InGeneral.Shadow = In.Shadow;
	InGeneral.Fog = In.Tangent.w;

    float4 Color = ImageTexture.Sample(ImageSampler, _PSUV(In.TexCoords, TextureCoordinates1.x));
	// Apply the linear multipliers.
	Color *= In.Color * BaseColorFactor;
	// Alpha testing. Without the > 0 check glithches appear.
	if (ReferenceAlpha > 0 && ReferenceAlpha > Color.a)
		discard;
	
	///////////////////////
	// Contributions from the OpenRails environment:
	_PSSceneryFade(Color, InGeneral);
	float fade = Color.a;
	///////////////////////
	
    float3 litColor;
    float3 emissiveContrib = float3(0, 0, 0);

    [branch]
    if ((PixelShaderOptions & PIXEL_OPTION_UNLIT) != 0)
    {
    	// Unlit material
        litColor = Color.rgb;
    }
    else
    {
        // Diffuse material
        litColor = (float3) 0;

        // Metallic-roughness
        float occlusion = 1;
        float metallic = 1;
        float roughness = 1;
        
        [branch]
        if (TextureCoordinates3.w == 0)
        {
            if (OcclusionFactor.x > 0)
                occlusion = OcclusionTexture.Sample(OcclusionSampler, _PSUV(In.TexCoords, TextureCoordinates2.w)).r;

            if (OcclusionFactor.y > 0 || OcclusionFactor.z > 0)
            {
                float3 orm = MetallicRoughnessTexture.Sample(MetallicRoughnessSampler, _PSUV(In.TexCoords, TextureCoordinates1.y)).rgb;
                roughness = orm.g;
                metallic = orm.b;
            }
        }
        else if (TextureCoordinates3.w == 1 || TextureCoordinates3.w == 3 || TextureCoordinates3.w == 4 || TextureCoordinates3.w == 5)
        {
            float3 orm = MetallicRoughnessTexture.Sample(MetallicRoughnessSampler, _PSUV(In.TexCoords, TextureCoordinates1.y)).rgb;
            if (TextureCoordinates3.w == 3 || TextureCoordinates3.w == 5)
            {
                occlusion = orm.r;
                roughness = orm.g;
                metallic = orm.b;
            }
            else
            {
                roughness = orm.r;
                metallic = orm.g;
                occlusion = orm.b;
            }
        }
        else if (TextureCoordinates3.w == 2)
        {
            float4 nrm = NormalTexture.Sample(NormalSampler, _PSUV(In.TexCoords, TextureCoordinates1.z));
            roughness = nrm.b;
            metallic = nrm.a;
            occlusion = OcclusionTexture.Sample(OcclusionSampler, _PSUV(In.TexCoords, TextureCoordinates2.w)).r;
        }

        float perceptualRoughness = clamp(roughness * OcclusionFactor.y, MinRoughness, MaxRoughness);
        float alphaRoughness = perceptualRoughness * perceptualRoughness;
        float roughnessSq = alphaRoughness * alphaRoughness;
	
        metallic = clamp(metallic * OcclusionFactor.z, 0.0, 1.0);

        float3 diffuseColor = Color.rgb;
        diffuseColor *= 1.0 - metallic;

        bool hasNormalTexture = TextureCoordinates1.z != -1;
        float3 normalSample = (float3) 0;
        if (hasNormalTexture)
            normalSample = NormalTexture.Sample(NormalSampler, _PSUV(In.TexCoords, TextureCoordinates1.z)).rgb;
        
        float3 n = _PSGetNormal(In, OcclusionFactor.w, normalSample, isBackFace, hasNormalTexture);
        float3 v = normalize(-In.RelPosition.xyz);

        float NdotV = abs(dot(n, v)) + 0.001;

        float3 reflection = normalize(reflect(-v, n));

        float3 f0 = (float3) 0;
        float3 f90 = (float3) 1.0;
        float3 specularEnvironmentR0 = (float3) 0;
        float3 specularEnvironmentR90 = (float3) 1.0;
        
        [branch]
        if (SpecularFactor.w > 0 || metallic > 0)
        {
#ifdef IOR_SPECULAR
            float specularFactor = SpecularFactor.w;
            specularFactor *= SpecularTexture.Sample(SpecularSampler, _PSUV(In.TexCoords, TextureCoordinates3.x)).a;

            float3 specularColorFactor = SpecularFactor.xyz;
            specularColorFactor *= SpecularColorTexture.Sample(SpecularColorSampler, _PSUV(In.TexCoords, TextureCoordinates3.y)).rgb;

            f0 = min((float3) EmissiveIorFactor.w * specularColorFactor, (float3) 1.0) * specularFactor;
#else
            f0 = (float3) 0.04; // (float3)(pow((ior - 1) / (ior + 1), 2)) = (float3)0.04, if ior = 1.5
#endif
            float3 specularColor = lerp(f0, Color.rgb, metallic);

            float reflectance = max(max(specularColor.r, specularColor.g), specularColor.b);
            float reflectance90 = clamp(reflectance * 25.0, 0.0, 1.0);
            specularEnvironmentR0 = specularColor.rgb;
            specularEnvironmentR90 = float3(1.0, 1.0, 1.0) * reflectance90;
 
            litColor = _PSGetIBLSpecular(specularColor, NdotV, perceptualRoughness, reflection);
        }

        diffuseColor *= f90 - f0;

        litColor += diffuseColor * _PSGetIBLDiffuseIrradiance(n);
        litColor *= Overcast.y;
        
        // Occlusion doesn't apply to lights, so do it in advance
        litColor = lerp(litColor, litColor * occlusion, OcclusionFactor.x);

#ifdef CLEARCOAT
        float3 clearcoat = (float3) 0;
        float clearcoatRoughnessSq = 0;
        float3 clearcoatF0 = (float3) 0.04; // (float3)(pow((ior - 1) / (ior + 1), 2)) = (float3)0.04, if ior = 1.5
        float3 clearcoatNormal = n;
        float clearcoatNdotV = NdotV;
        float clearcoatFactor = ClearcoatFactor;

        [branch]
        if (ClearcoatFactor > 0)
        {
            clearcoatFactor *= ClearcoatTexture.Sample(ClearcoatSampler, _PSUV(In.TexCoords, TextureCoordinates2.x)).r;

	        // TODO: implement clearcoat texturepacking for being able to check whether these two textures are the same
            float clearcoatRoughness = ClearcoatRoughnessTexture.Sample(ClearcoatRoughnessSampler, _PSUV(In.TexCoords, TextureCoordinates2.y)).g;
            clearcoatRoughness = clamp(clearcoatRoughness * ClearcoatRoughnessFactor, 0.0, 1.0);

            float clearcoatAlphaRoughness = clearcoatRoughness * clearcoatRoughness;
            clearcoatRoughnessSq = clearcoatAlphaRoughness * clearcoatAlphaRoughness;

            // TODO: implement clearcoat texturepacking for being able to check whether the clearcoat normal is the same as the base normal
            bool hasClearcoatNormalTexture = TextureCoordinates2.z != -1;
            float3 clearcoatNormalSample = (float3) 0;
            if (hasClearcoatNormalTexture)
                clearcoatNormalSample = ClearcoatNormalTexture.Sample(ClearcoatNormalSampler, _PSUV(In.TexCoords, TextureCoordinates2.z)).rgb;

            clearcoatNormal = _PSGetNormal(In, ClearcoatNormalScale, clearcoatNormalSample, isBackFace, hasClearcoatNormalTexture);
            clearcoatNdotV = abs(dot(clearcoatNormal, v)) + 0.001;

            float3 Fr = max((float3) (1.0 - clearcoatRoughness), f0) - f0;
            float3 k_S = f0 + Fr * pow5(1.0 - clearcoatNdotV);

            float3 clearcoatReflection = normalize(reflect(-v, clearcoatNormal));
            clearcoat = _PSGetIBLSpecular(k_S, clearcoatNdotV, clearcoatRoughness, clearcoatReflection);
            clearcoat = lerp(clearcoat, clearcoat * occlusion, OcclusionFactor.x);
        }
#endif

        ///////////////////////
        // Contributions from the OpenRails environment:
        float shadowFactor = _PSGetShadowEffect(true, InGeneral);
        float diffuseShadowFactor = lerp(ShadowBrightness, FullBrightness, saturate(shadowFactor));
        ///////////////////////

        float4 lightDirectionInner = LightsTexture.Load(int3(1, 0, 0));
        float4 lightColorOuter = LightsTexture.Load(int3(2, 0, 0));

        float3 diffuseContrib = (float3) 0;
        float3 specContrib = (float3) 0;
        float fPow = 0;
        float3 F = (float3) 0;
        float3 l = lightDirectionInner.xyz; // normalized point-to-light
        float attenuation = 1;

	    [loop]
        for (int i = 0; i < NumLights; i++)
        {
            if (i > 0) // non-directional lights, only the light[0] is directional, the sun-moon
            {
                float4 lightPositionRangeRcp = LightsTexture.Load(int3(0, i, 0));
                lightDirectionInner = LightsTexture.Load(int3(1, i, 0));
                lightColorOuter = LightsTexture.Load(int3(2, i, 0));

                float3 pointToLight = lightPositionRangeRcp.xyz - In.Shadow.xyz; // In.Shadow.xyz is the absolute world position of the point
                float pointLightDistance = length(pointToLight);
                l = pointToLight / pointLightDistance; // normalize(pointToLight)
                attenuation = 1;
                if (lightDirectionInner.w > 1) // type is headlight
                {
                    attenuation *= clamp(1 - pointLightDistance * lightPositionRangeRcp.w, 0, 1); // The pre-PBR headlight used linear range attenuation.
                }
                else
                {
                    attenuation /= pow(pointLightDistance, 2); // The realistic range attenuation is inverse-squared.
                    attenuation *= clamp(1 - pow4(pointLightDistance * lightPositionRangeRcp.w), 0, 1);
                }

                if (lightDirectionInner.w >= 0) // type is spot or headlight
                    attenuation *= smoothstep(lightColorOuter.w, lightDirectionInner.w, dot(lightDirectionInner.xyz, l));

                // Light 0 is the sun, the shadow factors are needed only for that one. For other lights they do not apply, they no longer needed.
                shadowFactor = 1;
                diffuseShadowFactor = 1;
            }
            
            if (attenuation <= 0)
                continue;

            float3 intensity = lightColorOuter.xyz * attenuation;
                
            float NdotL = dot(n, l);
            if (lightDirectionInner.w > 1) // type is headlight
                NdotL = step(0, NdotL); // full lit pixels within the headlight's range everywhere.
            else
                NdotL = clamp(NdotL, 0.001, 1.0); // Use realistic lighting.
            
            if (NdotL <= 0.001 && NdotV <= 0.001)
                continue;

            float3 h = normalize(l + v);

            float NdotH = clamp(dot(n, h), 0.0, 1.0);
            float LdotH = clamp(dot(l, h), 0.0, 1.0);
            float VdotH = clamp(dot(v, h), 0.0, 1.0);

            fPow = pow5(clamp(1.0 - VdotH, 0.0, 1.0));
            F = specularEnvironmentR0 + (specularEnvironmentR90 - specularEnvironmentR0) * fPow;

            float attenuationL = 2.0 * NdotL / (NdotL + sqrt(roughnessSq + (1.0 - roughnessSq) * (NdotL * NdotL)));
            float attenuationV = 2.0 * NdotV / (NdotV + sqrt(roughnessSq + (1.0 - roughnessSq) * (NdotV * NdotV)));
            float G = attenuationL * attenuationV;

            float f = (NdotH * roughnessSq - NdotH) * NdotH + 1.0;
            float D = roughnessSq / (M_PI * f * f);

            specContrib += intensity * NdotL * F * G * D / (4.0 * NdotL * NdotV + 0.0001) * shadowFactor;
            diffuseContrib += intensity * NdotL * (1.0 - F) * diffuseColor / M_PI * diffuseShadowFactor;

#ifdef CLEARCOAT
            [branch]
            if (ClearcoatFactor > 0)
            {
                float clearcoatNdotL = clamp(dot(clearcoatNormal, l), 0.001, 1.0);
                float clearcoatNdotH = clamp(dot(clearcoatNormal, h), 0.0, 1.0);

                F = clearcoatF0 + (f90 - clearcoatF0) * fPow;

                float attenuationL = 2.0 * clearcoatNdotL / (clearcoatNdotL + sqrt(clearcoatRoughnessSq + (1.0 - clearcoatRoughnessSq) * (clearcoatNdotL * clearcoatNdotL)));
                float attenuationV = 2.0 * clearcoatNdotV / (clearcoatNdotV + sqrt(clearcoatRoughnessSq + (1.0 - clearcoatRoughnessSq) * (clearcoatNdotV * clearcoatNdotV)));
                float G = attenuationL * attenuationV;

                float f = (clearcoatNdotH * clearcoatRoughnessSq - clearcoatNdotH) * clearcoatNdotH + 1.0;
                float D = clearcoatRoughnessSq / (M_PI * f * f);

                clearcoat += intensity * clearcoatNdotL * F * G * D / (4.0 * clearcoatNdotL * clearcoatNdotV) * shadowFactor;
            }
#endif
        }
        [branch]
        if (any(EmissiveIorFactor.xyz))
            emissiveContrib = EmissiveTexture.Sample(EmissiveSampler, _PSUV(In.TexCoords, TextureCoordinates1.w)).rgb * EmissiveIorFactor.xyz;

        litColor += diffuseContrib + specContrib + emissiveContrib;

#ifdef CLEARCOAT
        [branch]
        if (ClearcoatFactor > 0)
        {
            float3 clearcoatF = clearcoatF0 + (f90 - clearcoatF0) * pow5(clamp(1.0 - clearcoatNdotV, 0.0, 1.0));
            litColor = litColor * (1.0 - clearcoatF * clearcoatFactor) + clearcoat * clearcoatFactor;
        }
#endif

    }

	// And fogging is last.
    litColor = lerp(litColor, FogPbr.rgb, InGeneral.Fog);

#ifdef DEBUG_SHADOW_COLORS
	_PSApplyShadowColor(litColor, InGeneral);
#endif

	litColor = _PSLinearToSrgb(litColor);

    PIXEL_OUTPUT Out;
    Out.Color = float4(litColor, fade);
    Out.Bloom = float4(emissiveContrib, 1);
	return Out;
}

PIXEL_OUTPUT PSVegetation(in VERTEX_OUTPUT In)
{
	_PSApplyWaterReflectionClip(In.RelPosition.xyz + _PSGetViewerPosition());
	float4 Color = ImageTexture.Sample(ImageSampler, In.TexCoords.xy);
    // Alpha testing:
    clip(Color.a - ReferenceAlpha);
	// Ambient effect applies first; no shadow effect for vegetation; night-time textures cancel out all normal lighting.
	float3 litColor = Color.rgb * VegetationAmbientModifier;
	// No specular effect for vegetation.
	// Overcast blanks out ambient, shadow and specular effects (so use original Color).
	litColor = lerp(litColor, _PSGetOvercastColor(Color, In), Overcast.x);
	// Night-time darkens everything, except night-time textures.
	litColor *= NightColorModifier;
	// Headlights effect use original Color.
	litColor += _PSApplyMstsLights(Color.rgb, In, 1);
	// And fogging is last.
	_PSApplyFog(litColor, In);
	_PSSceneryFade(Color, In);

    PIXEL_OUTPUT Out;
    Out.Color = float4(litColor, Color.a);
    Out.Bloom = float4(0, 0, 0, 1);
    return Out;
}

PIXEL_OUTPUT PSTerrain(in VERTEX_OUTPUT In)
{
    _PSApplyWaterReflectionClip(In.RelPosition.xyz + _PSGetViewerPosition());
    float4 Color = ImageTexture.Sample(ImageSampler, In.TexCoords.xy);
	// Ambient and shadow effects apply first; night-time textures cancel out all normal lighting.
    float3 litColor = Color.rgb * lerp(ShadowBrightness, FullBrightness, saturate(_PSGetAmbientEffect(In) * _PSGetShadowEffect(true, In) + (PixelShaderOptions & PIXEL_OPTION_MSTS_IS_NIGHT)));
	// No specular effect for terrain.
	// Overcast blanks out ambient, shadow and specular effects (so use original Color).
	litColor = lerp(litColor, _PSGetOvercastColor(Color, In), Overcast.x);
	// Night-time darkens everything, except night-time textures.
	litColor *= NightColorModifier;
	// Overlay image for terrain.
	litColor.rgb *= OverlayTexture.Sample(OverlaySampler, In.TexCoords.xy * OverlayScale).rgb * 2;
	// Headlights effect use original Color.
	litColor += _PSApplyMstsLights(Color.rgb, In, _PSGetShadowEffect(true, In));
    litColor = _PSApplyTerrainPuddles(litColor, In);
	// And fogging is last.
	_PSApplyFog(litColor, In);
	_PSSceneryFade(Color, In);
#ifdef DEBUG_SHADOW_COLORS
	_PSApplyShadowColor(litColor, In);
#endif

    PIXEL_OUTPUT Out;
    Out.Color = float4(litColor, Color.a);
    Out.Bloom = float4(0, 0, 0, 1);
    return Out;
}

bool _PSSameTerrainMaterial(float a, float b)
{
	return abs(a - b) < (0.5 / 255.0);
}

float _PSSelectTerrainMaterial(float2 patchCoords)
{
	float MapSide = TerrainMaterialMapSide;
	float2 mapCoords = saturate(patchCoords) * TerrainMaterialData.y + TerrainMaterialData.zw;
	float2 mapPosition = clamp(mapCoords * MapSide, 0.0, MapSide);
	float2 cell = floor(mapPosition - 0.5);
	float2 fraction = mapPosition - 0.5 - cell;
	float2 texel = 1.0 / MapSide;

	float4 ids;
	ids.x = TerrainMaterialMapTexture.Sample(TerrainMaterialMapSampler, (cell + float2(0.5, 0.5)) * texel).a;
	ids.y = TerrainMaterialMapTexture.Sample(TerrainMaterialMapSampler, (cell + float2(1.5, 0.5)) * texel).a;
	ids.z = TerrainMaterialMapTexture.Sample(TerrainMaterialMapSampler, (cell + float2(0.5, 1.5)) * texel).a;
	ids.w = TerrainMaterialMapTexture.Sample(TerrainMaterialMapSampler, (cell + float2(1.5, 1.5)) * texel).a;
	float4 weights = float4(
		(1.0 - fraction.x) * (1.0 - fraction.y),
		fraction.x * (1.0 - fraction.y),
		(1.0 - fraction.x) * fraction.y,
		fraction.x * fraction.y);

	// The texture stores the high byte of TSRE's deterministic 32-bit hash.
	float probability = (TerrainMaterialNoiseTexture.Sample(TerrainMaterialNoiseSampler, patchCoords).a * 255.0 + 0.5) / 256.0;
	float support = weights.x;
	if (_PSSameTerrainMaterial(ids.y, ids.x)) support += weights.y;
	if (_PSSameTerrainMaterial(ids.z, ids.x)) support += weights.z;
	if (_PSSameTerrainMaterial(ids.w, ids.x)) support += weights.w;
	if (probability < support) return ids.x;
	probability -= support;

	if (!_PSSameTerrainMaterial(ids.y, ids.x)) {
		support = weights.y;
		if (_PSSameTerrainMaterial(ids.z, ids.y)) support += weights.z;
		if (_PSSameTerrainMaterial(ids.w, ids.y)) support += weights.w;
		if (probability < support) return ids.y;
		probability -= support;
	}
	if (!_PSSameTerrainMaterial(ids.z, ids.x) && !_PSSameTerrainMaterial(ids.z, ids.y)) {
		support = weights.z;
		if (_PSSameTerrainMaterial(ids.w, ids.z)) support += weights.w;
		if (probability < support) return ids.z;
	}
	return ids.w;
}

PIXEL_OUTPUT _PSProceduralTerrainColor(in VERTEX_OUTPUT In)
{
	float4 Color = ImageTexture.Sample(ImageSampler, In.TerrainCoords);
	float3 litColor = Color.rgb * lerp(ShadowBrightness, FullBrightness,
		saturate(_PSGetAmbientEffect(In) * _PSGetShadowEffect(true, In) + (PixelShaderOptions & PIXEL_OPTION_MSTS_IS_NIGHT)));
	litColor = lerp(litColor, _PSGetOvercastColor(Color, In), Overcast.x);
	litColor *= NightColorModifier;
	litColor.rgb *= OverlayTexture.Sample(OverlaySampler, In.TerrainCoords * OverlayScale).rgb * 2;
	litColor += _PSApplyMstsLights(Color.rgb, In, _PSGetShadowEffect(true, In));
    litColor = _PSApplyTerrainPuddles(litColor, In);
	_PSApplyFog(litColor, In);
	_PSSceneryFade(Color, In);
#ifdef DEBUG_SHADOW_COLORS
	_PSApplyShadowColor(litColor, In);
#endif

	PIXEL_OUTPUT Out;
	Out.Color = float4(litColor, Color.a);
	Out.Bloom = float4(0, 0, 0, 1);
	return Out;
}

PIXEL_OUTPUT PSProceduralTerrain(in VERTEX_OUTPUT In)
{
    _PSApplyWaterReflectionClip(In.RelPosition.xyz + _PSGetViewerPosition());
	float selectedMaterial = _PSSelectTerrainMaterial(In.TerrainCoords);
	clip((0.5 / 255.0) - abs(selectedMaterial - ReferenceAlpha));
	return _PSProceduralTerrainColor(In);
}

PIXEL_OUTPUT PSDarkShade(in VERTEX_OUTPUT In)
{
    _PSApplyWaterReflectionClip(In.RelPosition.xyz + _PSGetViewerPosition());
    float4 Color = ImageTexture.Sample(ImageSampler, In.TexCoords.xy);
    // Alpha testing:
    clip(Color.a - ReferenceAlpha);
	// Fixed ambient and shadow effects at darkest level.
	float3 litColor = Color.rgb * ShadowBrightness;
	// No specular effect for dark shade.
	// Overcast blanks out ambient, shadow and specular effects (so use original Color).
	litColor = lerp(litColor, _PSGetOvercastColor(Color, In), Overcast.x);
	// Night-time darkens everything, except night-time textures.
	litColor *= NightColorModifier;
	// Headlights effect use original Color.
	litColor += _PSApplyMstsLights(Color.rgb, In, 1);
	// And fogging is last.
	_PSApplyFog(litColor, In);
	_PSSceneryFade(Color, In);

    PIXEL_OUTPUT Out;
    Out.Color = float4(litColor, Color.a);
    Out.Bloom = float4(0, 0, 0, 1);
    return Out;
}

PIXEL_OUTPUT PSHalfBright(in VERTEX_OUTPUT In)
{
    _PSApplyWaterReflectionClip(In.RelPosition.xyz + _PSGetViewerPosition());
	const float HalfShadowBrightness = 0.75;

    float4 Color = ImageTexture.Sample(ImageSampler, In.TexCoords.xy);
    // Alpha testing:
    clip(Color.a - ReferenceAlpha);
	// Fixed ambient and shadow effects at mid-dark level.
	float3 litColor = Color.rgb * HalfShadowBrightness;
	// No specular effect for half-bright.
	// Overcast blanks out ambient, shadow and specular effects (so use original Color).
	litColor = lerp(litColor, _PSGetOvercastColor(Color, In), Overcast.x / 2);
	// Night-time darkens everything, except night-time textures.
	litColor *= HalfNightColorModifier;
	// Headlights effect use original Color.
	litColor += _PSApplyMstsLights(Color.rgb, In, 1);
	// And fogging is last.
	_PSApplyFog(litColor, In);
	_PSSceneryFade(Color, In);

    PIXEL_OUTPUT Out;
    Out.Color = float4(litColor, Color.a);
    Out.Bloom = float4(0, 0, 0, 1);
    return Out;
}

PIXEL_OUTPUT PSFullBright(in VERTEX_OUTPUT In)
{
    _PSApplyWaterReflectionClip(In.RelPosition.xyz + _PSGetViewerPosition());
    float4 Color = ImageTexture.Sample(ImageSampler, In.TexCoords.xy);
    // Alpha testing:
    clip(Color.a - ReferenceAlpha);
	// Fixed ambient and shadow effects at brightest level.
	float3 litColor = Color.rgb;
	// No specular effect for full-bright.
	// No overcast effect for full-bright.
	// No night-time effect for full-bright.
	// Headlights effect use original Color.
	litColor += _PSApplyMstsLights(Color.rgb, In, 1);
	// And fogging is last.
	_PSApplyFog(litColor, In);
	_PSSceneryFade(Color, In);

    PIXEL_OUTPUT Out;
    Out.Color = float4(litColor, Color.a);
    Out.Bloom = float4(0, 0, 0, 1);
    return Out;
}

PIXEL_OUTPUT PSSignalLight(in VERTEX_OUTPUT In)
{
    _PSApplyWaterReflectionClip(In.RelPosition.xyz + _PSGetViewerPosition());
    float4 Color = ImageTexture.Sample(ImageSampler, In.TexCoords.xy);
    // Alpha testing:
    clip(Color.a - ReferenceAlpha);
	// No ambient and shadow effects for signal lights.
	// Apply signal coloring effect.
	float3 litColor = lerp(Color.rgb, In.Color.rgb, Color.r);
	// No specular effect, overcast effect, night-time darkening, headlights or fogging effect for signal lights.

    PIXEL_OUTPUT Out;
    Out.Color = float4(litColor, Color.a * SignalLightIntensity);
    Out.Bloom = float4(0, 0, 0, 1);
    return Out;
}

////////////////////    T E C H N I Q U E S    /////////////////////////////////

PIXEL_OUTPUT PSWater(in WATER_VERTEX_OUTPUT In)
{
    _PSApplyWaterReflectionClip(In.WorldPosition);
    PIXEL_OUTPUT Out = (PIXEL_OUTPUT) 0;

    float2 uv = In.TexCoords * WaterUvScale;
    float2 flowOffset = WaterFlowDirection * WaterTime * WaterFlowSpeed;
    float2 distortion = WaterDistortionTexture.Sample(
        WaterDistortionSampler, uv + flowOffset).rg * WaterDistortionScale;
    float2 distortedUV = uv + distortion + flowOffset;
    float2 waveOffset = (WaterDistortionTexture.Sample(
        WaterDistortionSampler, distortedUV).rg * 2.0 - 1.0) * WaterWaveDistortionScale;
    float4 normalMap = WaterNormalTexture.Sample(
        WaterNormalSampler, uv + waveOffset + flowOffset * 0.5);
    float3 waterNormal = normalize(float3(
        (normalMap.r * 2.0 - 1.0) * WaterNormalStrength,
        normalMap.b,
        (normalMap.g * 2.0 - 1.0) * WaterNormalStrength));

    float roughness = saturate(WaterRoughnessTexture.Sample(WaterRoughnessSampler, uv).r);
    float4 routeColor = ImageTexture.Sample(ImageSampler, In.TexCoords);
    float reflectionW = max(In.ReflectionPosition.w, 0.0001);
    float2 reflectionBaseUV = In.ReflectionPosition.xy / reflectionW;
    reflectionBaseUV = float2(reflectionBaseUV.x * 0.5 + 0.5, -reflectionBaseUV.y * 0.5 + 0.5);
    float2 reflectionUV = reflectionBaseUV + waveOffset;
    float reflectionInBounds = step(0.0001, In.ReflectionPosition.w) *
        step(0.0, reflectionUV.x) * step(reflectionUV.x, 1.0) *
        step(0.0, reflectionUV.y) * step(reflectionUV.y, 1.0);
    float reflectionOutsideDistance = length(reflectionUV - saturate(reflectionUV));
    float reflectionEdgeWeight = step(0.0001, In.ReflectionPosition.w) *
        (1.0 - smoothstep(0.0, WaterReflectionEdgeFade, reflectionOutsideDistance));
    float reflectionWeight = max(reflectionInBounds, reflectionEdgeWeight);
    float4 reflectionSample = WaterReflectionTexture.Sample(WaterReflectionSampler, saturate(reflectionUV));
    float2 baseUV = uv + waveOffset;
    float3 detailColor = WaterBaseTexture.Sample(WaterBaseSampler, baseUV).rgb;
    float3 baseColor = lerp(routeColor.rgb, detailColor, WaterBaseColorMix);
    float blurOffset = WaterReflectionBlurBase + roughness * WaterReflectionBlurRoughness;
    float4 blurA = WaterReflectionTexture.Sample(WaterReflectionSampler, saturate(reflectionUV + float2(blurOffset, blurOffset)));
    float4 blurB = WaterReflectionTexture.Sample(WaterReflectionSampler, saturate(reflectionUV + float2(-blurOffset, blurOffset)));
    float4 blurC = WaterReflectionTexture.Sample(WaterReflectionSampler, saturate(reflectionUV + float2(blurOffset, -blurOffset)));
    float4 blurD = WaterReflectionTexture.Sample(WaterReflectionSampler, saturate(reflectionUV - float2(blurOffset, blurOffset)));
    float3 blurredReflection = lerp(baseColor * WaterNoReflectionBrightness,
        (blurA.rgb + blurB.rgb + blurC.rgb + blurD.rgb) * 0.25,
        reflectionWeight);
    float3 reflection = lerp(baseColor * WaterNoReflectionBrightness, reflectionSample.rgb, reflectionWeight);
    reflection = lerp(reflection, blurredReflection, roughness * WaterRoughnessBlurMix);

    float3 viewDirection = normalize(ViewerPos.xyz - In.WorldPosition);
    float fresnel = WaterFresnelBias + WaterFresnelStrength *
        pow(1.0 - saturate(dot(viewDirection, waterNormal)), WaterFresnelPower);
    float sunHighlight = pow(saturate(dot(reflect(-normalize(WaterSunDirection), waterNormal), viewDirection)), WaterSunGlintPower);
    float3 sunGlint = WaterSunColor * sunHighlight * (WaterSunGlintStrength + WaterSunGlintRoughness * (1.0 - roughness));
    float3 waterColor = lerp(baseColor * 0.5, reflection, WaterReflectionStrength + WaterReflectionFresnelStrength * fresnel) + sunGlint;
    Out.Color = float4(lerp(waterColor, Fog.rgb, In.Fog), WaterAlpha);
    Out.Bloom = float4(0, 0, 0, 1);
    return Out;
}

PIXEL_OUTPUT PSWaterBottom(in VERTEX_OUTPUT In)
{
    _PSApplyWaterReflectionClip(In.RelPosition.xyz + _PSGetViewerPosition());
    PIXEL_OUTPUT Out = (PIXEL_OUTPUT) 0;
    float4 color = ImageTexture.Sample(ImageSampler, In.TexCoords.xy);
    clip(color.a - ReferenceAlpha);
    float3 deepWaterColor = float3(0.015, 0.10, 0.12);
    Out.Color = float4(lerp(color.rgb, deepWaterColor, 0.72), color.a);
    _PSApplyFog(Out.Color.rgb, In);
    Out.Bloom = float4(0, 0, 0, 1);
    return Out;
}

////////////////////////////////////////////////////////////////////////////////
// IMPORTANT: ATI graphics cards/drivers do NOT like mixing shader model      //
//            versions within a technique/pass. Always use the same vertex    //
//            and pixel shader versions within each technique/pass.           //
////////////////////////////////////////////////////////////////////////////////

technique Image {
	pass Pass_0 {
		VertexShader = compile vs_4_0 VSGeneral();
		PixelShader = compile ps_4_0 PSImageNoClamp();
	}
}

technique Water {
    pass Pass_0 {
        VertexShader = compile vs_4_0 VSWater();
        PixelShader = compile ps_4_0 PSWater();
    }
}

technique WaterBottom {
    pass Pass_0 {
        VertexShader = compile vs_4_0 VSGeneral();
        PixelShader = compile ps_4_0 PSWaterBottom();
    }
}

technique PbrBaseColorMap {
	pass Pass_0 {
		VertexShader = compile vs_4_0 VSPbrBaseColorMap();
		PixelShader = compile ps_4_0 PSPbr();
	}
}

technique PbrNormalMap {
	pass Pass_0 {
		VertexShader = compile vs_4_0 VSNormalMap();
		PixelShader = compile ps_4_0 PSPbr();
	}
}

technique PbrSkinned {
	pass Pass_0 {
		VertexShader = compile vs_4_0 VSSkinned();
		PixelShader = compile ps_4_0 PSPbr();
	}
}

technique PbrMorphed {
	pass Pass_0 {
		VertexShader = compile vs_4_0 VSMorphing();
		PixelShader = compile ps_4_0 PSPbr();
	}
}

technique Transfer {
	pass Pass_0 {
		VertexShader = compile vs_4_0 VSTransfer();
		PixelShader = compile ps_4_0 PSImageClamp();
	}
}

technique Forest {
	pass Pass_0 {
		VertexShader = compile vs_4_0 VSForest();
		PixelShader = compile ps_4_0 PSVegetation();
	}
}

technique Vegetation {
	pass Pass_0 {
		VertexShader = compile vs_4_0 VSGeneral();
		PixelShader = compile ps_4_0 PSVegetation();
	}
}

technique Terrain {
	pass Pass_0 {
		VertexShader = compile vs_4_0 VSTerrain();
		PixelShader = compile ps_4_0 PSTerrain();
	}
}

technique DarkShade {
	pass Pass_0 {
		VertexShader = compile vs_4_0 VSGeneral();
		PixelShader = compile ps_4_0 PSDarkShade();
	}
}

technique HalfBright {
	pass Pass_0 {
		VertexShader = compile vs_4_0 VSGeneral();
		PixelShader = compile ps_4_0 PSHalfBright();
	}
}

technique ProceduralTerrain {
	pass Pass_0 {
		VertexShader = compile vs_4_0 VSProceduralTerrain();
		PixelShader = compile ps_4_0 PSProceduralTerrain();
	}
}

technique FullBright {
	pass Pass_0 {
		VertexShader = compile vs_4_0 VSGeneral();
		PixelShader = compile ps_4_0 PSFullBright();
	}
}

technique SignalLight {
	pass Pass_0 {
		VertexShader = compile vs_4_0_level_9_3 VSSignalLight();
		PixelShader = compile ps_4_0_level_9_3 PSSignalLight();
	}
}

technique SignalLightGlow {
	pass Pass_0 {
		VertexShader = compile vs_4_0_level_9_3 VSSignalLightGlow();
		PixelShader = compile ps_4_0_level_9_3 PSSignalLight();
	}
}
