#include <metal_stdlib>
using namespace metal;

struct ScanDriftParams {
    float intensity;
    float time;
    uint width;
    uint height;
};

float scanHash(float p) {
    p = fract(p * 0.1031);
    p *= p + 33.33;
    p *= p + p;
    return fract(p);
}

kernel void scan_drift_kernel(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    constant ScanDriftParams& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= params.width || gid.y >= params.height) return;

    float4 color = inTexture.read(gid);

    // Only drift rows that have content nearby
    if (color.a < 0.01) {
        outTexture.write(color, gid);
        return;
    }

    // Each row gets a different drift amount based on hash + time
    float rowSeed = float(gid.y) * 0.01 + params.time * 0.5;
    float drift = (scanHash(rowSeed) - 0.5) * 2.0;

    // Group rows for VHS tracking-error feel (groups of 2-8 rows)
    uint rowGroup = gid.y / max(uint(2), uint(8.0 * (1.0 - params.intensity)));
    float groupDrift = (scanHash(float(rowGroup) * 7.31 + params.time * 0.3) - 0.5) * 2.0;
    drift = mix(drift, groupDrift, 0.7);

    // Probability of actually drifting this frame
    float driftProb = params.intensity * 0.1;
    if (scanHash(rowSeed + 99.0) > driftProb) {
        outTexture.write(color, gid);
        return;
    }

    float maxShift = params.intensity * 30.0;
    int shift = int(drift * maxShift);

    int srcX = int(gid.x) + shift;
    srcX = clamp(srcX, 0, int(params.width) - 1);

    float4 shiftedColor = inTexture.read(uint2(uint(srcX), gid.y));
    outTexture.write(shiftedColor, gid);
}
