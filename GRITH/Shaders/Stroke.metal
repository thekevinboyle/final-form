#include <metal_stdlib>
#include "ShaderTypes.h"
using namespace metal;

struct StrokeVertexOut {
    float4 position [[position]];
    float4 color;
    float pointSize [[point_size]];
};

vertex StrokeVertexOut stroke_vertex(
    const device Vertex* vertices [[buffer(0)]],
    constant Uniforms& uniforms [[buffer(1)]],
    uint vid [[vertex_id]]
) {
    Vertex v = vertices[vid];

    // Convert pixel coordinates to Metal NDC (-1 to 1)
    float2 ndc;
    ndc.x = (v.position.x / uniforms.viewportSize.x) * 2.0 - 1.0;
    ndc.y = 1.0 - (v.position.y / uniforms.viewportSize.y) * 2.0;

    StrokeVertexOut out;
    out.position = float4(ndc, 0.0, 1.0);
    out.color = v.color;
    out.pointSize = v.size;
    return out;
}

fragment float4 stroke_fragment(
    StrokeVertexOut in [[stage_in]],
    float2 pointCoord [[point_coord]]
) {
    // Circular point: discard pixels outside the circle
    float dist = length(pointCoord - float2(0.5));
    if (dist > 0.5) {
        discard_fragment();
    }
    return in.color;
}
