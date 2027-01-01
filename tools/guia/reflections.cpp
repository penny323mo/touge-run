// A compact upper hemisphere for each point along Guia. Incident light
// comes from the first real surface along a world ray. Transparent texels
// let the live sky and time of day through. No camera path is baked in.
#include "scene.h"
#include <atomic>
#include <iostream>
#include <thread>

namespace {
using namespace guia;
constexpr unsigned Tile = 128;
constexpr float Horizon = 330.f;
struct Light { V day,night; };
struct Surface {
    Light colour;
    UV a,b,c;
    int texture;
};
using RGB=std::array<unsigned char,3>;
using Image=std::vector<RGB>;

float saturate(float v) { return std::clamp(v,0.f,1.f); }
V mul(V a,V b) { return {a.x*b.x,a.y*b.y,a.z*b.z}; }
V texel(RGB c) { return V{float(c[0]),float(c[1]),float(c[2])}*(1.f/255.f); }

// The same opaque tags as guia.gdshader. Return radiance averaged over
// details smaller than a texel in the reflection (louvers, lettering).
Surface finish(Colour c,bool landmark,UV a,UV b,UV d,V normal) {
    V base{c[0],c[1],c[2]};
    float tag=c[3];
    bool soffit=normal.y<-.8f;
    auto tagIs=[&](float v){return std::abs(tag-v)<.006f;};
    V day=base*(soffit?.34f:.78f);
    V night=mul(base,{.078f,.095f,.135f});
    int tex=-1;
    if (landmark) {
        if (tag<.5f) night=base*1.16f;
        // Presidente's recessed lights and dimensional letters. Align
        // travel reflections with the new landmarks-only material tags.
        else if (tagIs(.86f)) {
            day=base*.74f+V{.045f,.065f,.084f};
            night=night+V{.062f,.041f,.023f};
        } else if (tagIs(.782f)) night=base*.92f;
    } else if (std::abs(tag-134.f/255.f)<.0019f) {
        // Oceanus cushions have their own blue film, not the window atlas.
        day=base*.91f+V{.035f,.087f,.13f};
        night=mul(base,{.28f,.55f,1.25f});
    } else if (tagIs(.712f) || tagIs(.752f)) {
        // Translucent blue lantern and the narrow illuminated ribbon.
        day={.22f,.34f,.38f};
        night={.083f,.35f,.97f};
    } else if (tagIs(.732f)) {
        day={.28f,.21f,.14f}; night={.59f,.206f,.068f};
    } else if (tagIs(.592f)) {
        night=mul(base,{1.32f,1.20f,.96f});
    } else if ((tag>.545f && tag<.58f) || (tag>.805f && tag<.835f)) {
        night=base*1.65f;
    } else if (std::abs(tag-174.f/255.f)<.0019f) {
        // Room blinds and mullions average together in the car. Keep the
        // copper glass separate from the narrow horizontal light fittings.
        day=base*.62f+V{.089f,.063f,.048f};
        night=night+V{.031f,.019f,.016f};
    } else if (tagIs(.672f)) {
        day={.24f,.32f,.40f}; night={.38f,.247f,.121f};
    } else if (tag>=.835f && tag<.88f) {
        day=base*.67f+V{.067f,.097f,.13f};
        night=night+V{.088f,.055f,.032f};
    } else if (tag<.54f || (tag>.759f && tag<.782f)) {
        // Architectural atlases use metres, repeated over a facade bay.
        tex=tag<.4f?0:(tag<.7f?1:2);
        day=V{.56f,.56f,.56f}+base*.72f;
    }
    return {{day,night},a,b,d,tex};
}

struct City {
    Scene scene;
    std::vector<Surface> materials;
    std::array<Image,5> facades;
    size_t afterDistrict=0,firstStructure=0,afterStructures=0;

    void cell(Stream& in,bool landmark) {
        const unsigned nv=in.count(3000000),ni=in.count(9000000);
        if(ni%3) throw std::runtime_error("Invalid index count");
        auto pos=in.read<V>(nv);
        auto colours=in.read<Colour>(nv);
        auto uv=in.read<UV>(nv);
        auto ix=in.read<unsigned>(ni);
        for(unsigned i=0;i<ni;i+=3) {
            unsigned a=ix[i],b=ix[i+1],c=ix[i+2];
            if(a>=nv||b>=nv||c>=nv) throw std::runtime_error("Vertex outside mesh");
            // Godot meshes are wound clockwise as seen from the front.
            V normal=(pos[c]-pos[a]).cross(pos[b]-pos[a]);
            if(normal.dot(normal)<1.e-6f) continue;
            scene.triangles.push_back({pos[a],pos[b],pos[c],unsigned(materials.size())});
            materials.push_back(finish(colours[a],landmark,uv[a],uv[b],uv[c],normal.unit()));
        }
    }

