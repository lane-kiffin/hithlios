//
//  LoginGradient.metal
//  debut
//
//  Two approaches:
//  1. animatedGradient - Procedural gradient (no texture needed)
//  2. warpDistortion - Distorts an image texture with noise (more accurate colors)
//

#include <metal_stdlib>
using namespace metal;

// ============================================================================
// SHARED: Perlin-like noise functions
// ============================================================================

float noise(float2 p) {
    return sin(p.x) * sin(p.y);
}

float fbm(float2 p) {
    float value = 0.0;
    float amplitude = 0.5;
    float frequency = 1.0;

    for (int i = 0; i < 4; i++) {
        value += amplitude * noise(p * frequency);
        frequency *= 2.0;
        amplitude *= 0.5;
    }
    return value;
}

// ============================================================================
// APPROACH 1: Procedural gradient (current)
// ============================================================================

float3 getGradientColor(float2 uv) {
    float3 black = float3(0.0);
    float3 darkRed = float3(0.6, 0.1, 0.0);
    float3 red = float3(0.85, 0.25, 0.0);
    float3 orange = float3(1.0, 0.5, 0.1);
    float3 yellow = float3(1.0, 0.8, 0.35);
    float3 cream = float3(0.98, 0.95, 0.88);
    float3 lightCyan = float3(0.6, 0.9, 0.95);
    float3 cyan = float3(0.15, 0.7, 0.85);
    float3 darkCyan = float3(0.05, 0.4, 0.6);
    float3 darkBlue = float3(0.0, 0.12, 0.3);

    float3 color = black;

    // Warm glow (upper-left)
    float2 warmCenter = float2(0.35, 0.2);
    float2 warmUV = (uv - warmCenter) * float2(0.9, 1.4);
    float warmDist = length(warmUV);
    float warmMask = 1.0 - smoothstep(0.0, 0.85, warmDist);

    float3 warmColor = black;
    warmColor = mix(warmColor, darkRed, smoothstep(0.0, 0.2, warmMask));
    warmColor = mix(warmColor, red, smoothstep(0.2, 0.4, warmMask));
    warmColor = mix(warmColor, orange, smoothstep(0.4, 0.6, warmMask));
    warmColor = mix(warmColor, yellow, smoothstep(0.6, 0.8, warmMask));
    warmColor = mix(warmColor, cream, smoothstep(0.8, 1.0, warmMask));

    color = mix(color, warmColor, warmMask);

    // Cool glow (lower-center)
    float2 coolCenter = float2(0.5, 0.75);
    float2 coolUV = (uv - coolCenter) * float2(0.85, 1.1);
    float coolDist = length(coolUV);
    float coolMask = 1.0 - smoothstep(0.0, 0.6, coolDist);

    float3 coolColor = black;
    coolColor = mix(coolColor, darkBlue, smoothstep(0.0, 0.25, coolMask));
    coolColor = mix(coolColor, darkCyan, smoothstep(0.25, 0.5, coolMask));
    coolColor = mix(coolColor, cyan, smoothstep(0.5, 0.75, coolMask));
    coolColor = mix(coolColor, lightCyan, smoothstep(0.75, 1.0, coolMask));

    float coolInfluence = coolMask * (1.0 - warmMask * 0.5);
    color = mix(color, coolColor, coolInfluence);

    return color;
}

[[ stitchable ]] half4 animatedGradient(
    float2 position,
    half4 currentColor,
    float2 size,
    float time
) {
    float2 uv = position / size;
    float t = time * 0.15;

    float2 noiseCoord = uv * 3.0 + t * 0.3;
    float noiseX = fbm(noiseCoord + float2(0.0, t));
    float noiseY = fbm(noiseCoord + float2(t, 0.0));

    float2 displacement = float2(noiseX, noiseY) * 0.15;
    float2 warpedUV = uv + displacement;

    float3 color = getGradientColor(warpedUV);

    return half4(half3(color), 1.0);
}

// ============================================================================
// APPROACH 2: Distortion effect for image texture (more accurate colors)
// Use with: Image("gradient").distortionEffect(ShaderLibrary.warpDistortion(...))
// ============================================================================

[[ stitchable ]] float2 warpDistortion(
    float2 position,
    float2 size,
    float time
) {
    float2 uv = position / size;
    float t = time * 0.15;

    // Create organic displacement using multi-octave noise
    float2 noiseCoord = uv * 3.0 + t * 0.3;
    float noiseX = fbm(noiseCoord + float2(0.0, t));
    float noiseY = fbm(noiseCoord + float2(t, 0.0));

    // Displacement intensity (matches WebGL version's 0.18)
    float2 displacement = float2(noiseX, noiseY) * 0.18;

    // Return displaced position (in pixels)
    float2 newUV = uv + displacement;

    // Clamp to prevent sampling outside bounds
    newUV = clamp(newUV, float2(0.0), float2(1.0));

    return newUV * size;
}
