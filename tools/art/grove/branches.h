// Source samples are linear positions in the original texture atlases.
// Compose a bough with lateral sprays and individual needles, then write
// unassociated RGB with a small colour apron for mip filtering.
#pragma once
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <fstream>
#include <stdexcept>
#include <string>
#include <vector>

namespace forest {
using U = uint8_t;
struct Pixel { U r,g,b,a; };
inline U channel(float x) {return U(std::clamp(std::lround(x),0L,255L));}
struct Source {
    int w=0,h=0;
    std::vector<Pixel> data;
    explicit Source(std::istream& in) {
        in.read(reinterpret_cast<char*>(&w),4);
        in.read(reinterpret_cast<char*>(&h),4);
        if(w<1 || h<1 || w>4096 || h>4096)throw std::runtime_error("unexpected image dimensions");
        data.resize(w*h);
        in.read(reinterpret_cast<char*>(data.data()),w*h*sizeof(Pixel));
    }
    Pixel sample(float u,float v)const {
        return data[std::clamp(int(v*h),0,h-1)*w+std::clamp(int(u*w),0,w-1)];
    }
};
struct Seed {
    uint32_t v;
    explicit Seed(uint32_t seed):v(seed) {}
    float next() {
        v^=v<<13; v^=v>>17; v^=v<<5;
        return float(v&0xFFFFFF)/16777216.f;
    }
    float between(float lo,float hi) {return lo+(hi-lo)*next();}
};
static constexpr int Width=1024,Height=512,Tile=384;
struct Atlas {
    std::vector<Pixel> pixels;
    Atlas():pixels(Width*Height) {}
    Pixel &at(int x,int y) {return pixels.at(y*Width+x);}
    void spray(const Source &rgb,const Source &mask,float bx,float by,
               float tip_x,float tip_y,float breadth,float light,int flip) {
        float dx=tip_x-bx,dy=tip_y-by,len=std::hypot(dx,dy);
        if(len<1.f)return;
        float nx=-dy/len,ny=dx/len;
        int x0=std::max(2,int(std::min(tip_x,bx)-breadth));
        int x1=std::min(Tile-2,int(std::max(tip_x,bx)+breadth));
        int y0=std::max(2,int(std::min(tip_y,by)-breadth));
        int y1=std::min(Height-2,int(std::max(tip_y,by)+breadth));
        for(int y=y0;y<y1;y++)for(int x=x0;x<x1;x++) {
            float off=(x-bx)*nx+(y-by)*ny;
            float t=((x-bx)*dx+(y-by)*dy)/(len*len);
            if(t<0 || t>1 || std::abs(off)>breadth*.5f)continue;
            float u=(169.f+off*131.f*flip/breadth)/352.f, v=(273.f-t*135.f)/352.f;
            auto c=rgb.sample(u,v);
            int alpha=mask.sample(u,v).r;
            if(alpha<19) continue;
            auto &old=at(x,y);
            float k=light*(.70f+.38f*t);
            float a=float(alpha)/255;
            auto mix=[&](float now,U prior){return channel(k*now*a+(1-a)*prior);};
            if(old.a==0)old={channel(k*c.r),channel(k*c.g),channel(k*c.b),U(alpha)};
            else old={mix(c.r,old.r),mix(c.g,old.g),mix(c.b,old.b),channel(alpha+old.a*(1-a))};
        }
    }
    void evergreen(const Source &rgb,const Source &mask) {
        Seed rng(3831);
        for(int y=25;y<511;y++)for(int x=187;x<=197;x++) {
            if(std::abs(x-192.f)>1.2f+y*.0075f)continue;
            at(x,y)={76,55,37,255};
        }
        for(int pass=0;pass<2;pass++) {
            int count=pass==0 ? 8 : 5;
            for(int i=0;i<count;i++) {
                float f=float(i)/count;
                float y=504.f-f*391.f-pass*12.f;
                for(int side:{-1,1}) {
                    float w=(146.f-75.f*f)*(pass==0 ? 1.f : .63f);
                    float l=rng.between(.85f,1.02f);
                    float dy=(69.f+32.f*f)*rng.between(.79f,1.15f);
                    float x=192.f+side*rng.between(0,7);
                    spray(rgb,mask,x,y,x+w*side*l,y-dy,119.f-49.f*f,
                          rng.between(.83f,1.12f)+.15f*pass,side);
                }
            }
        }
        for(int j=0;j<6;j++)
            spray(rgb,mask,192,483.f-67.f*j,192+rng.between(-22,22),342.f-67.f*j,112,1.33f,(j%2)*2-1);
    }
    void broad(const Source &tree) {
        // Restrict the sample to the real crown of a jacaranda. The tree's
        // stem is not repeated on each limb. Mask a lobed outline for the tips.
        for(int y=2;y<Height-2;y++)for(int x=2;x<Tile-2;x++) {
            float u=(x+.5f)/Tile,v=(y+.5f)/Height;
            float xx=u*2.f-1.f,yy=v*2.f-1.f;
            float d=std::hypot(xx*(1+.22f*yy),yy);
            // Keep connected groups of shoots along an irregular edge. The
            // finer notches survive at close range, the larger gaps at speed.
            float edge=.805f+.122f*std::sin(19.f*u+32.f*v)+.111f*std::cos(41.f*u-9.f*v)
                      +.068f*std::sin(88.f*u-57.f*v)+.05f*std::cos(96.f*v+64.f*u);
            if(d>edge || std::max(std::abs(xx),std::abs(yy))>.956f)continue;
            Pixel p=tree.sample(.5f*(.019f+u*.94f),.128f+.489f*v);
            if(p.a<18)continue;
            float l=1.21f+.24f*(1-v);
            auto tone=[&](int ch){return channel(l*ch);};
            at(x+Tile,y)={tone(p.r),tone(p.g),tone(p.b),p.a};
        }
    }
    void trunk(const Source &bark) {
        for(int y=0;y<512;y++)for(int x=0;x<256;x++) {
            // 4:1 vertical tiles, a narrow section centred on the bark scan.
            float u=.17f+x/1024.f,v=y/512.f;
            auto p=bark.sample(u,v);
            at(x+2*Tile,y)={p.r,p.g,p.b,255};
        }
    }
    void finish() {
        std::vector<U> known(Width*Height);
        for(int i=0;i<Width*Height;i++)known[i]=pixels[i].a>18;
        for(int k=0;k<6;k++) {
            auto prev=known;
            for(int y=1;y<Height-1;y++)for(int x=1;x<2*Tile-1;x++) {
                int i=y*Width+x;
                if(prev[i])continue;
                for(int j:{i-1,i+1,i+Width,i-Width})if(prev[j]) {
                    pixels[i]={pixels[j].r,pixels[j].g,pixels[j].b,0};
                    known[i]=1;
                    break;
                }
            }
        }
        // Quantise fine variations before PNG prediction. Alpha alone sets coverage.
        for(auto &p:pixels) {
            p.r&=248;p.g&=252;p.b&=248;
            if(p.a!=255)p.a&=240;
        }
    }
};
inline void atlas(const std::string&dir,std::ostream&out) {
    std::ifstream raw(dir+"/raw",std::ios::binary);
    raw.exceptions(std::ios::badbit|std::ios::failbit);
    Source rgb(raw),opacity(raw),bark(raw),tree(raw);
    Atlas img;
    img.evergreen(rgb,opacity);
    img.broad(tree);
    img.trunk(bark);
    img.finish();
    out.write(reinterpret_cast<const char*>(img.pixels.data()),img.pixels.size()*sizeof(Pixel));
}
}
