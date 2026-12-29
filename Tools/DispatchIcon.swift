import AppKit
// Draw every size directly, in a 1024 point artboard.
func rgb(_ n:Int,_ a:CGFloat=1)->NSColor {
    NSColor(srgbRed:CGFloat(n>>16)/255,green:CGFloat((n>>8)&255)/255,blue:CGFloat(n&255)/255,alpha:a)
}
func polygon(_ coords:[CGFloat])->NSBezierPath {
    let p=NSBezierPath()
    p.move(to:NSPoint(x:coords[0],y:coords[1]))
    for i in stride(from:2,to:coords.count,by:2){p.line(to:.init(x:coords[i],y:coords[i+1]))}
    p.close()
    return p
}
func gradient(_ path:NSBezierPath,_ a:Int,_ b:Int,_ angle:CGFloat=90){
    NSGradient(starting:rgb(a),ending:rgb(b))!.draw(in:path,angle:angle)
}
func draw(_ pixels:Int)->Data {
    let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:pixels,pixelsHigh:pixels,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    NSGraphicsContext.saveGraphicsState()
    let gc=NSGraphicsContext(bitmapImageRep:bitmap)!
    NSGraphicsContext.current=gc
    let ctx=gc.cgContext
    let scale=CGFloat(pixels)/1024
    ctx.translateBy(x:0,y:CGFloat(pixels));ctx.scaleBy(x:scale,y:-scale)
    let tile=NSBezierPath(roundedRect:NSRect(x:100,y:100,width:824,height:824),xRadius:190,yRadius:190)
    ctx.saveGState()
    ctx.setShadow(offset:CGSize(width:0,height:-15*scale),blur:29*scale,color:rgb(0x00184d,0.29).cgColor)
    rgb(0x1267df).setFill();tile.fill()
    ctx.restoreGState()
    gradient(tile,0x50bcff,0x0738d9,68)
    ctx.saveGState();tile.addClip()
    NSGradient(starting:rgb(0x93f2ff,0.52),ending:rgb(0x78cdff,0))!.draw(fromCenter:.init(x:215,y:95),radius:0,toCenter:.init(x:215,y:95),radius:600,options:[])
    rgb(0xffffff,0.32).setStroke();tile.lineWidth=13;tile.stroke()
    ctx.restoreGState()
    let lid=polygon([512,213,795,361,512,510,229,361])
    let left=polygon([227,394,496,536,496,819,227,671])
    let right=polygon([528,536,797,394,797,671,528,819])
    ctx.saveGState()
    ctx.setShadow(offset:CGSize(width:0,height:-15*scale),blur:23*scale,color:rgb(0x002488,0.32).cgColor)
    for p in [lid,left,right] {p.lineJoinStyle = .round;p.lineWidth=12;NSColor.white.set();p.fill();p.stroke()}
    ctx.restoreGState()
    gradient(left,0xf8fcff,0xb2d9ff,35)
    gradient(right,0xffffff,0xe5f1ff)
    gradient(lid,0xffffff,0xe7f5ff)
    gradient(polygon([342,302,412,265,697,413,627,450]),0x79caff,0x358bfa,40)
    let arrow=polygon([327,510,388,542,388,631,442,659,357,728,276,570,327,599])
    gradient(arrow,0x197afa,0x0747d7)
    if pixels>24 {
        let tape=polygon([627,484,697,447,697,523,662,518,627,562])
        gradient(tape,0x3a92fb,0x1c6ee5)
    }
    NSGraphicsContext.restoreGraphicsState()
    return bitmap.representation(using:.png,properties:[:])!
}
let dir=URL(fileURLWithPath:CommandLine.arguments[1])
try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
for s in [16,32,128,256,512] {
    for mult in [1,2] {
        let file="icon_\(s)x\(s)" + (mult==2 ? "@2x" : "") + ".png"
        try draw(s*mult).write(to:dir.appendingPathComponent(file))
    }
}
