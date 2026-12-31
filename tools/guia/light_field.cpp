// Off-line projection of the actual street meshes, in Godot XZ metres.
// Reads the little-endian single precision stream written by light_field.gd.
// Neither this program nor the working geometry is shipped to the browser.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <vector>

namespace {
struct V { float x, y, z; };
using Color = std::array<float,4>;
using Pixel = std::array<uint8_t,4>;
static_assert(sizeof(V)==12 && sizeof(Color)==16 && sizeof(Pixel)==4);
struct Input {
    std::ifstream file{"geometry.bin",std::ios::binary};
    template<typename T> T get() {
        T data{};
        if (!file.read(reinterpret_cast<char*>(&data),sizeof(T))) throw std::runtime_error("Bad geometry stream");
        return data;
    }
    template<typename T> std::vector<T> block(unsigned n) {
        if (n>12000000) throw std::runtime_error("Unexpected mesh size");
        std::vector<T> data(n);
        if (n && !file.read(reinterpret_cast<char*>(data.data()),n*sizeof(T))) throw std::runtime_error("Short mesh");
        return data;
    }
};
void save(const char* name, const std::vector<Pixel>& data) {
    std::ofstream file(name,std::ios::binary);
    file.write(reinterpret_cast<const char*>(data.data()), data.size()*sizeof(Pixel));
    file.close();
    if (!file) throw std::runtime_error("Cannot save field");
}
uint8_t byte(float v) { return uint8_t(std::clamp(std::lround(v),0L,255L)); }

struct Field {
    int w,h;
    bool harbour;
    float x0,z0,pitch;
    struct Cell { float ground=0, roof=0, tint=0, canopy=0; };
    std::vector<Cell> cells;
    explicit Field(Input& src) {
        const auto tag=src.get<std::array<char,4>>();
        harbour=tag==std::array<char,4>{'H','L','0','2'};
        if (!harbour && tag!=std::array<char,4>{'G','L','0','2'})
            throw std::runtime_error("Stale geometry stream");
        w=src.get<int>(); h=src.get<int>();
        x0=src.get<float>(); z0=src.get<float>(); pitch=src.get<float>();
        if (w<=0 || h<=0 || w>4096 || h>4096 || pitch<0.5f) throw std::runtime_error("Bad chart extent");
        cells.resize(w*h);
    }
    V project(V p) const { return {(p.x-x0)/pitch-.5f,p.y,(p.z-z0)/pitch-.5f}; }
    void triangle(V a,V b,V c,float tint) {
        const float dx=b.x-a.x, dz=b.z-a.z, ex=c.x-a.x, ez=c.z-a.z;
        const float area=dx*ez-dz*ex;
        if (std::abs(area)<1e-6f) return; // vertical faces have no projected area
        const int x1=std::max(0,int(std::ceil(std::min({a.x,b.x,c.x}))));
        const int x2=std::min(w-1,int(std::floor(std::max({a.x,b.x,c.x}))));
        const int z1=std::max(0,int(std::ceil(std::min({a.z,b.z,c.z}))));
        const int z2=std::min(h-1,int(std::floor(std::max({a.z,b.z,c.z}))));
        for (int z=z1;z<=z2;++z) for (int x=x1;x<=x2;++x) {
            const float u=((x-a.x)*ez-(z-a.z)*ex)/area;
            const float v=((z-a.z)*dx-(x-a.x)*dz)/area;
            if (std::min({u,v,1-u-v}) < -1e-5f) continue;
            const float y=a.y+u*(b.y-a.y)+v*(c.y-a.y);
            auto& cell=cells[z*w+x];
            if (tint<0) cell.ground=y;
            else if (y>cell.roof && y>cell.ground+.8f) { cell.roof=y; cell.tint=tint; }
        }
    }
    void mesh(Input& src,bool terrain=false) {
        const unsigned count=src.get<unsigned>();
        for (unsigned i=0;i<count;++i) {
            const unsigned nv=src.get<unsigned>(), ni=src.get<unsigned>(), nc=src.get<unsigned>();
            if ((nc!=0 && nc!=nv) || ni%3 || !ni) throw std::runtime_error("Invalid triangle surface");
            auto vs=src.block<V>(nv);
            const auto indices=src.block<unsigned>(ni);
            const auto colors=src.block<Color>(nc);
            for (V& v:vs) v=project(v);
            for (unsigned j=0;j<ni;j+=3) {
                const auto a=indices[j], b=indices[j+1], c=indices[j+2];
                const auto col=colors.empty()?Color{}:colors.at(a);
                triangle(vs.at(a),vs.at(b),vs.at(c),terrain?-1.f:std::clamp(.42f+col[0]-col[2],.05f,.95f));
            }
        }
    }
    // A verge crown is often wider along the kerb than across it. Work
    // in the two actual horizontal axes, including their rotation and trim.
    void tree(V v,float height,V right,V back) {
        const auto p=project(v);
        const float scale=.40f/pitch;
        const float a=right.x*scale, b=back.x*scale, c=right.z*scale, d=back.z*scale;
        const float det=a*d-b*c;
        if (std::abs(det)<1e-5f || height<=0) throw std::runtime_error("Missing tree transform");
        const float rx=std::hypot(a,b), rz=std::hypot(c,d);
        for (int z=std::max(0,int(p.z-rz));z<=std::min(h-1,int(p.z+rz));++z)
            for (int x=std::max(0,int(p.x-rx));x<=std::min(w-1,int(p.x+rx));++x) {
                const float u=(d*(x-p.x)-b*(z-p.z))/det;
                const float t=(a*(z-p.z)-c*(x-p.x))/det;
                const float f=1.f-u*u-t*t;
                if (f>0 && height>1) {
                    auto& cell=cells[z*w+x];
                    cell.canopy=std::max(cell.canopy,std::min(f*2,1.f));
                }
            }
    }
    // At (x,z), the largest receiver height still in shade is the upper
    // envelope of all roof lines projected back along the direction of light.
    // March one cell at a time on parallel rays through the dominant axis.
    void sun(V v,int layer,std::vector<Pixel>& result) const {
        const float major=std::max(std::abs(v.x),std::abs(v.z));
        if (major<.01f || v.y<=0) throw std::runtime_error("Invalid sun direction");
        const float dx=v.x/major, dz=v.z/major, rise=pitch*v.y/major;
        const int limit=int(std::ceil(210.f/rise));
        std::vector<float> tops;
        tops.reserve(cells.size());
        for (const Cell& c:cells) tops.push_back(std::max(c.ground,c.roof));
        for (int z=0;z<h;++z) for (int x=0;x<w;++x) {
            float horizon=0;
            for (int k=1;k<=limit && horizon+rise*k<210.f;++k) {
                int u=x+int(std::round(dx*k)), t=z+int(std::round(dz*k));
                if (u<0 || u>=w || t<0 || t>=h) break;
                horizon=std::max(horizon,tops[t*w+u]-rise*k);
            }
            result[z*w+x][layer]=byte(horizon);
        }
    }
    float enclosure(int x,int z) const {
        const float floor=cells[z*w+x].ground;
        float sum=0;
        for (int dz=-1;dz<=1;++dz) for (int dx=-1;dx<=1;++dx) {
            if (!dx && !dz) continue;
            float slope=0;
            for (int d:{1,2,3,5,8,12,20,32}) {
                const int u=x+dx*d,v=z+dz*d;
                if (u<0 || u>=w || v<0 || v>=h) break;
                const Cell& c=cells[v*w+u];
                slope=std::max(slope,(std::max(c.roof,c.ground)-floor)/(pitch*d));
            }
            sum+=slope/std::sqrt(float(dx*dx+dz*dz)+slope*slope);
        }
        return sum/8.f;
    }
};
} // namespace

