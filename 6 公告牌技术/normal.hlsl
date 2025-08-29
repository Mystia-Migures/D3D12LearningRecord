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
    float3 vec3Position: POSITION;
    float3 vec3Normal: NORMAL;
    float2 vec2TexCoords: TEXCOORD;
};

struct VsOut
{
    float4 vec4Position: SV_POSITION;
    float3 vec3WorldPos: POSITION;
    float3 vec3Normal: NORMAL;
    float2 vec2TexCoords: TEXCOORD;
};

Texture2D texDiffuseTexture: register(t0);
SamplerState samplerAnisotropicWrap: register(s0);

VsOut VsMain(VsIn params)
{
    VsOut rel;
    float4 WPos = mul(float4(params.vec3Position, 1.0), b0_matWorld);

    rel.vec3WorldPos = WPos.xyz;
    rel.vec4Position = mul(WPos, b2_matViewProj);

    rel.vec3Normal = mul(params.vec3Normal, (float3x3)b0_matWorld);
    
    float4 TexC = mul(float4(params.vec2TexCoords, 0.0, 1.0), b0_matTexTransform);
    rel.vec2TexCoords = mul(TexC, b1_matTransform).xy;

    return rel;
}

float4 PsMain(VsOut params): SV_TARGET
{
    float4 vec4DiffuseAlbedo = texDiffuseTexture.Sample(samplerAnisotropicWrap, params.vec2TexCoords) * b1_vec4DiffuseAlbedo;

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