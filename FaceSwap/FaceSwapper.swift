// FaceSwapper.swift
import Vision
import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

class FaceSwapper {
    
    static func swapFace(source: UIImage, target: UIImage) -> UIImage? {
        // Convert to CIImage
        guard let sourceCI = CIImage(image: source),
              let targetCI = CIImage(image: target) else {
            return nil
        }
        
        // Detect faces in both images
        guard let sourceFaces = detectFaces(in: sourceCI),
              let targetFaces = detectFaces(in: targetCI),
              let sourceFace = sourceFaces.first,
              let targetFace = targetFaces.first else {
            return nil
        }
        
        // Extract face regions
        guard let sourceFaceImage = extractFace(from: sourceCI, face: sourceFace),
              let targetFaceImage = extractFace(from: targetCI, face: targetFace) else {
            return nil
        }
        
        // Perform face swap using Core Image
        let result = performSwap(
            sourceFace: sourceFaceImage,
            targetFace: targetFaceImage,
            targetFull: targetCI,
            targetFaceRect: targetFace.boundingBox
        )
        
        // Convert back to UIImage
        let context = CIContext()
        guard let cgImage = context.createCGImage(result, from: result.extent) else {
            return nil
        }
        
        return UIImage(cgImage: cgImage)
    }
    
    static func detectFaces(in image: CIImage) -> [VNFaceObservation]? {
        let request = VNDetectFaceRectanglesRequest()
        let handler = VNImageRequestHandler(ciImage: image, options: [:])
        
        do {
            try handler.perform([request])
            return request.results
        } catch {
            print("Face detection error: \(error)")
            return nil
        }
    }
    
    static func extractFace(from image: CIImage, face: VNFaceObservation) -> CIImage? {
        let boundingBox = face.boundingBox
        let imageSize = image.extent.size
        
        // Convert normalized coordinates to image coordinates
        let x = boundingBox.origin.x * imageSize.width
        let y = boundingBox.origin.y * imageSize.height
        let width = boundingBox.size.width * imageSize.width
        let height = boundingBox.size.height * imageSize.height
        
        // Add padding
        let padding: CGFloat = 0.1
        let paddedX = max(0, x - width * padding)
        let paddedY = max(0, y - height * padding)
        let paddedWidth = min(imageSize.width - paddedX, width * (1 + 2 * padding))
        let paddedHeight = min(imageSize.height - paddedY, height * (1 + 2 * padding))
        
        let cropRect = CGRect(x: paddedX, y: paddedY, width: paddedWidth, height: paddedHeight)
        
        return image.cropped(to: cropRect)
    }
    
    static func performSwap(
        sourceFace: CIImage,
        targetFace: CIImage,
        targetFull: CIImage,
        targetFaceRect: CGRect
    ) -> CIImage {
        // Resize source face to match target face size
        let targetSize = targetFace.extent.size
        
        let resizeFilter = CIFilter(name: "CILanczosScaleTransform")!
        resizeFilter.setValue(sourceFace, forKey: kCIInputImageKey)
        resizeFilter.setValue(targetSize.height / sourceFace.extent.height, forKey: kCIInputScaleKey)
        resizeFilter.setValue(1.0, forKey: kCIInputAspectRatioKey)
        
        guard let resizedSource = resizeFilter.outputImage else {
            return targetFull
        }
        
        // Create blend mask (ellipse for face shape)
        let maskSize = targetSize
        let maskContext = CIContext()
        let maskImage = createFaceMask(size: maskSize)
        
        // Blend the faces
        let blendFilter = CIFilter(name: "CIBlendWithMask")!
        blendFilter.setValue(targetFull, forKey: kCIInputBackgroundImageKey)
        blendFilter.setValue(resizedSource, forKey: kCIInputImageKey)
        blendFilter.setValue(maskImage, forKey: kCIInputMaskImageKey)
        
        guard let blended = blendFilter.outputImage else {
            return targetFull
        }
        
        // Position the blended face correctly
        let translateFilter = CIFilter(name: "CIAffineTransform")!
        translateFilter.setValue(blended, forKey: kCIInputImageKey)
        
        let transform = CGAffineTransform(
            translationX: targetFaceRect.origin.x * targetFull.extent.width,
            y: targetFaceRect.origin.y * targetFull.extent.height
        )
        translateFilter.setValue(transform, forKey: kCIInputTransformKey)
        
        // Composite over original
        let compositeFilter = CIFilter(name: "CISourceOverCompositing")!
        compositeFilter.setValue(translateFilter.outputImage ?? blended, forKey: kCIInputImageKey)
        compositeFilter.setValue(targetFull, forKey: kCIInputBackgroundImageKey)
        
        return compositeFilter.outputImage ?? targetFull
    }
    
    static func createFaceMask(size: CGSize) -> CIImage {
        let context = CIContext()
        let filter = CIFilter(name: "CIRadialGradient")!
        
        filter.setValue(CIVector(x: size.width / 2, y: size.height / 2), forKey: kCIInputCenterKey)
        filter.setValue(CIVector(x: size.width / 2, y: size.height / 2), forKey: kCIInputRadius0Key)
        filter.setValue(CIVector(x: size.width * 0.4, y: size.height * 0.4), forKey: kCIInputRadius1Key)
        filter.setValue(CIColor(red: 1, green: 1, blue: 1, alpha: 1), forKey: kCIInputColor0Key)
        filter.setValue(CIColor(red: 0, green: 0, blue: 0, alpha: 0), forKey: kCIInputColor1Key)
        
        guard let gradient = filter.outputImage else {
            return CIImage(color: .black).cropped(to: CGRect(origin: .zero, size: size))
        }
        
        return gradient.cropped(to: CGRect(origin: .zero, size: size))
    }
}
