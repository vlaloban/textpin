import AppKit

// The stem of the T doubles as a bookmark. All coordinates use a 1024-unit square.
func render(_ size:Int, markOnly:Bool=false, file:String) throws {
    let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:size,pixelsHigh:size,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    let ctx=NSGraphicsContext(bitmapImageRep:bitmap)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current=ctx
    let scale=CGFloat(size)/(markOnly ? 640 : 1024)
    ctx.cgContext.scaleBy(x:scale,y:scale)
    if markOnly {ctx.cgContext.translateBy(x:-192,y:-192)}
    else {
        NSColor(srgbRed:0.246,green:0.354,blue:0.416,alpha:1).setFill()
        NSBezierPath(roundedRect:NSRect(x:100,y:100,width:824,height:824),xRadius:192,yRadius:192).fill()
    }
    (markOnly ? NSColor.black : NSColor.white).setFill()
    let path=NSBezierPath()
    path.move(to:.init(x:266,y:748))
    path.line(to:.init(x:758,y:748))
    path.curve(to:.init(x:782,y:724),controlPoint1:.init(x:772,y:748),controlPoint2:.init(x:782,y:738))
    path.line(to:.init(x:782,y:620))
    path.line(to:.init(x:596,y:620))
    path.line(to:.init(x:596,y:252))
    path.line(to:.init(x:512,y:313))
    path.line(to:.init(x:428,y:252))
    path.line(to:.init(x:428,y:620))
    path.line(to:.init(x:242,y:620))
    path.line(to:.init(x:242,y:724))
    path.curve(to:.init(x:266,y:748),controlPoint1:.init(x:242,y:738),controlPoint2:.init(x:252,y:748))
    path.close()
    path.fill()
    NSGraphicsContext.restoreGraphicsState()
    try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:file))
}
let out=CommandLine.arguments[1]
for n in [16,32,128,256,512] {
    for s in 1...2 {
        try render(n*s,file:out+"/TextPin.iconset/icon_\(n)x\(n)"+(s==2 ? "@2x":"")+".png")
    }
}
try render(64,markOnly:true,file:out+"/Mark.png")
