#include <metal_stdlib>
using namespace metal;

struct PixelSortParams {
    float intensity;
    float time;
    uint width;
    uint height;
    uint endpointCount;
};

struct StrokeEndpoint {
    float2 position;
    float force;
};

kernel void pixel_sort_tendrils_kernel(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    constant PixelSortParams& params [[buffer(0)]],
    constant StrokeEndpoint* endpoints [[buffer(1)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= params.width || gid.y >= params.height) return;

    float4 color = inTexture.read(gid);

    if (color.a < 0.01 || params.endpointCount == 0) {
        outTexture.write(color, gid);
        return;
    }

    // Find distance to nearest stroke endpoint
    float minDist = 999999.0;
    float2 nearestDir = float2(0, 1);
    for (uint i = 0; i < min(params.endpointCount, 64u); i++) {
        float2 ep = endpoints[i].position;
        float d = distance(float2(gid), ep);
        if (d < minDist) {
            minDist = d;
            nearestDir = normalize(float2(gid) - ep + 0.001);
        }
    }

    // Only affect pixels within tendril range
    float tendrilRange = params.intensity * 200.0;
    if (minDist > tendrilRange) {
        outTexture.write(color, gid);
        return;
    }

    // Sort by brightness: shift pixel along the tendril direction
    float brightness = dot(color.rgb, float3(0.299, 0.587, 0.114));
    float sortStrength = params.intensity * (1.0 - minDist / tendrilRange) * 0.1;
    float shift = (brightness - 0.5) * sortStrength * 20.0;

    int2 sortedPos = int2(float2(gid) + nearestDir * shift);
    sortedPos = clamp(sortedPos, int2(0), int2(params.width - 1, params.height - 1));

    float4 sortedColor = inTexture.read(uint2(sortedPos));

    // Blend between original and sorted
    float blendFactor = sortStrength * 0.5;
    float4 result = mix(color, sortedColor, blendFactor);
    outTexture.write(result, gid);
}
