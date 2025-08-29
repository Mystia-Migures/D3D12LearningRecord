#include "lighting.hlsl"

cbuffer Object: register(b0)
{
    float4x4 b0_matWorld;
    float4x4 b0_matTexTransform;
}

cbuffer Material: register(b1)
{
    float4   b1_vec4DiffuseAlbedo;
    float3   b1_vec3FresnelR0;
    float    b1_nRoughness;
    float4x4 b1_matTransform;
}

cbuffer Scene: register(b2)
{
    float4x4 b2_matView;
    float4x4 b2_matInvView;
    float4x4 b2_matProj;
    float4x4 b2_matInvProj;
    float4x4 b2_matViewProj;
    float4x4 b2_matInvViewProj;
    float3   b2_vec3EyePos;
    float    b2_fPerObjectPad1;
    float2   b2_vec2RenderTargetSize;
    float2   b2_vec2InvRenderTargetSize;
    float    b2_fNearZ;
    float    b2_fFarZ;
    float    b2_fTotalTime;
    float    b2_fDeltaTime;
    float4   b2_vec4AmbientLight;
    float4   b2_vec4FogColor;
    float    b2_fFogStart;
    float    b2_fFogRange;
    float2   b2_fPerScenePad2;
    
    Light    lights[MAX_NUM_LIGHT];
}

struct VsIn
{
    float3 vec3WorldPos: POSITION;
    float2 vec2Size: SIZE;
};

struct VsOut
{
    float3 vec3WorldPos: POSITION;
    float2 vec2Size: SIZE;
};

struct GsOut
{
    float4 vec4Position: SV_POSITION;
    float3 vec3WorldPos: POSITION;
    float3 vec3Normal: NORMAL;
    float2 vec2TexCoords: TEXCOORD;
    uint PrimitiveID: SV_PrimitiveID;
};

Texture2DArray texTextureArray: register(t0);
SamplerState samplerAnisotropicWrap: register(s0);

VsOut VsMain(VsIn params)
{
    VsOut rel;
    rel.vec3WorldPos = params.vec3WorldPos;
    rel.vec2Size = params.vec2Size;
    return rel;
}

[maxvertexcount(4)]
void GsMain(point VsOut params[1], uint primID: SV_PrimitiveID, inout TriangleStream<GsOut> relStream)
{
    float3 up = float3(0.0, 1.0, 0.0);
    float3 look = b2_vec3EyePos - params[0].vec3WorldPos;
    look.y = 0.0;
    look = normalize(look);

    float3 right = cross(up, look);

    float halfWidth = 0.5 * params[0].vec2Size.x;
    float halfHeight = 0.5 * params[0].vec2Size.y;

    float4 v[4];
    v[0] = float4(params[0].vec3WorldPos + halfWidth * right - halfHeight * up, 1.0);
    v[1] = float4(params[0].vec3WorldPos + halfWidth * right + halfHeight * up, 1.0);
    v[2] = float4(params[0].vec3WorldPos - halfWidth * right - halfHeight * up, 1.0);
    v[3] = float4(params[0].vec3WorldPos - halfWidth * right + halfHeight * up, 1.0);

    float2 texC[4] = {
        float2(0.0, 1.0),
        float2(0.0, 0.0),
        float2(1.0, 1.0),
        float2(1.0, 0.0)
    };

    GsOut rel;

    [unroll]
    for(int i = 0; i < 4; ++i)
    {
        rel.vec4Position = mul(v[i], b2_matViewProj);
        rel.vec3WorldPos = v[i].xyz;
        rel.vec3Normal = look;
        rel.vec2TexCoords = texC[i];
        rel.PrimitiveID = primID;

        relStream.Append(rel);
    }
}

float4 PsMain(GsOut params): SV_TARGET
{
    float3 uvw = float3(params.vec2TexCoords, params.PrimitiveID % 3);
    float4 vec4DiffuseAlbedo = texTextureArray.Sample(samplerAnisotropicWrap, uvw) * b1_vec4DiffuseAlbedo;

#ifdef ALPHA_TESTED
    clip(vec4DiffuseAlbedo.a - 0.1f);
#endif

    float4 vec4FragColor = 0.0;
    float3 vec3EyeDir = 0.0;
    float fEyeDis = 0.0;
    params.vec3Normal = normalize(params.vec3Normal);

    vec3EyeDir = b2_vec3EyePos - params.vec3WorldPos;
    fEyeDis = length(vec3EyeDir);
    vec3EyeDir /= fEyeDis;

    float4 vec4AmbientLight = 0.0;
    float3 vec3ShadowFactor = 1.0;
    Material mat;
    mat.Shininess = 1.0 - b1_nRoughness;
    mat.vec4DiffuseAlbedo = vec4DiffuseAlbedo;
    mat.vec3FresnelR0 = b1_vec3FresnelR0;

    vec4AmbientLight = b2_vec4AmbientLight * vec4DiffuseAlbedo;

    float4 vec4DirLight = 0.0;

    vec4DirLight = ComputeLighting(lights, mat, params.vec3WorldPos, params.vec3Normal, vec3EyeDir, vec3ShadowFactor);

    vec4FragColor = vec4DirLight + vec4AmbientLight;

#ifdef FOG
    float fFogAmount = saturate((fEyeDis - b2_fFogStart) / b2_fFogRange);
    vec4FragColor = lerp(vec4FragColor, b2_vec4FogColor, fFogAmount);
#endif

    vec4FragColor.a = vec4DiffuseAlbedo.a;
    return vec4FragColor;
}