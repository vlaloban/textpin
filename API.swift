import SwiftUI
import Security

struct Endpoint:Identifiable,Codable,Equatable {
    var id="api-"+UUID().uuidString
    var name=""
    var base="https://api.openai.com/v1"
    var model=""
    var models:[String]=[]
    var effort="omit"
    var responses=false
    var screen=false
    var credential=UUID().uuidString
    static let levels=["omit","low","medium","high","minimal","xhigh","none"]
    static let labels=["Do not send","Low","Medium","High","Minimal","Extra high","None"]
    static func decode(_ data:Data?)->[Self] {
        guard let data else{return []}
        return (try? JSONDecoder().decode([Self].self,from:data)) ?? []
    }
    static var saved:[Self]{decode(defaults.data(forKey:"endpoints"))}
    static func find(_ id:String)->Self? {saved.first{$0.id==id}}
    static func normalize(_ raw:String)throws->String {
        let input=raw.trimmingCharacters(in:.whitespacesAndNewlines)
        guard var url=URLComponents(string:input),let host=url.host,!host.isEmpty,
              url.user==nil,url.password==nil,url.query==nil,url.fragment==nil,
              url.scheme=="https" || (url.scheme=="http" && ["127.0.0.1","localhost","[::1]"].contains(host)) else {throw Access.badURL}
        while url.path.hasSuffix("/") {url.path.removeLast()}
        for suffix in ["/chat/completions","/responses","/models"] where url.path.hasSuffix(suffix) {url.path.removeLast(suffix.count)}
        guard let result=url.url?.absoluteString else{throw Access.badURL}
        return result
    }
    var query:[String:Any] {
        [kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:"local.vladimir.TextPin.API",kSecAttrAccount as String:credential]
    }
    func readKey()throws->String {
        var q=query
        q[kSecReturnData as String]=true
        var item:CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary,&item)==errSecSuccess,let data=item as? Data,let key=String(data:data,encoding:.utf8) else{throw Access.keychain}
        return key
    }
    func saveKey(_ key:String)throws {
        var q=query
        q[kSecAttrLabel as String]="TextPin • "+name
        q[kSecValueData as String]=Data(key.utf8)
        guard SecItemAdd(q as CFDictionary,nil)==errSecSuccess else{throw Access.keychain}
    }
    func deleteKey()throws {
        let result=SecItemDelete(query as CFDictionary)
        guard result==errSecSuccess || result==errSecItemNotFound else{throw Access.keychain}
    }
    func request(_ route:String,key:String,body:[String:Any]?=nil) async throws -> [String:Any] {
        guard let url=URL(string:try Self.normalize(base)+"/"+route) else {throw Access.badURL}
        var req=URLRequest(url:url,timeoutInterval:60)
        guard !key.contains(where:{$0.isWhitespace}) else {throw Access.key}
        if !key.isEmpty {req.setValue("Bearer "+key,forHTTPHeaderField:"Authorization")}
        if let body {
            req.httpMethod="POST"
            req.httpBody=try JSONSerialization.data(withJSONObject:body)
            req.setValue("application/json",forHTTPHeaderField:"Content-Type")
        }
        let config=URLSessionConfiguration.ephemeral
        config.httpCookieStorage=nil
        config.urlCredentialStorage=nil
        config.urlCache=nil
        let session=URLSession(configuration:config,delegate:NoRedirect(),delegateQueue:nil)
        defer {session.invalidateAndCancel()}
        let result:(Data,URLResponse)
        do {result=try await session.data(for:req)} catch {throw Access.offline}
        guard let http=result.1 as? HTTPURLResponse else{throw Access.unknown}
        switch http.statusCode {
        case 200...299:break
        case 401:throw Access.key
        case 403:throw Access.denied
        case 404,405:throw Access.route
        case 429:throw Access.limit
        case 400,422:throw Access.unsupported
        case 300...399:throw Access.redirect
        default:throw Access.offline
        }
        guard let json=try? JSONSerialization.jsonObject(with:result.0) as? [String:Any] else{throw Access.format}
        return json
    }
    func list(_ key:String) async throws->[String]{
        let json=try await request("models",key:key)
        let ids=(json["data"] as? [[String:Any]] ?? []).compactMap{$0["id"] as? String}.filter{!$0.isEmpty}
        guard !ids.isEmpty else{throw Access.format}
        return Array(Set(ids)).sorted()
    }
    func complete(_ system:String,_ user:String,key:String?=nil) async throws->String {
        var body:[String:Any]=["model":model]
        if responses {
            body["instructions"]=system
            body["input"]=user
            body["store"]=false
            if effort != "omit" {body["reasoning"]=["effort":effort]}
        } else {
            body["messages"]=[["role":"system","content":system],["role":"user","content":user]]
            if effort != "omit" {body["reasoning_effort"]=effort}
        }
        let json=try await request(responses ? "responses":"chat/completions",key:key ?? readKey(),body:body)
        let message=(json["choices"] as? [[String:Any]])?.first?["message"] as? [String:Any]
        let parts=responses ? (json["output"] as? [[String:Any]] ?? []).flatMap{$0["content"] as? [[String:Any]] ?? []} : message?["content"] as? [[String:Any]] ?? []
        let text=(message?["content"] as? String ?? parts.compactMap{$0["text"] as? String}.joined(separator:"\n")).trimmingCharacters(in:.whitespacesAndNewlines)
        guard !text.isEmpty else {throw Access.format}
        return text
    }
    func check(_ key:String?=nil) async throws {
        let reply=try await complete("Reply only with OK.","Connection check",key:key)
        guard reply.uppercased().trimmingCharacters(in:.punctuationCharacters)=="OK" else{throw Access.unknown}
    }
}

