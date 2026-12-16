import Cocoa
let app=NSApplication.shared
app.setActivationPolicy(.regular)
let main=NSMenu()
let edit=NSMenu(title:"Edit")
for (name,selector,key) in [("Paste","paste:","v"),("Copy","copy:","c")]{
    edit.addItem(withTitle:name,action:NSSelectorFromString(selector),keyEquivalent:key)
}
main.addItem(withTitle:"Test",action:nil,keyEquivalent:"").submenu=NSMenu(title:"Test")
main.addItem(withTitle:"Edit",action:nil,keyEquivalent:"").submenu=edit
app.mainMenu=main
let window=NSWindow(contentRect:NSRect(x:100,y:120,width:420,height:120),styleMask:[.titled],backing:.buffered,defer:false)
window.title="TextPin · Test field"
let field=NSTextView(frame:window.contentView!.bounds)
field.string="Before: I am agree with you. After."
field.font=NSFont.systemFont(ofSize:16)
window.contentView=field
window.makeKeyAndOrderFront(nil)
window.makeFirstResponder(field)
field.setSelectedRange(NSRange(location:8,length:10))
app.activate(ignoringOtherApps:true)
DispatchQueue.main.asyncAfter(deadline:.now()+12){exit(0)}
app.run()
