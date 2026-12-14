import SwiftUI
import UniformTypeIdentifiers
import ImageIO

let fm = FileManager.default
let archive = fm.homeDirectoryForCurrentUser.appendingPathComponent("Pictures/Archive")
func photos(_ dir: URL) throws -> [URL] {
    try fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.isRegularFileKey,.isSymbolicLinkKey], options: .skipsHiddenFiles).filter {
        guard ["jpg","jpeg","png","webp","heic","heif","gif","tiff","tif","bmp","avif","jxl"].contains($0.pathExtension.lowercased()) || UTType(filenameExtension: $0.pathExtension)?.conforms(to: .image) == true,
              let v = try? $0.resourceValues(forKeys: [.isRegularFileKey,.isSymbolicLinkKey]) else { return false }
        return v.isRegularFile == true && v.isSymbolicLink == false
    }.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
}
func move(_ file: URL, into dir: URL?) throws {
    guard let dir else { try fm.trashItem(at: file, resultingItemURL: nil); return }
    try fm.createDirectory(at: dir, withIntermediateDirectories: true)
    var dest = dir.appendingPathComponent(file.lastPathComponent)
    var n = 2
    while fm.fileExists(atPath: dest.path) {
        dest = dir.appendingPathComponent(file.deletingPathExtension().lastPathComponent + " (\(n))." + file.pathExtension)
        n += 1
    }
    try fm.moveItem(at: file, to: dest)
}
func preview(_ url: URL) -> CGImage? {
    guard let source = CGImageSourceCreateWithURL(url as CFURL,nil) else { return nil }
    return CGImageSourceCreateThumbnailAtIndex(source,0,[
        kCGImageSourceCreateThumbnailFromImageAlways:true,
        kCGImageSourceCreateThumbnailWithTransform:true,
        kCGImageSourceThumbnailMaxPixelSize:4096,
        kCGImageSourceShouldCacheImmediately:true
    ] as CFDictionary)
}

typealias LocalState<Value> = SwiftUI.State<Value>
struct Viewer: View {
    @LocalState private var folder: URL?
    @LocalState private var files = [URL]()
    @LocalState private var index = 0
    @LocalState private var image: CGImage?
    @LocalState private var failed = false
    @LocalState private var status = ""
    @LocalState private var monitor: Any?
    @LocalState private var generation = UUID()
    var current: URL? { files.indices.contains(index) ? files[index] : nil }
    func pick() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.prompt = "Open Folder"
        panel.directoryURL = folder
        if panel.runModal() == .OK, let url = panel.url {
            do {
                files = try photos(url); image = nil
                folder = url
                index = 0
                status = ""
                generation = UUID()
            } catch { NSAlert(error:error).runModal() }
        }
    }
    var inArchive: Bool { folder?.resolvingSymlinksInPath().path == archive.resolvingSymlinksInPath().path }
    func act(_ keep: Bool) {
        guard !keep || !inArchive else { return }
        guard let file = current, image != nil else { return }
        do {
            try move(file, into: keep ? archive : nil)
            files.remove(at:index)
            index = min(index,max(0,files.count-1))
            image = nil
            status = (keep ? "Archived " : "Moved to Trash · ") + file.lastPathComponent
        } catch { NSAlert(error:error).runModal() }
    }
    func step(_ delta: Int) {
        if files.indices.contains(index+delta) {
            image = nil
            index += delta
            status = ""
        }
    }
    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:14) {
                Button(action:pick) { Label("Open Folder",systemImage:"folder") }.keyboardShortcut("o")
                Text(folder?.path ?? "").foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                Spacer()
                if current != nil { Text("\(index+1) / \(files.count)").monospacedDigit() }
            }.padding()
            ZStack {
                Color(white:0.055)
                if current == nil {
                    VStack(spacing:14) {
                        Image(nsImage:NSApplication.shared.applicationIconImage).resizable().scaledToFit().frame(width:92,height:92)
                        Text(folder == nil ? "Choose a photo folder" : "No photos left in this folder").font(.title2.bold())
                        Text("Open Folder   ·   ⇧⌘G to paste a path").foregroundStyle(.secondary)
                    }
                } else if let image {
                    Image(decorative:image,scale:1).resizable().scaledToFit()
                } else if failed { Text("Preview unavailable") }
                else { ProgressView() }
            }.task(id: [current?.path ?? "",generation.uuidString]) {
                image = nil
                failed = false
                guard let file = current else { return }
                let result = await Task.detached(priority:.userInitiated) { preview(file) }.value
                guard !Task.isCancelled else { return }
                image = result
                failed = result == nil
            }
            HStack(spacing:12) {
                Button { step(-1) } label: { Image(systemName:"chevron.left") }.disabled(index == 0)
                Button { step(1) } label: { Image(systemName:"chevron.right") }.disabled(index+1 >= files.count)
                VStack(alignment:.leading,spacing:3) {
                    Text(current?.lastPathComponent ?? "PhotoSort").fontWeight(.medium)
                    Text(status.isEmpty ? "← →  Browse    End  Archive    Delete  Bin" : status).font(.caption).foregroundStyle(.secondary)
                }.lineLimit(1).truncationMode(.middle)
                Spacer()
                Button { act(true) } label: { Label("Archive",systemImage:"archivebox") }
                    .tint(.mint).buttonStyle(.borderedProminent)
                    .disabled(image == nil || inArchive)
                    .help("Move to ~/Pictures/Archive (End)")
                Button { act(false) } label: { Image(systemName:"trash").foregroundStyle(.red) }
                    .disabled(image == nil).help("Move to Trash (Delete)")
            }.controlSize(.large).padding()
        }.frame(minWidth:650,minHeight:430).preferredColorScheme(.dark)
        .onAppear {
            NSApp.activate(ignoringOtherApps:true)
            monitor = NSEvent.addLocalMonitorForEvents(matching:.keyDown) { event in
                guard event.window == NSApp.keyWindow, !(event.window is NSPanel), NSApp.modalWindow == nil,
                      event.modifierFlags.intersection([.command,.option,.control]).isEmpty else { return event }
                switch event.keyCode {
                case 119, 51, 117:
                    if !event.isARepeat { act(event.keyCode == 119) }
                case 123: step(-1)
                case 124: step(1)
                default: return event
                }
                return nil
            }
        }.onDisappear { if let monitor { NSEvent.removeMonitor(monitor) } }
    }
}

@main struct PhotoSort: App {
    init() { NSApplication.shared.setActivationPolicy(.regular) }
    var body: some Scene {
        Window("PhotoSort",id:"viewer") { Viewer() }.defaultSize(width:1080,height:740)
    }
}
