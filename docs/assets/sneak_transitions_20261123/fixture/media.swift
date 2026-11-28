import Foundation
import AppKit
import ImageIO
import CoreGraphics
struct Shot:Decodable { let time:Double;let stage:String;let path:String }
let root="/private/tmp/rq-sneak-idle-blend-20261123"
let out="/Users/aleksey/Code/Requiem/Requiem/docs/assets/sneak_transitions_20261123"
let manifest=try JSONDecoder().decode([String:[String:[Shot]]].self,from:Data(contentsOf:URL(fileURLWithPath:root+"/media-manifest.json")))
func context(_ w:Int,_ h:Int)->CGContext { let c=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!;c.setFillColor(CGColor(gray:0.12,alpha:1));c.fill(CGRect(x:0,y:0,width:w,height:h));return c }
func crop(_ path:String)->CGImage {let s=CGImageSourceCreateWithURL(URL(fileURLWithPath:path) as CFURL,nil)!;return CGImageSourceCreateImageAtIndex(s,0,nil)!.cropping(to:CGRect(x:190,y:10,width:420,height:570))!}
func label(_ text:String,_ x:Double,_ y:Double,_ c:CGContext){NSGraphicsContext.saveGraphicsState();NSGraphicsContext.current=NSGraphicsContext(cgContext:c,flipped:false);(text as NSString).draw(at:NSPoint(x:x,y:y),withAttributes:[.font:NSFont.systemFont(ofSize:11),.foregroundColor:NSColor.white]);NSGraphicsContext.restoreGraphicsState()}
for (mode,series) in manifest {
 let male=series["Male"]!,female=series["Female"]!,n=min(male.count,female.count)
 let gif=CGImageDestinationCreateWithURL(URL(fileURLWithPath:out+"/"+mode+".gif") as CFURL,"com.compuserve.gif" as CFString,n,nil)!
 CGImageDestinationSetProperties(gif,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary)
 let sheet=context(n*240,612)
 for i in 0..<n {
  let pair=context(630,452)
  for (col,sex) in ["Male","Female"].enumerated(){let row=series[sex]![i];let image=crop(row.path);pair.draw(image,in:CGRect(x:col*315,y:0,width:315,height:428));label("\(sex) Robert | OpenMW | \(mode)",Double(col*315+8),434,pair)
   let y=sex=="Male" ? 306 : 0
   sheet.draw(image,in:CGRect(x:i*240,y:y,width:210,height:285));label(String(format:"%@ %.3fs",sex,row.time),Double(i*240+4),Double(y+290),sheet)
  }
  let delay=i+1<n ? male[i+1].time-male[i].time : 0.25
  CGImageDestinationAddImage(gif,pair.makeImage()!,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:delay,kCGImagePropertyGIFUnclampedDelayTime:delay]] as CFDictionary)
 }
 assert(CGImageDestinationFinalize(gif))
 let png=CGImageDestinationCreateWithURL(URL(fileURLWithPath:out+"/"+mode+"-contact.png") as CFURL,"public.png" as CFString,1,nil)!
 CGImageDestinationAddImage(png,sheet.makeImage()!,nil);assert(CGImageDestinationFinalize(png));print("Saved",mode,n,"native frames")
}
