import Cocoa
import Carbon

struct BindingKeys:Codable {
    var codes:[UInt16]
    var names:[String]
    var flags:UInt
    static let mask:NSEvent.ModifierFlags = [.control,.option,.shift,.command]
    static let symbols:[(NSEvent.ModifierFlags,String,Int)] = [(.control,"⌃",controlKey),(.option,"⌥",optionKey),(.shift,"⇧",shiftKey),(.command,"⌘",cmdKey)]
    var modifiers:[(NSEvent.ModifierFlags,String,Int)] { Self.symbols.filter{flags & $0.0.rawValue != 0} }
    var label:String {modifiers.map{$0.1}.joined()+names.joined(separator:" + ")}
    static func saved()->Self {
        if let data=defaults.data(forKey:"binding"),let value=try? JSONDecoder().decode(Self.self,from:data){return value}
        let m=defaults.integer(forKey:"mod")
        let name=m==0 ? "Space" : defaults.string(forKey:"key") ?? "T"
        let options:[NSEvent.ModifierFlags]=[.option,[.control,.option],[.command,.shift],[.command,.option]]
        return Self(codes:[UInt16(keys[name] ?? 49)],names:[name],flags:options[m].rawValue)
    }
    static func name(_ e:NSEvent)->String {
        let special:[UInt16:String]=[36:"Return",48:"Tab",49:"Space",51:"Delete",53:"Esc",76:"Enter",117:"Forward Delete",123:"Left",124:"Right",125:"Down",126:"Up",115:"Home",119:"End",116:"Page Up",121:"Page Down"]
        if let s=special[e.keyCode]{return s}
        if let s=e.characters(byApplyingModifiers:[])?.uppercased(),let v=s.unicodeScalars.first?.value {
            if (0xf704...0xf726).contains(v){return "F\(v-0xf704+1)"}
            if v>=32 && v<0xf700 {return s}
        }
        return "Key \(e.keyCode)"
    }
}

@MainActor final class Shortcut:ObservableObject {
    @Published var value=BindingKeys.saved()
    @Published var draft:BindingKeys?
    @Published var active=false
    @Published var issue=""
    var monitor:Any?
    var hot:EventHotKeyRef?
    var tap:CFMachPort?
    var pending:CGEvent?
    var suppressed=Set<UInt16>()
    var armed=false
    var handler:EventHandlerRef?
    func uninstall(){
        if let hot {UnregisterEventHotKey(hot);self.hot=nil}
        if let tap {CFMachPortInvalidate(tap);self.tap=nil}
        pending=nil; suppressed=[]; armed=false;active=false
    }
    func install(){
        uninstall()
        if value.codes.count==1 {
            if handler==nil {
                var spec=EventTypeSpec(eventClass:OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
                InstallEventHandler(GetApplicationEventTarget(),{_,_,_ in
                    Task { @MainActor in Controller.shared.start() }
                    return noErr
                },1,&spec,nil,&handler)
            }
            let flags=value.modifiers.reduce(0){$0 | $1.2}
            active=RegisterEventHotKey(UInt32(value.codes[0]),UInt32(flags),EventHotKeyID(signature:123456,id:1),GetApplicationEventTarget(),0,&hot)==noErr
            return
        }
        guard AXIsProcessTrusted() else{return}
        let mask:CGEventMask = [CGEventType.keyDown,.keyUp,.flagsChanged,.leftMouseDown,.rightMouseDown].reduce(0){$0 | (1 << $1.rawValue)}
        tap=CGEvent.tapCreate(tap:.cgSessionEventTap,place:.headInsertEventTap,options:.defaultTap,eventsOfInterest:mask,callback:{_,type,event,_ in
            MainActor.assumeIsolated {
                Controller.shared.shortcut.handle(type,event) ? nil : Unmanaged.passUnretained(event)
            }
        },userInfo:nil)
        if let tap {
            CFRunLoopAddSource(CFRunLoopGetMain(),CFMachPortCreateRunLoopSource(nil,tap,0),.commonModes)
            active=true
        }
    }
    func flush(){
        guard let event=pending else{return}
        pending=nil
        event.setIntegerValueField(.eventSourceUserData,value:0x54504e)
        event.post(tap:.cghidEventTap)
    }
    func handle(_ type:CGEventType,_ e:CGEvent)->Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap {CGEvent.tapEnable(tap:tap,enable:true)}
            pending=nil;suppressed=[];armed=false;return false
        }
        if e.getIntegerValueField(.eventSourceUserData)==0x54504e {return false}
        let flags=UInt(e.flags.rawValue) & BindingKeys.mask.rawValue
        let code=UInt16(truncatingIfNeeded:e.getIntegerValueField(.keyboardEventKeycode))
        if value.codes.isEmpty {
            if type == .flagsChanged {
                if flags==value.flags {armed=true}
                else if flags==0 && armed {armed=false;fire()}
                else if flags & ~value.flags != 0 {armed=false}
            } else if type != .keyUp {armed=false}
            return false
        }
        if type == .keyUp && suppressed.remove(code) != nil {return true}
        if type == .keyDown && suppressed.contains(code) {return true}
        if let first=pending {
            let previous=UInt16(first.getIntegerValueField(.keyboardEventKeycode))
            if type == .keyDown && flags==value.flags && value.codes.contains(code) && previous != code {
                pending=nil;suppressed=[previous,code];fire();return true
            }
            flush()
            if type == .keyUp || type == .keyDown {
                let copy=e.copy()
                copy?.setIntegerValueField(.eventSourceUserData,value:0x54504e)
                copy?.post(tap:.cghidEventTap)
                return copy != nil
            }
        }
        if type == .keyDown && flags==value.flags && value.codes.contains(code) && e.getIntegerValueField(.keyboardEventAutorepeat)==0,let copy=e.copy(){
            pending=copy
            DispatchQueue.main.asyncAfter(deadline:.now()+0.16){[weak self] in
                if self?.pending === copy {self?.flush()}
            }
            return true
        }
        return false
    }
    func fire(){DispatchQueue.main.async {Controller.shared.start()}}
    func record(){
        uninstall();issue=""
        draft=BindingKeys(codes:[],names:[],flags:0)
        monitor=NSEvent.addLocalMonitorForEvents(matching:[.keyDown,.keyUp,.flagsChanged]){[weak self] e in
            guard let self, var d=self.draft else{return e}
            let flags=e.modifierFlags.intersection(BindingKeys.mask).rawValue
            if e.type == .keyDown && !e.isARepeat && !d.codes.contains(e.keyCode) {
                d.flags=flags;d.codes.append(e.keyCode);d.names.append(BindingKeys.name(e))
            } else if e.type == .flagsChanged && d.codes.isEmpty && flags.nonzeroBitCount>d.flags.nonzeroBitCount {d.flags=flags}
            self.draft=d
            if d.codes.count==2 || (e.type == .keyUp && d.codes.contains(e.keyCode)) || (e.type == .flagsChanged && d.codes.isEmpty && d.flags != 0 && flags==0) {self.finish(true)}
            return nil
        }
    }
    func finish(_ save:Bool){
        guard let draft else{return}
        if let monitor {NSEvent.removeMonitor(monitor);self.monitor=nil}
        self.draft=nil
        let previous=value
        if save {value=draft}
        install()
        if save && active {defaults.set(try? JSONEncoder().encode(value),forKey:"binding")}
        else if save {
            issue="Shortcut unavailable. Check Accessibility or try another combination."
            value=previous;install()
        }
    }
}
