// Eight measured-scale facade families. These are optical masks, not baked
// photographs. R wall, G glazing, B metal/trim, A room behind the opening.
// Array order matches field_cell() in twisk_buildings.gdshaderinc.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <fstream>
#include <iostream>

namespace {
constexpr int cell=128, guard=16, used=cell-2*guard;
constexpr int side=6; // 36 sub-samples for thin bars and cooler grilles
using Layers = std::array<double,4>;
using Bytes = std::array<unsigned char,4>;
using Image = std::array<Bytes,cell*cell*8>;
Image pixels{};

Layers wall(double value) { return {value,0.,0.,0.}; }
Layers trim(double value) { return {0.,0.,value,0.}; }

double edge(double x) { return std::abs(x-.5); }

Layers glazing(double x,double y,int bars,int room,double strength) {
    // Behind the edge seal, a few apartments have a partly drawn blind.
    double t=x*bars;
    double bevel=std::min(t-std::floor(t),std::ceil(t)-t);
    if (bevel<.034 || edge(y-.23)<.015) return trim(.57);
    double reveal=1.-.36*std::max(0.,(y-.68)/.32);
    double openness=.48+.47*((room*7+5)%17)/16.;
    double blind=(room%4==1 && y>.46+.12*(room%3)) ? .54 : 0.;
    return {blind*.33,strength*reveal*(1.-blind),0.,openness*reveal*(1.-.56*blind)};
}

Layers office(int kind,double x,double y,int room) {
    // The wrap-around office wall is mostly continuous glazing. Recessed
    // horizontal spandrels separate floors. The civic tower has stone wings.
    double d=edge(x);
    if (kind==0) {
        if (d>.475 || y<.021 || y>.975) return trim(.235);
        if (y<.214) return {.034,.42,.055,0.};
        if (y<.234 || y>.945) return trim(.435);
        return {0.,.89+.1*(room%3)/2.,0.,room%7==0 ? .66 : .16};
    }
    if (kind==1) {
        if (d>.488 || y<.014) return wall(.61);
        if (d>.245 || y<.243 || y>.855) return wall(.85);
        if (d>.2 || y<.29 || y>.79) return wall(y<.29 ? .56 : .25);
        return glazing(.5+(x-.5)/.40,(y-.29)/.5,1,room,.77);
    }
    if (kind==2) {
        if (y<.086) return wall(.76);
        if (y>.85 || y<.245) return {.115,.24,.038,0.};
        if (d>.47) return trim(.245);
        return {0.,.77,0.,.28+.11*(room%5)};
    }
    // Low commercial podiums. A stone lintel above a row of shop lights.
    if (y>.83) return wall(.73);
    if (d>.454 || y<.185) return wall(.57);
    if (y>.76) return wall(.26);
    return glazing(x,(y-.185)/.575,4,room,.82);
}

Layers housing(int kind,double x,double y,int room) {
    // Keep solid returns, vertical service strips and darker bands between
    // flats. Do not treat air conditioners as sources of room light.
    double width=.344, low=.295, high=.795;
    int bars=3;
    bool ledge=true;
    double strip=.43;
    if (kind==3) { width=.318; low=.22; high=.86; strip=.39; }
    if (kind==4) { width=.417; low=.32; high=.87; strip=.483; bars=4; }
    if (kind==5) { width=.339; low=.175; high=.883; strip=.432; ledge=false; }
    double d=edge(x);
    if (d>strip+.012) return wall(kind==3 ? 1. : .89);
    if (d>strip-.023) return wall(.39);
    if (d>width+.025) return wall(.68);
    if (y>low && y<high) {
        if (d>width || y>high-.038) return trim(.135);
        return glazing(.5+(x-.5)/(2.*width),(y-low)/(high-low),bars,room,.87);
    }
    if (ledge && y<=low && y>low-.038) return trim(.9);
    if (kind==5 && y<=low) return {0.,.42,.042,0.};
    if (room%4!=0 && y<low-.059 && y>low-.222 && edge(x-.151)<.122) {
        if (y<low-.196) return wall(.24);
        return trim(edge(x-.151)<.083 ? .51 : .83);
    }
    if (y>high && y<high+.035) return wall(.45);
    if (y<low && y>low-.092) return wall(.37);
    return wall(kind==3 ? .72 : .8);
}

Bytes sample(int kind,int column,int row) {
    Layers acc{};
    for (int j=0;j<side;++j) {
        for (int i=0;i<side;++i) {
            double x=4.*(column+(i+.5)/side)/used, y=4.*(row+(j+.5)/side)/used;
            int room=int(x)+4*int(y);
            x-=std::floor(x); y-=std::floor(y);
            auto channels=(kind<3 || kind==6) ? office(kind,x,y,room) : housing(kind,x,y,room);
            for (int k=0;k<4;++k) acc[k]+=channels[k];
        }
    }
    Bytes colour{};
    for (int k=0;k<4;++k)
        colour[k]=std::uint8_t(std::lround(255.*acc[k]/(side*side)));
    return colour;
}
}

int main(int argc,char** argv) {
    if (argc!=2) return 2;
    for (int kind=0;kind<8;++kind) {
        const int x0=(kind%4)*cell,y0=(kind/4)*cell;
        for (int y=0;y<cell;++y) for (int x=0;x<cell;++x) {
            // A 16 texel wrap on each edge protects all sampled mip levels.
            int a=(x+used-guard)%used,b=(y+used-guard)%used;
            pixels[(y0+y)*cell*4+x0+x]=sample(kind,a,b);
        }
    }
    std::ofstream out(argv[1],std::ios::binary);
    out.write(reinterpret_cast<const char*>(pixels.data()),sizeof(pixels));
    out.close();
    if (!out) { std::cerr << "Could not write frontage masks.\n"; return 1; }
}
