// Offline C1 sky visibility and incident radiance for the paint and glass.
// The same BVH and octahedral projection as Macau. All surfaces come from
// the actual game meshes. No camera or view path is stored in this atlas.
#include "../../guia/scene.h"
#include <atomic>
#include <iostream>
#include <thread>

namespace {
using namespace guia;
constexpr float range=720.f;
enum Layer { District,Landmarks,Skyline,Terrain,Deck,Tube,Crowns };
using Light=std::array<V,4>;
struct Panel {
    V base,normal;
    UV a,b,c;
    unsigned layer,tag;
    unsigned direct=0;
};

V clamp01(V v) {
    return {std::clamp(v.x,0.f,1.f),std::clamp(v.y,0.f,1.f),std::clamp(v.z,0.f,1.f)};
}
V tint(V a,V b) { return {a.x*b.x,a.y*b.y,a.z*b.z}; }
float fract(float x) { return x-std::floor(x); }
V beam(float u,float v) {
    return V{(u+v)*.5f,1.f-std::max(std::abs(u),std::abs(v)),(u-v)*.5f}.unit();
}

struct City {
    Scene mesh;
    std::vector<Panel> panels;
    std::array<V,3> sun;

    void add(V a,V b,V c,Panel surface) {
        V up=(c-a).cross(b-a);
        if (up.dot(up)<1.e-9f) return;
        surface.normal=up.unit();
        mesh.triangles.push_back({a,b,c,unsigned(panels.size())});
        panels.push_back(surface);
    }
    void cells(Stream& f,unsigned layer) {
        unsigned chunks=f.count(10000);
        for(unsigned k=0;k<chunks;++k) {
            unsigned n=f.count(3000000),m=f.count(9000000);
            if(m%3u) throw std::runtime_error("Invalid C1 mesh");
            auto verts=f.read<V>(n);
            auto paint=f.read<Colour>(n);
            auto uv=f.read<UV>(n);
            auto indices=f.read<uint32_t>(m);
            for(unsigned j=0;j<m;j+=3) {
                unsigned a=indices[j],b=indices[j+1],c=indices[j+2];
                if(std::max({a,b,c})>=n) throw std::runtime_error("Bad vertex");
                auto col=paint[a];
                unsigned type=unsigned(std::lround(col[3]*255.f));
                add(verts[a],verts[b],verts[c],
                    {{col[0],col[1],col[2]},{},uv[a],uv[b],uv[c],layer,type});
            }
        }
    }
    void trees(Stream& f) {
        // A crown must not read as the opaque bounds of four leaf cards.
        // Fit tapered silhouettes to the actual field transforms.
        unsigned n=f.count(50000);
        auto poses=f.read<V>(4*n);
        for(unsigned i=0;i<n;i++) {
            const V* m=&poses[4*i];
            Panel leaf{{.115f,.236f,.119f},{},{},{},{},Crowns,0};
            auto branch=[&](unsigned j,float y,float width) {
                float angle=6.2831853f*float(j%7)/7.f;
                return m[3]+m[1]*y+(m[0]*std::cos(angle)+m[2]*std::sin(angle))*width;
            };
            for(unsigned j=0;j<7;j++){
                V a=branch(j,.59f,.395f),b=branch(j+1,.59f,.395f);
                V c=branch(j,.825f,.295f),d=branch(j+1,.825f,.295f);
                add(a,b,branch(j,.34f,.0f),leaf);
                add(a,b,c,leaf);add(c,b,d,leaf);
                add(c,d,branch(j,.97f,.0f),leaf);
            }
        }
    }
    void prepare(Stream& input, bool solar) {
        for(unsigned k=0;k<=Tube;k++) cells(input,k);
        trees(input);
        if(mesh.triangles.size()<400000) throw std::runtime_error("Incomplete C1 scenery");
        mesh.branch(0,mesh.triangles.size());
        std::cout<<panels.size()<<" surfaces\n";
        if(solar) return;
        // Test the representative face centre against real occluders.
        // This is diffuse lighting at mesh resolution, never a runtime shadow map.
        for(auto& tri:mesh.triangles) {
            Panel& p=panels[tri.surface];
            V centre=(tri.a+tri.b+tri.c)*(1.f/3.f)+p.normal*.034f;
            for(unsigned k=0;k<3;k++)
                if(p.normal.dot(sun[k])>.01f && mesh.trace(centre,sun[k],range,true)==range)
                    p.direct|=1u<<k;
        }
    }
    Light sample(Hit hit,float d) const {
        const Panel& p=panels[hit.surface];
        float u=p.a.u*(1.f-hit.u-hit.v)+p.b.u*hit.u+p.c.u*hit.v;
        float v=p.a.v*(1.f-hit.u-hit.v)+p.b.v*hit.u+p.c.v*hit.v;
        V base=p.base;
        V after_dark=base*.064f;
        float panel_window=0.f;
        if(p.layer<=Skyline) {
            // Filter office aperture, columns and floor beams together once
            // the reflected footprint can no longer resolve a bay.
            if(p.tag>=20 && p.tag<=27) {
                float win=(std::abs(fract(u/2.6f)-.5f)<.407f &&
                           std::abs(fract(v/3.47f)-.49f)<.329f)?1.f:0.f;
                float avg=std::clamp((d-22.f)/62.f,0.f,1.f);
                panel_window=(p.tag==24?.94f:.78f)*(win*(1.f-avg)+avg*.57f);
                float row=std::floor(v/3.47f);
                float suite=std::floor(u/8.4f);
                float open=fract(std::sin(row*.832f+suite*6.59f)*735.f);
                after_dark=after_dark+V{.82f,.68f,.48f}*((open>.71f?.70f:.042f)*panel_window);
            } else if(p.tag==2||p.tag==3||p.tag==4) {
                panel_window=.84f;
                if(p.tag!=2) after_dark=after_dark+V{.38f,.262f,.147f};
            } else if(p.tag==5||p.tag==12) {
                after_dark=base*.94f;
            }
        } else if(p.layer==Terrain) {
            // Structural steel below double decks. Preserve transverse
            // floorbeams and joint bands as opposed to a generic grey sky.
            if(p.normal.y<-.45f) {
                float rib=std::abs(fract(u/3.6f)-.5f)>.435f?1.f:0.f;
                base=tint(base,V{.495f,.664f,.79f})*(.78f+.29f*rib);
                after_dark=base*.052f;
            }
        } else if(p.layer==Tube) {
            // The near fittings are shaded analytically in car_coat.
            if(p.tag==8) after_dark=V{.48f,.54f,.58f};
            if(p.tag==11) after_dark=V{.07f,.41f,.19f};
        }
        Light out{};
        const V casts[3]={{1.f,.969f,.904f},{1.f,.66f,.431f},{1.f,.775f,.564f}};
        for(unsigned k=0;k<3;k++) {
            float diffuse=(p.direct&(1u<<k)) ? std::max(.0f,p.normal.dot(sun[k])):0.f;
            V sky=k==0?V{.49f,.626f,.796f}:V{.447f,.427f,.478f};
            float ambient=.196f+.208f*std::max(0.f,p.normal.y);
            V indirect=tint(V{.839f,.921f,1.f},base)*ambient;
            V direct=tint(casts[k],base)*(.72f*diffuse);
            V glazing=sky*(.33f+.36f*diffuse);
            V c=(indirect+direct)*(1.f-panel_window)+glazing*panel_window;
            out[k]=k==0?c:c*.63f+after_dark*.45f;
        }
        out[3]=after_dark;
        return out;
    }
};

#include "solar.h"

void bake(const std::string& folder,unsigned side,bool solar) {
    Stream file(folder+"/c1.bin");
    unsigned cols=file.count(128), rows=file.count(128);
    float length=file.read<float>(1)[0];
    if(side!=32||cols!=72||rows!=48||std::abs(length-13846.59f)>1.f)
        throw std::runtime_error("Mismatched C1 survey");
    City city;
    for(auto& v:city.sun) {
        v=file.read<V>(1)[0];
        if(std::abs(v.norm()-1.f)>.0001f) throw std::runtime_error("Invalid sun angle");
    }
    unsigned n=rows*cols;
    auto centres=file.read<V>(n);
    city.prepare(file,solar);
    if(solar) { Solar().bake(city,folder); return; }
    // Four samples per pixel, stratified in the rotated octahedron.
    std::vector<std::array<V,4>> rays(side*side);
    for(unsigned y=0;y<side;++y) for(unsigned x=0;x<side;++x)
        for(unsigned j=0;j<4;j++) {
            auto uv=[side](unsigned index,unsigned quarter) {
                return 2.f*(index+.25f+.5f*quarter)/side-1.f;
            };
            rays[side*y+x][j]=beam(uv(x,j%2),uv(y,j/2));
        }
    std::array<std::vector<Pixel>,4> maps;
    for(auto& sheet:maps) sheet.resize(size_t(n)*side*side);
    std::atomic<unsigned> next{0};
    auto sample=[&](){
        for(;;) {
            unsigned station=next.fetch_add(1);
            if(station>=n) return;
            V centre=centres[station];
            unsigned left=(station%cols)*side,top=(station/cols)*side;
            for(unsigned y=0;y<side;y++) for(unsigned x=0;x<side;x++) {
                Light light{};
                float cover=0;
                for(V d:rays[side*y+x]) {
                    Hit hit;
                    float t=city.mesh.trace(centre,d,range,false,&hit);
                    if(t>=range) continue;
                    auto lit=city.sample(hit,t);
                    float weight=.25f*std::clamp((range-t)/220.f,0.f,1.f);
                    for(unsigned k=0;k<4;k++) light[k]=light[k]+lit[k]*weight;
                    cover+=weight;
                }
                size_t at=size_t(top+y)*side*cols+left+x;
                for(unsigned k=0;k<4;k++) {
                    // Coverage-weighted return. Quantize by less than the
                    // static tone curve's low-light step on the paint.
                    auto enc=[](float x){return uint8_t(std::round(x*85.f)*3);};
                    V c=clamp01(light[k]);
                    maps[k][at]={enc(c.x),enc(c.y),enc(c.z),uint8_t(std::round(255.f*cover))};
                }
            }
        }
    };
    std::vector<std::thread> workers;
    for(unsigned i=0;i<std::min(5u,std::max(1u,std::thread::hardware_concurrency()));i++)
        workers.emplace_back(sample);
    for(auto& thread:workers) thread.join();
    std::ofstream csv(folder+"/sky.csv");
    csv.exceptions(std::ios::badbit|std::ios::failbit);
    csv<<"station,m,overhead_m,occluded_fraction,zenith_alpha\n";
    unsigned roofs=0,clear=0;
    for(unsigned i=0;i<n;i++) {
        float d=city.mesh.trace(centres[i],{0,1,0},range);
        float coverage=0,zenith=0;
        for(unsigned y=0;y<side;++y) for(unsigned x=0;x<side;++x) {
            unsigned px=(i%cols)*side+x,py=(i/cols)*side+y;
            float a=maps[0][py*side*cols+px][3]/255.f;
            coverage+=a;
            if((x==side/2||x+1==side/2)&&(y==side/2||y+1==side/2))zenith+=.25f*a;
        }
        csv<<i<<','<<length*i/n<<','<<d<<','<<coverage/(side*side)<<','<<zenith<<'\n';
        clear+=d==range;
        roofs+=d<20.f;
    }
    if(roofs<800 || clear<1200) throw std::runtime_error("Invalid street coverage");
    std::cout<<n<<" samples, "<<roofs<<" under 20 m, "<<clear<<" clear overhead\n";
    const char *keys[]={"facets","dusk_facets","dawn_facets","lit_facets"};
    for(unsigned k=0;k<4;k++) {
        std::ofstream f(folder+"/"+keys[k]+".bin",std::ios::binary);
        f.exceptions(std::ios::failbit|std::ios::badbit);
        f.write(reinterpret_cast<const char*>(maps[k].data()),maps[k].size()*sizeof(Pixel));
    }
}
}

int main(int argc,char** argv) {
    try {
        const bool solar=argc==4&&std::string(argv[3])=="--solar";
        if(argc!=3&&!solar) throw std::runtime_error("Supply C1 bake folder and tile side [--solar]");
        bake(argv[1],unsigned(std::stoul(argv[2])),solar);
        return 0;
    } catch (const std::exception& error) {
        std::cerr<<error.what()<<'\n';
        return 1;
    }
}