int main() try {
    Input src;
    Field f(src);
    const auto sun=src.block<V>(3);
    f.mesh(src,true);
    for (int group=0;group<(f.harbour ? 3 : 2);++group) {
        const auto n=src.get<unsigned>();
        if (n==0 || n>10000) throw std::runtime_error("Missing city meshes");
        for (unsigned i=0;i<n;++i) f.mesh(src);
    }
    auto boxes=src.block<V>(src.get<unsigned>());
    if (boxes.empty()!=f.harbour || boxes.size()%4) throw std::runtime_error("Invalid paddock");
    for (V& p:boxes) p=f.project(p);
    for (size_t i=0;i<boxes.size();i+=4) {
        f.triangle(boxes[i],boxes[i+1],boxes[i+2],.26f);
        f.triangle(boxes[i+2],boxes[i+1],boxes[i+3],.26f);
    }
    const auto trees=src.get<unsigned>();
    for (unsigned i=0;i<trees;++i) {
        const V pos=src.get<V>();
        const float height=src.get<float>();
        const V right=src.get<V>(), back=src.get<V>();
        f.tree(pos,height,right,back);
    }
    if (src.file.peek()!=EOF) throw std::runtime_error("Unexpected geometry");
    std::vector<Pixel> roofs(f.cells.size()), shadow(f.cells.size());
    int covered=0;
    for (int z=0;z<f.h;++z) for (int x=0;x<f.w;++x) {
        const int i=z*f.w+x;
        const auto& p=f.cells[i];
        if (p.roof>0) ++covered;
        // R/G and A correspond to street_profile.gdshaderinc. The B channel
        // stores the local ground elevation in half metres for hillside receivers.
        roofs[i]={byte(p.roof*255/200),byte(p.tint*255),byte(p.ground*2),byte(p.canopy*255)};
        shadow[i][0]=byte(f.enclosure(x,z)*255);
    }
    if (covered<f.w*f.h/100) throw std::runtime_error("Missing rooftops");
    for (int i=0;i<3;++i) f.sun(sun[i],i+1,shadow);
    save("roofs.rgba",roofs);
    save("pavement.rgba",shadow);
    std::cout<<f.w<<" x "<<f.h<<", roof texels "<<covered<<", trees "<<trees<<'\n';
} catch (const std::exception& e) { std::cerr<<e.what()<<'\n'; return 1; }
