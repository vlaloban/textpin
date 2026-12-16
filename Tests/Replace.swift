import SwiftUI
import Cocoa
@main struct ReplaceTest {
    @MainActor static func main() async throws {
        let _=NSApplication.shared
        guard AXIsProcessTrusted() else {throw error("Test requires Accessibility")}
        let fixture=Process()
        fixture.executableURL=URL(fileURLWithPath:CommandLine.arguments[1])
        try fixture.run()
        defer {if fixture.isRunning {fixture.terminate()}}
        let controller=Controller.shared
        controller.pid=fixture.processIdentifier
        for _ in 0..<50 {
            if controller.front(),let field=focus(controller.pid),attr(field,"AXSelectedText") as? String == "I am agree" {
                controller.target=field
                break
            }
            try await Task.sleep(for:.milliseconds(100))
        }
        guard let field=controller.target else {throw error("Fixture not focused")}
        controller.source="I am agree"
        controller.originalRange=selectedRange(field)
        controller.result="I agree"
        controller.explanation="Do not copy this note."
        controller.panel=NSPanel(contentRect:NSRect(origin:.zero,size:Card.size),styleMask:[.nonactivatingPanel,.borderless],backing:.buffered,defer:false)
        controller.panel.contentView=NSHostingView(rootView:Card(c:controller))
        controller.panel.orderFrontRegardless()
        try await Task.sleep(for:.milliseconds(200))
        controller.source="different"
        let stale=await controller.apply("bad")
        guard !stale else {throw error("Stale selection was accepted")}
        controller.source="I am agree"
        controller.replace()
        await controller.job?.value
        if let text=attr(field,"AXValue") as? String {
            print("Fixture:",text,"Warning:",controller.warning)
            guard text=="Before: I agree with you. After." else{exit(1)}
        } else {throw error("Could not read test field")}
        let board=NSPasteboard.withUniqueName()
        defer {board.releaseGlobally()}
        controller.result="I agree"
        controller.explanation="Do not copy this note."
        controller.copyAnswer(to:board)
        precondition(board.string(forType:.string)=="I agree")
        print("Replacement and copy passed")
    }
}