    void trees(Stream& in) {
        // A coarse silhouette with each baked crown's own position,
        // rotation, width, height and depth. Exclude transparent leaf cards.
        const unsigned n=in.count(50000), leaf=unsigned(materials.size());
        materials.push_back({{{.082f,.157f,.084f},{.009f,.022f,.019f}},{},{},{},-1});
        auto transforms=in.read<V>(n*4);
        for(unsigned i=0;i<n;++i) {
            const V* t=transforms.data()+i*4;
            V o=t[3],top=o+t[1]*.96f,bot=o+t[1]*.37f;
            auto rim=[&](int j,float width,float h) {
                float theta=float(j%8)*.7853981634f;
                return o+t[1]*h+(t[0]*std::cos(theta)+t[2]*std::sin(theta))*width;
            };
            for(int j=0;j<8;++j) {
                V a=rim(j,.412f,.64f),b=rim(j+1,.412f,.64f);
                V c=rim(j,.31f,.844f),d=rim(j+1,.31f,.844f);
                for(auto tri:{Face{a,b,bot,leaf},Face{a,b,c,leaf},Face{c,b,d,leaf},Face{c,d,top,leaf}})
                    scene.triangles.push_back(tri);
            }
        }
        std::cout<<n<<" crowns, ";
    }

    explicit City(Stream& input) {
        // Only the district has facade atlas tags. Terrain and trackside
        // boxes carry opaque base colours, like unlit landmark faces.
        for(unsigned group=0;group<4;++group) {
            if(group==1) afterDistrict=materials.size();
            if(group==3) firstStructure=materials.size();
            unsigned cells=input.count(4096);
            for(unsigned j=0;j<cells;++j) cell(input,group!=0);
        }
        afterStructures=materials.size();
        trees(input);
        for(auto& im:facades) im=input.read<RGB>(Tile*Tile);
        auto n=unsigned(scene.triangles.size());
        if(n==0 || n>8000000) throw std::runtime_error("Unexpected triangle count");
        scene.tree.reserve(n/2);
        scene.branch(0,n);
        std::cout<<n<<" triangles\n";
    }

