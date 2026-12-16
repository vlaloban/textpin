import Foundation

// Resolve command-line tools on the Mac that runs TextPin.
let installedPath:String = {
    let home=FileManager.default.homeDirectoryForCurrentUser
    let nvm=home.appendingPathComponent(".nvm/versions/node")
    let versions=(try? FileManager.default.contentsOfDirectory(atPath:nvm.path)) ?? []
    var dirs=[".local/bin",".volta/bin",".npm-global/bin",".bun/bin",".asdf/shims"].map{home.appendingPathComponent($0).path}
    dirs += ["/opt/homebrew/bin","/usr/local/bin"]
    for version in versions.sorted(by:{$0.localizedStandardCompare($1) == .orderedDescending}) where version.hasPrefix("v") {
        dirs.append(nvm.appendingPathComponent(version).appendingPathComponent("bin").path)
    }
    return dirs.filter{!$0.contains(":")}.joined(separator:":")
}()
