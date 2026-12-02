import Foundation

// Sample requests for the viewers' stories and previews — below the pure layer, as
// `Conversation+Samples`. URLs are on a reserved `.invalid` host: nothing resolves.

extension MediaViewerRequest {
    /// Three images; the stories open it at page 2 (IV3).
    public static let sampleImages = MediaViewerRequest(
        urls: ["https://media.example.invalid/beach.jpg",
               "https://media.example.invalid/city.png",
               "https://media.example.invalid/forest.jpg"],
        fileNames: ["beach.jpg", "city.png", "forest.jpg"],
        mimeTypes: ["image/jpeg", "image/png", "image/jpeg"],
        startIndex: 0)

    /// A mixed message: an image then a PDF — the image viewer's no-preview page (IV7).
    public static let sampleMixed = MediaViewerRequest(
        urls: ["https://media.example.invalid/beach.jpg", "https://media.example.invalid/report.pdf"],
        fileNames: ["beach.jpg", "report.pdf"],
        mimeTypes: ["image/jpeg", "application/pdf"],
        startIndex: 1)

    /// Two videos.
    public static let sampleVideos = MediaViewerRequest(
        urls: ["https://media.example.invalid/clip.mp4", "https://media.example.invalid/trailer.mov"],
        fileNames: ["clip.mp4", "trailer.mov"],
        mimeTypes: ["video/mp4", "video/quicktime"],
        startIndex: 0)

    /// An image in the video viewer — its no-preview page (VV5, SwiftUI only).
    public static let sampleVideoMismatch = MediaViewerRequest(
        url: "https://media.example.invalid/beach.jpg", fileName: "beach.jpg", mimeType: "image/jpeg")
}