    Light sample(const Hit& hit) const {
        auto& m=materials[hit.surface];
        if(m.texture<0) return m.colour;
        const float w=1.f-hit.u-hit.v;
        const auto wrap=[](float q){return std::min(Tile-1,unsigned((q-std::floor(q))*Tile));};
        unsigned x=wrap((w*m.a.u+hit.u*m.b.u+hit.v*m.c.u)/23.f);
        unsigned y=wrap((w*m.a.v+hit.u*m.b.v+hit.v*m.c.v)/25.6f);
        V face=texel(facades[m.texture][y*Tile+x]);
        V day=mul(m.colour.day,face);
        V light=m.texture==2 ? V{.081f,.053f,.031f}*saturate((.45f-face.y)*4.f)
                             : texel(facades[m.texture+3][y*Tile+x])*.70f;
        return {day,day*.097f+light};
    }
};

// Rotate an octahedral upper-dome projection by 45 degrees. Every edge
// lies on the horizon. The zenith has no longitude discontinuity.
V direction(float u,float v) {
    float x=(u+v)*.5f,z=(u-v)*.5f;
    return V{x,1.f-std::max(std::abs(u),std::abs(v)),z}.unit();
}

void selfTest() {
    Scene s;
    s.triangles.push_back({{-1,4,-1},{1,4,-1},{0,4,1},4});
    s.triangles.push_back({{-1,1,-1},{1,1,-1},{0,1,1},1});
    s.branch(0,2);
    Hit h;
    if(s.trace({},direction(0,0),8,false,&h)!=1.f||h.surface!=1||h.u!=.25f||h.v!=.5f||
       s.trace({},direction(1,1),8)!=8.f) throw std::runtime_error("First surface or open horizon");
    for(int a=-20;a<=20;++a) for(int b=-20;b<=20;++b) {
        V r=direction(a*.05f,b*.05f);
        float len=std::abs(r.x)+r.y+std::abs(r.z);
        if(r.y<0 || std::abs((r.x+r.z)/len-.05f*a)>1.e-6f || std::abs((r.x-r.z)/len-.05f*b)>1.e-6f)
            throw std::runtime_error("Probe direction round trip");
    }
}

void save(const std::string& file,const std::vector<Pixel>& data) {
    std::ofstream f(file,std::ios::binary);
    f.exceptions(std::ios::badbit|std::ios::failbit);
    f.write(reinterpret_cast<const char*>(data.data()),std::streamsize(data.size()*sizeof(Pixel)));
    f.close();
}

void bake(const std::string& dir,unsigned side) {
    Stream in(dir+"/world.bin");
    if(in.read<std::array<char,4>>(1)[0]!=std::array<char,4>{'G','R','0','3'})
        throw std::runtime_error("Wrong Guia geometry");
    unsigned columns=in.count(64),rows=in.count(64),stations=columns*rows;
    float length=in.read<float>(1)[0];
    if(!(length>6000.f&&length<6300.f)) throw std::runtime_error("Expected one physical lap");
    auto centres=in.read<V>(stations);
    City city(in);
    // Thin gantries can fall between two centre samples. Check rays
    // directed at the actual crossbeam and canopy centres independently.
    auto points=in.read<V>(6);
    for(unsigned i=0;i<points.size();++i) {
        Hit gate;
        float distance=city.scene.trace(points[i],{0,1,0},20.f,false,&gate);
        std::cout<<"Overhead "<<i<<": "<<distance<<"m, material "<<gate.surface<<'\n';
        const bool fixed=i==0 || i>=4;
        const bool matches=fixed ? gate.surface<city.afterDistrict :
            gate.surface>=city.firstStructure && gate.surface<city.afterStructures;
        if(!matches || (i<4 ? !(distance>3.5f&&distance<4.5f) : !(distance>1.f&&distance<5.f)))
            throw std::runtime_error("Missed gantry or paddock roof");
    }
    size_t count=size_t(side)*side*stations;
    std::vector<Pixel> day(count),night(count),evening(count);
    constexpr unsigned samples=4;
    std::vector<std::array<V,samples>> rays(side*side);
    for(unsigned y=0;y<side;++y) for(unsigned x=0;x<side;++x) {
        for(unsigned j=0;j<samples;++j) {
            auto uv=[&](unsigned n,unsigned sub) {
                return 2.f*(n+.25f+.5f*sub)/float(side)-1.f;
            };
            rays[y*side+x][j]=direction(uv(x,j%2),uv(y,j/2));
        }
    }
    std::atomic<unsigned> next{0};
    auto worker=[&] {
        for(;;) {
            unsigned index=next.fetch_add(1);
            if(index>=stations) return;
            const V origin=centres[index];
            unsigned left=(index%columns)*side,top=(index/columns)*side;
            for(unsigned y=0;y<side;++y) for(unsigned x=0;x<side;++x) {
                V sun{},dark{};
                float cover=0;
                for(V ray:rays[y*side+x]) {
                    Hit hit;
                    float d=city.scene.trace(origin,ray,Horizon,false,&hit);
                    if(d==Horizon) continue;
                    const Light shade=city.sample(hit);
                    float weight=saturate((Horizon-d)/120.f)/samples;
                    sun=sun+shade.day*weight;
                    dark=dark+shade.night*weight;
                    cover+=weight;
                }
                // RGB is the prefiltered, coverage-weighted surface return.
                // Alpha is occlusion so partial skylines filter without halos.
                auto pack=[&](V c) {
                    auto code=[](float f){return uint8_t(std::lround(63.f*saturate(f))*4);};
                    return Pixel{code(c.x),code(c.y),code(c.z),uint8_t(std::lround(255.f*saturate(cover)))};
                };
                size_t at=(top+y)*side*columns+left+x;
                day[at]=pack(sun);
                night[at]=pack(dark);
                // The real lantern blends towards its cool nighttime output
                // at 57% in twilight. Keep the ground and windows visible.
                evening[at]=pack(sun*.43f+dark*.57f);
            }
        }
    };
    std::vector<std::thread> pool;
    for(unsigned i=0;i<std::min(6u,std::max(1u,std::thread::hardware_concurrency()));++i)
        pool.emplace_back(worker);
    for(auto& thread:pool) thread.join();
    size_t occupied=0;
    for(auto c:day) occupied+=c[3]>0;
    if(occupied<count/20 || occupied>9*count/10) throw std::runtime_error("Incomplete reflection bake");
    std::cout<<stations<<" stations in "<<length<<" m, "<<occupied<<" / "<<count<<" covered texels\n";
    // Diagnostic rays are reported in metres around the closed course.
    std::ofstream report(dir+"/zenith.csv");
    report.exceptions(std::ios::badbit|std::ios::failbit);
    report<<"station,m,x,y,z,overhead\n";
    for(unsigned k=0;k<stations;++k) {
        auto p=centres[k];
        report<<k<<','<<length*k/stations<<','<<p.x<<','<<p.y<<','<<p.z<<','
              <<city.scene.trace(p,{0,1,0},Horizon)<<'\n';
    }
    save(dir+"/facets.bin",day);
    save(dir+"/lit_facets.bin",night);
    save(dir+"/dusk_facets.bin",evening);
}
}

int main(int argc,char** argv) {
    try {
        selfTest();
        if(argc==2&&std::string(argv[1])=="--test") return 0;
        if(argc!=3) throw std::runtime_error("Expected scratch directory and tile size");
        auto side=std::stoi(argv[2]);
        if(side<8||side>64) throw std::runtime_error("Invalid dome side");
        bake(argv[1],unsigned(side));
        return 0;
    } catch(const std::exception& e) {
        std::cerr<<e.what()<<'\n';
        return 1;
    }
}