final class NoRedirect:NSObject,URLSessionTaskDelegate {
    func urlSession(_ session:URLSession,task:URLSessionTask,willPerformHTTPRedirection response:HTTPURLResponse,newRequest request:URLRequest,completionHandler:@escaping (URLRequest?)->Void){completionHandler(nil)}
}

struct APIEditor:View {
    let original:Endpoint
    let finish:(Endpoint?,Bool)->Void
    @State var draft:Endpoint
    @State var secret=""
    @State var notice=""
    @State var busy=false
    @State var confirm=false
    @State var task:Task<Void,Never>?
    @Environment(\.dismiss) var dismiss
    var existing:Bool {Endpoint.find(original.id) != nil}
    var canReuse:Bool {existing && (try? Endpoint.normalize(draft.base))==original.base}
    init(_ endpoint:Endpoint,finish:@escaping (Endpoint?,Bool)->Void){
        original=endpoint
        _draft=State(initialValue:endpoint)
        self.finish=finish
    }
    func submit(_ list:Bool){
        notice=""
        busy=true
        task=Task { @MainActor in
            defer {busy=false}
            do {
                var item=draft
                item.base=try Endpoint.normalize(item.base)
                item.name=item.name.trimmingCharacters(in:.whitespacesAndNewlines)
                item.model=item.model.trimmingCharacters(in:.whitespacesAndNewlines)
                if item.name.isEmpty {item.name=URL(string:item.base)?.host ?? "API"}
                let entered=secret.trimmingCharacters(in:.whitespacesAndNewlines)
                let reuse=canReuse && entered.isEmpty
                let key=try reuse ? original.readKey() : entered
                guard !key.isEmpty || item.base.hasPrefix("http://") else{throw Access.key}
                if list {
                    let ids=try await item.list(key)
                    try Task.checkCancellation()
                    draft.models=ids
                    notice="Found \(ids.count) models. Choose a model or enter its ID."
                } else {
                    guard !item.model.isEmpty else{throw error("Enter the model ID.")}
                    try await item.check(key)
                    try Task.checkCancellation()
                    if !reuse {
                        item.credential=UUID().uuidString
                        try item.saveKey(key)
                        if existing {
                            do {try original.deleteKey()} catch {try? item.deleteKey();throw error}
                        }
                    }
                    secret=""
                    finish(item,true)
                    dismiss()
                }
            } catch {
                if !Task.isCancelled {notice=error.localizedDescription+(list ? ". You can enter the model ID manually." : "")}
            }
        }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:14){
            Heading(existing ? "Edit API provider":"Add API provider","network")
            VStack(alignment:.leading,spacing:10){
                TextField("Provider name",text:$draft.name)
                Text("Base URL").fontWeight(.medium)
                TextField("https://api.openai.com/v1",text:$draft.base)
                    .onChange(of:draft.base){secret="";draft.models=[];notice=""}
                Text("API key").fontWeight(.medium)
                HStack {
                    SecureField(canReuse ? "Leave blank to keep saved key" : "Paste API key",text:$secret)
                    Button("Paste"){secret=NSPasteboard.general.string(forType:.string) ?? ""}
                }
                Text("Stored in macOS Keychain. Use HTTPS or a local HTTP server.").font(.caption).foregroundStyle(Paint.muted)
                Picker("API format",selection:$draft.responses){
                    Text("Chat Completions").tag(false)
                    Text("Responses").tag(true)
                }
                HStack {
                    TextField("Model ID",text:$draft.model)
                    if !draft.models.isEmpty {
                        Menu("Choose"){ForEach(draft.models,id:\.self){id in Button(id){draft.model=id}}}.fixedSize()
                    }
                    Button("Load models"){submit(true)}
                }
                Choice(label:"Thinking",value:$draft.effort,values:Endpoint.levels,names:Endpoint.labels)
                Toggle("Allow screen context for this provider",isOn:$draft.screen)
                Text("Only the test message is sent when connecting. Normal requests include your selection and app name. Screen text also requires permission in TextPin.").font(.caption).foregroundStyle(Paint.muted).fixedSize(horizontal:false,vertical:true)
            }.disabled(busy).textFieldStyle(.roundedBorder)
            if busy {ProgressView().controlSize(.small)}
            else if !notice.isEmpty {Text(notice).font(.caption).foregroundStyle(Paint.muted).fixedSize(horizontal:false,vertical:true)}
            Paint.rule
            HStack {
                if existing {Button("Remove"){confirm=true}.disabled(busy)}
                Spacer()
                Button("Cancel"){task?.cancel();dismiss()}.keyboardShortcut(.cancelAction)
                Button("Test and save"){submit(false)}.buttonStyle(Flat(primary:true)).disabled(busy)
            }
        }.padding(24).frame(width:464).background(Paint.paper).foregroundStyle(Paint.ink).buttonStyle(Flat())
        .onDisappear{task?.cancel()}
        .alert("Remove this provider and its saved key?",isPresented:$confirm){
            Button("Remove",role:.destructive){
                do {try original.deleteKey();finish(nil,false);dismiss()} catch {notice=error.localizedDescription}
            }
            Button("Cancel",role:.cancel){}
        }
    }
}
