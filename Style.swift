import SwiftUI

enum Paint {
    static func color(_ light:Int,_ dark:Int)->Color {
        Color(nsColor:NSColor(name:nil){ appearance in
            let hex=appearance.bestMatch(from:[.darkAqua,.aqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed:CGFloat(hex>>16)/255,green:CGFloat((hex>>8)&255)/255,blue:CGFloat(hex&255)/255,alpha:1)
        })
    }
    static let paper=color(0xfcfcfb,0x202428)
    static let ink=color(0x242a31,0xecf0f3)
    static let muted=color(0x606b76,0xb0bcc5)
    static let accent=color(0x425f70,0xb7d2df)
    static let mist=color(0xe9eff2,0x323d45)
    static let line=color(0xdfe3e5,0x41494e)
    static let caution=color(0x8b532e,0xe4b18a)
    static let positive=color(0x38695d,0x99ccbb)
    static var rule:some View {Rectangle().fill(line).frame(height:1)}
    static func icon(_ size:CGFloat)->some View {
        Image(nsImage:NSImage(named:"icon_128x128") ?? NSApp.applicationIconImage)
            .resizable().frame(width:size*1.24,height:size*1.24).frame(width:size,height:size)
    }
}
struct Flat:ButtonStyle {
    var primary=false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:12,weight:.semibold))
            .padding(.horizontal,13).frame(height:30)
            .foregroundStyle(primary ? Paint.paper : Paint.accent)
            .background(primary ? Paint.accent : Paint.mist,in:RoundedRectangle(cornerRadius:8))
            .opacity(configuration.isPressed ? 0.65 : 1)
    }
}
struct NavStrip:View {
    let labels:[String]
    let index:Int
    var warning=false
    let select:(Int)->Void
    var body:some View {
        HStack(spacing:0){
            ForEach(labels.indices,id:\.self){i in
                Button {select(i)} label:{
                    HStack(spacing:5) {
                        Text(labels[i]).font(.system(size:13,weight:i==index ? .semibold : .regular))
                        if warning && i==1 {Image(systemName:"exclamationmark.circle").foregroundStyle(Paint.caution)}
                    }.foregroundStyle(i==index ? Paint.accent : Paint.muted)
                        .frame(maxWidth:.infinity).frame(height:36).contentShape(Rectangle())
                        .overlay(alignment:.bottom){
                            if i==index {Capsule().fill(Paint.accent).frame(height:2).padding(.horizontal,10)}
                        }
                }.buttonStyle(.plain).accessibilityAddTraits(i==index ? .isSelected : [])
            }
        }.background(alignment:.bottom){Paint.rule}
    }
}
struct Heading:View {
    let title:String
    let symbol:String
    init(_ title:String,_ symbol:String){self.title=title;self.symbol=symbol}
    var body:some View {
        HStack(spacing:9){
            Image(systemName:symbol).font(.system(size:14,weight:.medium)).frame(width:18).foregroundStyle(Paint.accent)
            Text(title).font(.system(size:15,weight:.semibold))
        }.frame(height:26)
    }
}
struct Choice:View {
    let label:String
    @Binding var value:String
    let values:[String]
    var names:[String]=[]
    var body:some View {
        HStack {
            Text(label)
            Spacer()
            Menu {
                Picker(label,selection:$value){
                    ForEach(values.indices,id:\.self){i in Text(names.isEmpty ? values[i] : names[i]).tag(values[i])}
                }.pickerStyle(.inline)
            } label:{
                HStack(spacing:8) {
                    Text((names.isEmpty ? value : (values.firstIndex(of:value).map{names[$0]} ?? value)) + "\u{2003}\u{2002}")
                        .fontWeight(.medium)
                }.foregroundStyle(Paint.accent).padding(.horizontal,9).frame(height:30).contentShape(Rectangle())
            }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().accessibilityLabel(label).accessibilityValue(value)
                .overlay(alignment:.trailing){
                    Image(systemName:"chevron.up.chevron.down").font(.system(size:10,weight:.semibold))
                        .foregroundStyle(Paint.accent).allowsHitTesting(false)
                }
        }.frame(height:37)
    }
}
