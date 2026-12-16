import Foundation
@main struct APITest {
    static func main() async throws {
        let response = #"{"replacement":"I agree","explanation":"No auxiliary verb needed."}"#
        let parsed = Answer.parse("```json\n"+response+"\n```",mode:2)!
        precondition(parsed.replacement=="I agree" && parsed.explanation=="No auxiliary verb needed.")
        precondition(parsed.insertion(for:" I am agree  ")==" I agree  ")
        precondition(Answer.parse(response,mode:3)?.replacement=="")
        precondition(Answer.parse("I agree. Here is why.",mode:0)==nil)
        precondition(Answer.parse(#"{"replacement":"","explanation":"Just a note."}"#,mode:0)?.replacement=="")
        let local="http://127.0.0.1:"+CommandLine.arguments[1]
        var item=Endpoint()
        item.name="TextPin temporary test"
        item.base=local+"/v1/chat/completions"
        item.model="demo"
        precondition((try? Endpoint.normalize("http://example.org/v1"))==nil)
        precondition((try? Endpoint.normalize("https://example.org/v1?key=x"))==nil)
        do {_=try await item.list("invalid");fatalError()} catch Access.key {}
        let models=try await item.list("test-only")
        precondition(models==["demo"])
        try item.saveKey("test-only")
        defer {try? item.deleteKey();defaults.removeObject(forKey:"endpoints")}
        let data=try JSONEncoder().encode([item])
        precondition(!String(decoding:data,as:UTF8.self).contains("test-only"))
        defaults.set(data,forKey:"endpoints")
        defaults.set(true,forKey:"ocr")
        try await Connection(provider:item.id,model:"demo",effort:"omit").verify()
        let answer=try await ask("hello","private screen",1,"test",item.id,"test","demo","omit")
        precondition(answer=="OK")
        item.responses=true
        item.effort="low"
        try await item.check()
        item.base=local+"/redirect"
        do {_=try await item.list("test-only");fatalError()} catch Access.redirect {}
        print("API checks passed")
    }
}
