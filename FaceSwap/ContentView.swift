// ContentView.swift
import SwiftUI
import Vision
import CoreImage
import CoreImage.CIFilterBuiltins
import PhotosUI

struct ContentView: View {
    @State private var sourceImage: UIImage?
    @State private var targetImage: UIImage?
    @State private var resultImage: UIImage?
    @State private var isProcessing = false
    @State private var showAlert = false
    @State private var alertMessage = ""
    
    @State private var sourcePickerItem: PhotosPickerItem?
    @State private var targetPickerItem: PhotosPickerItem?
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // Source Image
                    ImageSection(
                        title: "源人脸",
                        image: sourceImage,
                        pickerItem: $sourcePickerItem,
                        onLoaded: { sourceImage = $0 }
                    )
                    
                    // Target Image
                    ImageSection(
                        title: "目标图片",
                        image: targetImage,
                        pickerItem: $targetPickerItem,
                        onLoaded: { targetImage = $0 }
                    )
                    
                    // Swap Button
                    Button(action: performSwap) {
                        HStack {
                            if isProcessing {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            } else {
                                Image(systemName: "arrow.triangle.swap")
                                Text("换脸")
                            }
                        }
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(sourceImage != nil && targetImage != nil ? Color.blue : Color.gray)
                        )
                    }
                    .disabled(sourceImage == nil || targetImage == nil || isProcessing)
                    
                    // Result
                    if let result = resultImage {
                        VStack {
                            Text("结果")
                                .font(.headline)
                            Image(uiImage: result)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .cornerRadius(12)
                            
                            // Save Button
                            Button(action: saveResult) {
                                Label("保存到相册", systemImage: "square.and.arrow.down")
                                    .font(.subheadline)
                                    .foregroundColor(.blue)
                            }
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("AI 换脸")
            .alert("提示", isPresented: $showAlert) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(alertMessage)
            }
        }
    }
    
    func performSwap() {
        guard let source = sourceImage, let target = targetImage else { return }
        
        isProcessing = true
        
        DispatchQueue.global(qos: .userInitiated).async {
            let result = FaceSwapper.swapFace(source: source, target: target)
            
            DispatchQueue.main.async {
                isProcessing = false
                if let swapped = result {
                    resultImage = swapped
                } else {
                    alertMessage = "未检测到人脸，请确保两张图片都包含清晰的人脸"
                    showAlert = true
                }
            }
        }
    }
    
    func saveResult() {
        guard let result = resultImage else { return }
        UIImageWriteToSavedPhotosAlbum(result, nil, nil, nil)
        alertMessage = "已保存到相册"
        showAlert = true
    }
}

struct ImageSection: View {
    let title: String
    let image: UIImage?
    @Binding var pickerItem: PhotosPickerItem?
    let onLoaded: (UIImage) -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
            
            PhotosPicker(selection: $pickerItem, matching: .images) {
                ZStack {
                    if let image = image {
                        Image(uiImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .cornerRadius(12)
                    } else {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(.systemGray6))
                            .frame(height: 200)
                            .overlay(
                                VStack {
                                    Image(systemName: "photo")
                                        .font(.largeTitle)
                                    Text("点击选择图片")
                                        .font(.subheadline)
                                }
                                .foregroundColor(.gray)
                            )
                    }
                }
            }
            .onChange(of: pickerItem) { newItem in
                Task {
                    if let data = try? await newItem?.loadTransferable(type: Data.self),
                       let uiImage = UIImage(data: data) {
                        onLoaded(uiImage)
                    }
                }
            }
        }
    }
}

#Preview {
    ContentView()
}
