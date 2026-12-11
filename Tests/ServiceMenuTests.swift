import AppKit
import Testing
@testable import Pixpress

/// The Finder menu lives in Info.plist, generated from project.yml. A typo
/// there does not fail the build; the menu item just never shows up or does
/// nothing, so these read the built app's own Info.plist.
struct ServiceMenuTests {
    private func service(named title: String) throws -> [String: Any] {
        let services = try #require(Bundle.main.infoDictionary?["NSServices"] as? [[String: Any]])
        return try #require(services.first { ($0["NSMenuItem"] as? [String: String])?["default"] == title })
    }

    private func fileTypes(of service: [String: Any]) -> Set<String> {
        Set(service["NSSendFileTypes"] as? [String] ?? [])
    }

    @Test func compressAcceptsPhotosPdfsAndVideos() throws {
        let compress = try service(named: "Compress dengan Pixpress")
        #expect(fileTypes(of: compress) == ["public.image", "com.adobe.pdf", "public.movie"])
    }

    @Test func upscaleAcceptsOnlyImages() throws {
        let upscale = try service(named: "Upscale dengan Pixpress")
        #expect(fileTypes(of: upscale) == ["public.image"])
    }

    @MainActor @Test func eachMenuItemReachesTheProvider() throws {
        let provider = ServiceProvider { _, _ in }
        for title in ["Compress dengan Pixpress", "Upscale dengan Pixpress"] {
            let message = try #require(try service(named: title)["NSMessage"] as? String)
            #expect(provider.responds(to: Selector("\(message):userData:error:")), "\(title) calls \(message)")
        }
    }
}
