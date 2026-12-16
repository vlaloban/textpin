import Foundation

struct Connection:Equatable {
    let provider:String
    let model:String
    let effort:String

    var api:Endpoint? {Endpoint.find(provider)}
    var label:String {api?.name ?? provider}
    static var current:Self {
        let provider=defaults.string(forKey:"provider") ?? "ChatGPT"
        if let item=Endpoint.find(provider) {return Self(provider:provider,model:item.model,effort:item.effort)}
        let model=Model.selected(provider)
        return Self(provider:provider,model:model.slug,effort:model.effort(defaults.string(forKey:"thinking") ?? "low"))
    }

    func verify() async throws {
        if provider.hasPrefix("api-") {
            guard let api else {throw Access.badURL}
            return try await api.check()
        }
        let claude=provider=="Claude"
        let process=Process(), output=Pipe()
        configure(process)
        process.currentDirectoryURL=FileManager.default.temporaryDirectory
        process.arguments=claude ? ["claude","auth","status","--json"] : ["codex","login","status"]
        process.standardInput=FileHandle.nullDevice
        process.standardOutput=output
        process.standardError=claude ? FileHandle.nullDevice : output.fileHandleForWriting
        try Task.checkCancellation()
        try process.run()
        DispatchQueue.global().asyncAfter(deadline:.now()+10){if process.isRunning {process.terminate()}}
        let data=output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        try Task.checkCancellation()
        if process.terminationStatus==127 {throw Access.missing}
        if claude {
            struct Auth:Decodable {let loggedIn:Bool}
            guard let auth=try? JSONDecoder().decode(Auth.self,from:data) else {throw Access.unknown}
            if !auth.loggedIn {throw Access.signedOut}
        } else {
            let text=String(decoding:data,as:UTF8.self).lowercased()
            if text.contains("not logged in"){throw Access.signedOut}
            guard text.contains("logged in") else {throw Access.unknown}
        }
        guard process.terminationStatus==0 else {throw Access.unknown}
        try Task.checkCancellation()
        _ = try await ask("","",0,"connection check",provider,"Reply only with OK.",model,effort,probe:true)
    }
}

func configure(_ p:Process){
    p.executableURL=URL(fileURLWithPath:"/usr/bin/env")
    var env=ProcessInfo.processInfo.environment
    env["PATH"]=installedPath+":/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
    env.removeValue(forKey:"CLAUDECODE")
    p.environment=env
}

enum Access:String,LocalizedError {
    case badURL="Check the API base URL"
    case key="Enter a valid API key"
    case keychain="Could not access the saved API key"
    case route="Check the URL, API format and model ID"
    case redirect="Redirect blocked. Enter the final URL"
    case format="Unexpected API response"
    case checking="Checking access…"
    case connected="Connected"
    case signedOut="Sign-in required"
    case denied="Model access denied"
    case unsupported="Model or thinking level unavailable"
    case limit="Usage limit reached"
    case missing="Command-line tool missing"
    case offline="Service unreachable"
    case unknown="Could not verify access"
    var errorDescription:String? {rawValue}
    static func failure(_ text:String,_ status:Int32)->Access {
        let message=text.lowercased()
        func has(_ terms:[String])->Bool {terms.contains{message.contains($0)}}
        if status==127 {return .missing}
        if has(["not logged in","please log in","please run /login","unauthorized","401 unauthorized","invalid authentication","authentication required","refresh token has expired","invalid api key"]){return .signedOut}
        if has(["usage limit","rate limit","quota","429 too many","credit balance"]){return .limit}
        if has(["403 forbidden","access denied","do not have access","does not have access","permission_denied","permission_error","not allowed to use"]){return .denied}
        if has(["not supported","unsupported","invalid model","model_not_found","model not found","does not exist","invalid effort"]){return .unsupported}
        if status==15 || has(["timed out","network error","connection failed","connection error","error sending request"]){return .offline}
        return .unknown
    }
}
