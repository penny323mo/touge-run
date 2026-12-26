// Original roadside art for Touge Run. Offline only. The eight 480 x 220
// faces share one texture. Extended edges keep neighbouring signs out of mips.
#include <CoreGraphics/CoreGraphics.h>
#include <CoreText/CoreText.h>
#include <ImageIO/ImageIO.h>
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>

namespace {
using Ink = std::uint32_t;
constexpr int edge = 1024;
constexpr Ink cream = 0xfff5d9, paper = 0xfffefd, navy = 0x0b223e;
constexpr double pi = 3.141592653589793;
CGContextRef c;
CTFontRef face;

void ink(Ink v) {
    double r = (v >> 16) / 255., g = (v >> 8 & 255) / 255., b = (v & 255) / 255.;
    CGContextSetRGBFillColor(c, r, g, b, 1);
    CGContextSetRGBStrokeColor(c, r, g, b, 1);
}
void rect(Ink v, double x, double y, double w, double h, double radius = 0) {
    ink(v);
    CGRect box = CGRectMake(x, y, w, h);
    if (!radius) { CGContextFillRect(c, box); return; }
    auto p = CGPathCreateWithRoundedRect(box, radius, radius, nullptr);
    CGContextAddPath(c, p);
    CGContextFillPath(c);
    CGPathRelease(p);
}
void oval(Ink v, double x, double y, double rx, double ry) {
    ink(v);
    CGContextFillEllipseInRect(c, CGRectMake(x-rx, y-ry, rx*2, ry*2));
}
void path(Ink v, std::initializer_list<CGPoint> points, double stroke = 0) {
    ink(v);
    CGContextBeginPath(c);
    CGContextAddLines(c, points.begin(), points.size());
    if (stroke) {
        CGContextSetLineWidth(c, stroke);
        CGContextStrokePath(c);
    } else CGContextFillPath(c);
}
void ring(Ink v, double x, double y, double r, double stroke) {
    ink(v);
    CGContextSetLineWidth(c, stroke);
    CGContextStrokeEllipseInRect(c, CGRectMake(x-r, y-r, 2*r, 2*r));
}
void tilt(double x, double y, double angle) {
    CGContextSaveGState(c);
    CGContextTranslateCTM(c, x, y);
    CGContextRotateCTM(c, angle);
}
void restore() { CGContextRestoreGState(c); }

// Position the actual glyph outlines from the bundled OFL font, with no
// system substitution. Four- and five-character names share a safe area.
void text(const std::string& str, Ink v, double x, double y, double w, double h,
          double slant = 0, double weight = 0) {
    auto s = CFStringCreateWithCString(nullptr, str.c_str(), kCFStringEncodingUTF8);
    if (!s) throw std::runtime_error("Invalid UTF-8");
    auto n = CFStringGetLength(s);
    std::vector<UniChar> chars(n);
    std::vector<CGGlyph> glyph(n);
    std::vector<CGSize> width(n);
    CFStringGetCharacters(s, CFRangeMake(0,n), chars.data());
    CFRelease(s);
    if (!CTFontGetGlyphsForCharacters(face, chars.data(), glyph.data(), n))
        throw std::runtime_error("Missing print glyph in " + str);
    CTFontGetAdvancesForGlyphs(face, kCTFontOrientationHorizontal, glyph.data(), width.data(), n);
    auto line = CGPathCreateMutable();
    double cursor = 0;
    for (int i = 0; i < n; ++i) {
        auto t = CGAffineTransformMake(1, 0, slant, 1, cursor, 0);
        auto outline = CTFontCreatePathForGlyph(face, glyph[i], &t);
        if (outline) {
            CGPathAddPath(line, nullptr, outline);
            CGPathRelease(outline);
        }
        cursor += width[i].width;
    }
    auto box = CGPathGetPathBoundingBox(line);
    if (CGRectIsEmpty(box)) throw std::runtime_error("Empty label");
    auto sy = std::min(h / box.size.height, 1.2 * w / box.size.width);
    auto sx = std::min(w / box.size.width, sy * 1.18);
    CGContextSaveGState(c);
    CGContextTranslateCTM(c, x + w/2, y + h/2);
    CGContextScaleCTM(c, sx, -sy);
    CGContextTranslateCTM(c, -CGRectGetMidX(box), -CGRectGetMidY(box));
    CGContextAddPath(c, line);
    ink(v);
    CGContextSetLineWidth(c, weight / sy);
    CGContextDrawPath(c, weight ? kCGPathFillStroke : kCGPathFill);
    restore();
    CGPathRelease(line);
}
struct Label { std::string name, detail; };

void soda(const Label &t) {
    rect(0x004fc0,0,0,480,220);
    oval(0x00bedb,385,123,129,141);
    path(0xecffaf,{{0,174},{480,89},{480,117},{0,199}});
    path(0x082c87,{{0,185},{480,105},{480,220},{0,220}});
    for (int i=0; i<8; ++i)
        ring(0xbcfff6, 320+(i*47)%151, 18+(i*53)%184, 4+i%4*3, 2.7);
    tilt(390,110,0.24);
    rect(0x00385f,-19,-94,38,11,3);
    path(paper,{{-16,-81},{16,-81},{19,-49},{34,-30},{34,80},{24,90},{-24,90},{-34,80},{-34,-30},{-19,-49}});
    rect(0x05a8b2,-27,-30,54,107,8);
    rect(0x0342b3,-31,-16,62,49,3);
    path(0xeaff67,{{-31,18},{-9,-6},{3,4},{17,-10},{31,-13},{4,22},{-9,13}});
    rect(0xafffff,-20,46,5,21,2);
    restore();
    tilt(14,55,-0.107);
    text(t.name,0x082c87,4,7,302,86,0.12,4);
    text(t.name,paper,0,0,302,86,0.12,3);
    restore();
    text(t.detail,paper,13,186,296,22,0,0.7);
}
void tyre(const Label &t) {
    rect(0x131820,0,0,480,220);
    path(0xee4227,{{0,0},{134,0},{69,220},{0,220}});
    for(int i=0;i<3;++i){
        double y=35+56*i;
        path(0xffc83b,{{0,y+20},{101,y},{96,y+16},{0,y+39}});
    }
    tilt(85,108,-0.24);
    oval(0x0c0f14,0,0,73,84);
    CGContextScaleCTM(c,0.85,1);
    ring(0x656c72,0,0,66,7);
    for(int i=0;i<24;++i){
        CGContextRotateCTM(c,pi/12);
        path(0x424750,{{-3,74},{2,81}},5);
    }
    oval(0x929fa9,0,0,47,47);
    oval(0x202632,0,0,40,40);
    for(int i=0;i<6;++i){
        CGContextRotateCTM(c,pi/3);
        path(0xcfdbdc,{{-7,5},{1,42},{10,42},{6,0}});
    }
    oval(0xe85827,0,0,12,12);
    restore();
    rect(0xf6bd1d,169,25,287,6);
    text(t.name,0xffd43e,162,51,299,85,0.19,3);
    text(t.detail,cream,165,159,295,24,0,0.7);
    rect(0xee4227,162,196,298,5);
}
void espresso(const Label &t) {
    rect(0x362223,0,0,480,220);
    oval(0x96533d,390,21,153,161);
    oval(0xf7a666,384,76,70,70);
    path(0x2b4741,{{240,146},{320,73},{372,126},{409,89},{480,150},{480,220},{240,220}});
    ring(cream,436,131,20,10);
    rect(cream,321,111,110,69,23);
    rect(cream,321,107,110,31);
    oval(0x522c24,376,107,55,13);
    oval(0xd99156,376,105,42,8);
    rect(cream,304,183,149,7,3);
    for(int i=0;i<2;++i){
        double x=365+i*22;
        CGContextBeginPath(c);
        CGContextMoveToPoint(c,x,84);
        CGContextAddCurveToPoint(c,x+23,59,x-23,60,x+6,33);
        ink(cream); CGContextSetLineWidth(c,6); CGContextStrokePath(c);
    }
    rect(0xde9a63,25,37,95,4);
    text(t.name,cream,21,62,272,68,0,2);
    text(t.detail,0xffca96,22,154,271,22,0,0.55);
}
void cafe(const Label &t) {
    rect(0xb71928,0,0,480,220);
    for(double x=0;x<480;x+=40)rect(cream,x,0,20,17);
    rect(cream,0,201,480,6);
    rect(0x046c65,0,207,480,13);
    oval(cream,87,112,76,76);
    oval(0x027f75,87,113,67,67);
    oval(0xeaf8e2,87,146,60,14);
    oval(0x8b3c1c,87,131,55,18);
    rect(0xffd55e,37,112,100,22,6);
    path(0xfff388,{{46,120},{113,120},{80,141}});
    oval(0xffb736,87,100,55,33);
    rect(0xffb736,32,96,110,17,6);
    CGContextSaveGState(c);
    CGContextAddEllipseInRect(c,CGRectMake(32,67,110,66));
    CGContextClip(c);
    CGContextClipToRect(c,CGRectMake(32,67,110,43));
    for(double x=9;x<140;x+=25){
        path(0xd47823,{{x,68},{x+40,111}},4);
        path(0xd47823,{{x+40,68},{x,111}},4);
    }
    restore();
    text(t.name,cream,172,45,288,81,0,3);
    rect(cream,175,141,281,40,4);
    text(t.detail,0x92252a,185,149,261,23,0,0.8);
}

void parcel(const Label &t) {
    rect(0xffbf24,0,0,480,220);
    path(navy,{{0,139},{323,139},{306,187},{0,187}});
    for(int i=0;i<4;++i){
        double y=25+52*i;
        rect(0xf2761f,263+i*9,y,220,9);
    }
    tilt(389,109,0.10);
    path(navy,{{-74,-45},{0,-83},{74,-45},{74,42},{0,83},{-74,42}});
    path(cream,{{-62,-41},{0,-71},{62,-41},{0,-10}});
    path(0xffe78c,{{-63,-31},{-5,-2},{-5,68},{-63,36}});
    path(0xed601e,{{6,-2},{63,-31},{63,36},{6,68}});
    path(0xe14a1c,{{-41,-51},{-23,-60},{42,-28},{42,7},{26,16},{26,-20}});
    rect(navy,-52,5,17,24);
    restore();
    text(t.name,navy,15,35,285,79,0.2,3);
    text(t.detail,paper,14,150,286,24,0,0.8);
}
void tofu(const Label &t) {
    rect(0xfff5d9,0,0,480,220);
    oval(0xea573f,77,82,54,54);
    path(0x286052,{{0,142},{51,76},{75,101},{117,57},{145,107},{157,103},{178,169},{0,199}});
    path(0xfff5d9,{{89,88},{117,57},{136,82},{111,76}});
    for(double y=170;y<230;y+=14) {
        rect(0x213d43,0,y,480,7);
        rect(0x468785,0,y+6,480,7);
    }
    path(0xa4c6aa,{{39,145},{88,165},{149,138},{149,168},{88,190},{39,171}});
    path(0xbdd4bb,{{39,145},{88,165},{88,190},{39,171}});
    path(paper,{{39,145},{100,120},{149,138},{88,165}});
    text(t.name,0x123e35,153,32,310,74,0,2.5);
    text(t.detail,0x14524a,183,123,275,23,0,1);
}
void radio(const Label &t) {
    rect(0x3e1858,0,0,480,220);
    oval(0x761d77,403,85,136,134);
    oval(0xbd2979,403,85,103,103);
    for(int i=0;i<23;++i){
        double x=302+8*i;
        double a=10+50*(0.5+0.5*std::sin(i*1.78))*(0.5+0.5*std::sin(i*0.57+1));
        rect(0x6bf3eb,x-7,83-a,5,2*a,2.4);
    }
    text(t.name,cream,22,31,267,79,0.1,2.8);
    rect(0x88ffe9,25,132,264,4);
    text(t.detail,cream,22,153,281,31,0,0.75);
    text("FM",paper,338,151,102,38,0.17,1.8);
}
void oil(const Label &t) {
    rect(0x104437,0,0,480,220);
    for(int i=0;i<4;++i){
        double x=64+18*i;
        path(0x28745d,{{x,0},{x+12,0},{x-47,220},{x-59,220}});
    }
    ring(0xf9bd39,90,111,68,6);
    CGContextBeginPath(c);
    CGContextMoveToPoint(c,91,33);
    CGContextAddCurveToPoint(c,86,78,44,93,44,123);
    CGContextAddCurveToPoint(c,44,180,135,181,135,121);
    CGContextAddCurveToPoint(c,135,89,107,75,91,33);
    ink(0xffce41); CGContextFillPath(c);
    path(0x0a503a,{{64,102},{84,116},{123,90},{85,142}});
    text(t.name,cream,169,48,292,72,0.16,2.8);
    rect(0xffbc29,175,138,280,5);
    text(t.detail,0xffdf8a,173,155,283,23,0.05,0.8);
}

void bake(std::istream &in, const char *target) {
    // Keep four bytes per pixel for Quartz. The PNG has no alpha channel.
    std::vector<uint32_t> pix(edge*edge);
    auto rgb = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    c = CGBitmapContextCreate(pix.data(),edge,edge,8,edge*4,rgb,kCGImageAlphaNoneSkipLast);
    CGColorSpaceRelease(rgb);
    if (!c) throw std::runtime_error("No drawing context");
    CGContextTranslateCTM(c,0,edge);
    CGContextScaleCTM(c,1,-1);
    CGContextSetLineJoin(c,kCGLineJoinRound);
    CGContextSetLineCap(c,kCGLineCapRound);
    constexpr std::array<void(*)(const Label&),8> paint{
        soda,tyre,espresso,cafe,parcel,tofu,radio,oil
    };
    for(size_t i=0;i<paint.size();++i) {
        Label item;
        if (!std::getline(in,item.name) || !std::getline(in,item.detail))
            throw std::runtime_error("Missing sign");
        auto col = int(i%2)*512, row = int(i/2)*256;
        CGContextSaveGState(c);
        CGContextTranslateCTM(c,col+16,row+18);
        CGContextClipToRect(c,CGRectMake(0,0,480,220));
        paint[i](item);
        restore();
    }
    CGContextFlush(c);
    for(int y=0;y<edge;++y) for(int x=0;x<edge;++x) {
        int sx=x/512*512+std::clamp(x%512,16,495);
        int sy=y/256*256+std::clamp(y%256,18,237);
        pix[y*edge+x]=pix[sy*edge+sx];
    }
    auto png = CGBitmapContextCreateImage(c);
    auto url = CFURLCreateFromFileSystemRepresentation(nullptr,
        reinterpret_cast<const UInt8*>(target),std::strlen(target),false);
    auto file = CGImageDestinationCreateWithURL(url,CFSTR("public.png"),1,nullptr);
    if (!file || !png) throw std::runtime_error("No PNG destination");
    CGImageDestinationAddImage(file,png,nullptr);
    if (!CGImageDestinationFinalize(file)) throw std::runtime_error("Could not write PNG");
    CFRelease(file); CFRelease(url); CGImageRelease(png); CGContextRelease(c);
}
} // namespace

int main(int argc, char **argv) {
    if (argc!=4) return 2;
    auto data = CGDataProviderCreateWithFilename(argv[1]);
    if (!data) return 1;
    auto font = CGFontCreateWithDataProvider(data);
    if (!font) return 1;
    face = CTFontCreateWithGraphicsFont(font,1000,nullptr,nullptr);
    if (!face) return 1;
    std::ifstream in(argv[2]);
    int status = 0;
    try { bake(in,argv[3]); }
    catch (const std::exception &error) {
        std::cerr << error.what() << '\n';
        status = 1;
    }
    CFRelease(face); CGFontRelease(font); CGDataProviderRelease(data);
    return status;
}
