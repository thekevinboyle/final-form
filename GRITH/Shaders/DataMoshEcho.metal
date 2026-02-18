#include <metal_stdlib>
using namespace metal;

struct DataMoshParams {
    float intensity;
    float time;
    uint width;
    uint height;
    uint endpointCount;
};

struct MoshEndpoint {
    float2 position;
    float force;
};

float moshHash(float2 p) {
    p = fract(p * float2(233.34, 851.74));
    p += dot(p, p + 23.45);
    return fract(p.x * p.y);
}

kernel void data_mosh_echo_kernel(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    constant DataMoshParams& params [[buffer(0)]],
    constant MoshEndpoint* endpoints [[buffer(1)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= params.width || gid.y >= params.height) return;

    float4 color = inTexture.read(gid);

    if (params.endpointCount == 0) {
        outTexture.write(color, gid);
        return;
    }

    // Simulate motion-vector echo: ghost of strokes drifting
    float2 pixelPos = float2(gid);

    // Motion vector based on time — echoes drift in a direction
    float angle = params.time * 0.3 + moshHash(float2(params.time * 0.1, 0.0)) * 6.28;
    float2 motionVec = float2(cos(angle), sin(angle)) * params.intensity * 3.0;

    // Sample from the motion-offset position to create echo
    int2 echoPos = int2(pixelPos + motionVec);
    echoPos = clamp(echoPos, int2(0), int2(params.width - 1, params.height - 1));

    float4 echoColor = inTexture.read(uint2(echoPos));

    // Only echo near stroke endpoints
    float echoStrength = 0.0;
    for (uint i = 0; i < min(params.endpointCount, 64u); i++) {
        float d = distance(pixelPos, endpoints[i].position);
        float range = params.intensity * 200.0;
        if (d < range) {
            echoStrength = max(echoStrength, (1.0 - d / range) * 0.03 * params.intensity);
        }
    }

    if (echoStrength < 0.001) {
        outTexture.write(color, gid);
        return;
    }

    // Ghost blend: mix with echo, slightly transparent
    float4 result = color;
    if (echoColor.a > 0.01) {
        result = mix(color, echoColor, echoStrength);
        result.a = max(color.a, echoColor.a * echoStrength);
    }

    outTexture.write(result, gid);
}
