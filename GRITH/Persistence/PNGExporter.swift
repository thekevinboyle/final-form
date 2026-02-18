import UIKit
import Metal
import CoreGraphics

class PNGExporter {

    /// Export rgba16Float pixel data as a PNG with nearest-neighbor upscale
    static func export(pixelData: Data, width: Int, height: Int, scale: Int = 4) -> Data? {
        // Convert rgba16Float to rgba8 for CGImage
        let pixelCount = width * height
        let srcStride = 8 // 4 channels * 2 bytes (Float16)
        guard pixelData.count >= pixelCount * srcStride else { return nil }

        var rgba8 = Data(count: pixelCount * 4)
        rgba8.withUnsafeMutableBytes { dstRaw in
            pixelData.withUnsafeBytes { srcRaw in
                let dst = dstRaw.bindMemory(to: UInt8.self)
                let src = srcRaw.bindMemory(to: UInt16.self)

                for i in 0..<pixelCount {
                    for c in 0..<4 {
                        let half = src[i * 4 + c]
                        let floatVal = float16ToFloat32(half)
                        dst[i * 4 + c] = UInt8(min(max(floatVal * 255.0, 0), 255))
                    }
                }
            }
        }

        // Create CGImage
        guard let provider = CGDataProvider(data: rgba8 as CFData) else { return nil }
        guard let cgImage = CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        ) else { return nil }

        // Nearest-neighbor upscale
        let outWidth = width * scale
        let outHeight = height * scale

        UIGraphicsBeginImageContextWithOptions(CGSize(width: outWidth, height: outHeight), false, 1.0)
        guard let context = UIGraphicsGetCurrentContext() else {
            UIGraphicsEndImageContext()
            return nil
        }

        context.interpolationQuality = .none // nearest-neighbor
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: outWidth, height: outHeight))

        let uiImage = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()

        return uiImage?.pngData()
    }

    private static func float16ToFloat32(_ h: UInt16) -> Float {
        let sign = (h >> 15) & 0x1
        let exp = (h >> 10) & 0x1f
        let mant = h & 0x3ff

        if exp == 0 {
            if mant == 0 { return sign == 1 ? -0.0 : 0.0 }
            // Subnormal
            var val = Float(mant) / 1024.0
            val *= pow(2.0, -14.0)
            return sign == 1 ? -val : val
        } else if exp == 31 {
            return mant == 0 ? (sign == 1 ? -.infinity : .infinity) : .nan
        }

        let f = Float(mant) / 1024.0 + 1.0
        let result = f * pow(2.0, Float(Int(exp) - 15))
        return sign == 1 ? -result : result
    }
}
