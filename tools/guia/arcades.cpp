// Offline, metric light charts for Macau's arcades. A street may have a
// driveway under the first floor, an open lane and an elevated road above
// it. Each actual plane gets its own samples, independent of camera or lap.
#include "scene.h"
#include <algorithm>
#include <array>
#include <atomic>
#include <cmath>
#include <cstdint>
#include <fstream>
#include <iostream>
#include <limits>
#include <map>
#include <numeric>
#include <stdexcept>
#include <string>
#include <thread>
#include <vector>

namespace {
using namespace guia;

// The same ceiling panels which are visible from the car are area lights.
// Index their emitting triangles in metre cells before launching workers.
// Give every wall face a local penumbra without adding web light passes.
struct Emitter { V point; float power; };
struct LightGrid {
    static constexpr float Radius=12.f;
    std::map<std::pair<int,int>,std::vector<Emitter>> cells;
    unsigned fixtures=0,spots=0;
    static int cell(float v) { return int(std::floor(v/Radius)); }
    void add(V a,V b,V c,bool downlight) {
        float area=(b-a).cross(c-a).norm()*.5f;
        if (area<1.e-5f || area>3.f) throw std::runtime_error("Unexpected ceiling lamp area");
        // A small recessed optic has higher radiance per square metre
        // than a broad diffuse panel. Keep both tied to the real aperture.
        float power=area*(downlight?9.f:1.f);
        if (downlight) ++spots;
        V focus=(a+b+c)*(1.f/3);
        focus.y-=.02f;
        for (int z=cell(focus.z)-1;z<=cell(focus.z)+1;++z)
            for (int x=cell(focus.x)-1;x<=cell(focus.x)+1;++x)
                cells[{x,z}].push_back({focus,power});
        ++fixtures;
    }
    float light(V p,V normal,const Scene& scene) const {
        auto it=cells.find({cell(p.x),cell(p.z)});
        if (it==cells.end()) return 0;
        float amount=0;
        for (const Emitter& lamp:it->second) {
            V delta=lamp.point-p;
            float d2=delta.dot(delta),up=normal.dot(delta);
            if (d2>=Radius*Radius || up<=0.f || delta.y<=0.f) continue;
            float d=std::sqrt(d2);
            // Lambertian surface viewed from a louvred, downward emitter.
            float cosine=delta.y/d;
            float taper=std::min(1.f,(1.f-d2/(Radius*Radius))*2.f);
            float value=up/d*cosine*cosine*cosine*taper*taper*lamp.power/(d2+.72f);
            if (value<.000009f) continue;
            if (d<.04f || scene.trace(p,delta*(1.f/d),d-.02f,true)==d-.02f) amount+=value;
        }
        return 1.f-std::exp(-13.f*amount);
    }
};

struct Mesh {
    std::vector<V> p,n;
    std::vector<Colour> tint;
    std::vector<UV> uv;
    std::vector<unsigned> index,parent;
    unsigned find(unsigned i) {
        while (parent[i]!=i) { parent[i]=parent[parent[i]]; i=parent[i]; }
        return i;
    }
    Mesh(Stream& src,Scene& scene,LightGrid& lamps) {
        unsigned nv=src.count(3000000),ni=src.count(9000000);
        if (ni%3) throw std::runtime_error("Bad index array");
        p=src.read<V>(nv); n=src.read<V>(nv); tint=src.read<Colour>(nv);
        index=src.read<unsigned>(ni);
        parent.resize(nv);
        std::iota(parent.begin(),parent.end(),0);
        for (size_t i=0;i<index.size();i+=3) {
            unsigned a=index[i],b=index[i+1],c=index[i+2];
            if (a>=nv || b>=nv || c>=nv) throw std::runtime_error("Bad triangle");
            auto normal=(p[b]-p[a]).cross(p[c]-p[a]);
            if (normal.dot(normal)>1.e-6f)
                scene.triangles.push_back({p[a],p[b],p[c]});
            bool downlight=std::abs(tint[a][3]-.552f)<.005f;
            if ((downlight || std::abs(tint[a][3]-.572f)<.005f) && n[a].y<-.98f)
                lamps.add(p[a],p[b],p[c],downlight);
            // Share samples along connected edges, never across a seam.
            parent[find(b)]=find(a);
            parent[find(c)]=find(a);
        }
        for (unsigned k=0;k<nv;++k) parent[k]=find(k);
    }
};
struct Plate {
    V origin{},u{},v{},n{};
    float minU=0,maxU=0,minV=0,maxV=0;
    float density=0;
    unsigned mesh=0,key=0;
    int width=0,height=0,x=0,y=0;
    UV project(V p) const { auto d=p-origin; return {d.dot(u),d.dot(v)}; }
    void dimensions(float factor) {
        width=1+int(std::ceil((maxU-minU)*density*factor));
        height=1+int(std::ceil((maxV-minV)*density*factor));
    }
    V point(float col,float row) const {
        return origin+u*(minU+(maxU-minU)*col/(width-1))
                     +v*(minV+(maxV-minV)*row/(height-1));
    }
};
// Nearby flat components supply the secondary UVs. Sloping roofs and
// continuous curves which cannot be represented by a plane are left alone.
void collect(const Mesh& m,unsigned number,const std::vector<V>& road,std::vector<Plate>& output) {
    std::vector<Plate> parts(m.p.size());
    for (unsigned i=0;i<m.index.size();i+=3) {
        unsigned k=m.index[i],root=m.parent[k];
        Plate& t=parts[root];
        if (t.n.dot(t.n)>.5f) continue;
        t.origin=m.p[root];
        t.n=m.n[root].unit();
        V d=m.p[m.index[i+1]]-m.p[k];
        if (std::abs(t.n.y)<.99f) d=V{0,1,0}.cross(t.n);
        t.v=t.n.cross(d).unit();
        t.u=t.v.cross(t.n);
        t.density=1.f;
        t.mesh=number;
        t.key=root;
    }
    for (unsigned i=0;i<m.p.size();++i) {
        Plate& t=parts[m.parent[i]];
        if (t.n.dot(m.n[i])<.9995f || std::abs((m.p[i]-t.origin).dot(t.n))>.025f) t.density=0;
        auto a=t.project(m.p[i]);
        t.minU=std::min(t.minU,a.u); t.maxU=std::max(t.maxU,a.u);
        t.minV=std::min(t.minV,a.v); t.maxV=std::max(t.maxV,a.v);
    }
    for (auto& t:parts) {
        float w=t.maxU-t.minU,h=t.maxV-t.minV;
        // Narrow inlaid paving follows the same light as the ground.
        bool inlay=std::abs(m.tint[t.key][3]-.612f)<.005f && t.n.y>.92f;
        if (!t.density || std::min(w,h)<(inlay?.12f:.28f) || std::max(w,h)>132.f || w*h<.72f) continue;
        auto p=t.origin+t.u*((t.minU+t.maxU)*.5f)+t.v*((t.minV+t.maxV)*.5f);
        float best=1e9f,level=0;
        for (const V& r:road) {
            float d=(p.x-r.x)*(p.x-r.x)+(p.z-r.z)*(p.z-r.z);
            if (d<best) { best=d; level=p.y-r.y; }
        }
        auto tag=m.tint[t.key][3];
        bool street=tag>.60f && tag<.706f;
        // A covered walk can run a whole block away from the track.
        // A centroid test drops its near end too. Adjacent pieces of the
        // same material are welded by SurfaceTool before this pass.
        if (best>54*54 && street && t.n.y>.86f && std::max(w,h)>18.f) {
            for (const V& r:road) {
                UV a=t.project(r);
                V near=t.origin+t.u*std::clamp(a.u,t.minU,t.maxU)+t.v*std::clamp(a.v,t.minV,t.maxV);
                V delta=near-r;
                float d=delta.x*delta.x+delta.z*delta.z;
                if (d<best && delta.y<4.2f) { best=d; level=delta.y; }
            }
        }
        bool paving=t.n.y>.86f && level<4.2f;
        if (best>54*54 || level< -3.f || level>22.f || (!street && !paving && w*h<2.5f)) continue;
        float rate=street ? 3.4f : 1.48f;
        if (paving || (street && t.n.y<-.6f)) rate=street ? 6.2f : 3.86f;
        if (level>12.f) rate*=.6f;
        if (best>38*38) rate*=.7f;
        t.density=rate;
        output.push_back(t);
    }
}

bool arrange(std::vector<Plate>& plates,int side,float scale) {
    for (auto& t:plates) t.dimensions(scale);
    std::sort(plates.begin(),plates.end(),[](const Plate& a,const Plate& b) {
        if (a.height!=b.height) return a.height>b.height;
        if (a.width!=b.width) return a.width>b.width;
        if (a.mesh!=b.mesh) return a.mesh<b.mesh;
        return a.key<b.key;
    });
    int rows=0,left=0,height=0;
    for (auto& t:plates) {
        if (t.width+1>=side) return false;
        if (left+t.width+1>=side) { rows+=height+1; height=0; left=0; }
        if (rows+t.height>=side) return false;
        t.x=left; t.y=rows;
        left+=t.width+1;
        height=std::max(height,t.height);
    }
    return true;
}

void mapCharts(std::vector<Mesh>& meshes,std::vector<Plate>& plates,int side) {
    float lo=.01f,hi=2.1f;
    for (int i=0;i<14;++i) {
        float mid=.5f*(lo+hi);
        if (arrange(plates,side,mid)) lo=mid;
        else hi=mid;
    }
    if (lo<.18f || !arrange(plates,side,lo)) throw std::runtime_error("Need a larger atlas");
    size_t assigned=0,points=0;
    std::vector<std::vector<const Plate*>> byMesh(meshes.size());
    for (const auto& t:plates) {
        auto& lookup=byMesh[t.mesh];
        if (lookup.empty()) lookup.resize(meshes[t.mesh].p.size(),nullptr);
        lookup[t.key]=&t;
        assigned+=t.width*t.height;
    }
    for (unsigned i=0;i<meshes.size();++i) {
        auto& mesh=meshes[i];
        if (byMesh[i].empty()) continue;
        mesh.uv.resize(mesh.p.size(),UV{0,0});
        for (unsigned j=0;j<mesh.p.size();++j) {
            const Plate* t=byMesh[i][mesh.parent[j]];
            if (!t) continue;
            auto a=t->project(mesh.p[j]);
            // Half-texel inset plus a spare pixel between packed charts.
            float u=t->x+.5f+(a.u-t->minU)/(t->maxU-t->minU)*(t->width-1);
            float v=t->y+.5f+(a.v-t->minV)/(t->maxV-t->minV)*(t->height-1);
            mesh.uv[j]={u/side,v/side};
            ++points;
        }
    }
    std::cout<<plates.size()<<" charts, "<<points<<" mapped vertices, "<<assigned<<" texels, density scale "<<lo<<"\n";
}

constexpr int Rays=20;
std::array<V,Rays> hemisphere(const Plate& t) {
    std::array<V,Rays> result;
    for (int i=0;i<Rays;++i) {
        float r2=(i+.5f)/Rays,angle=i*2.39996323f;
        result[i]=t.n*std::sqrt(1-r2)+(t.u*std::cos(angle)+t.v*std::sin(angle))*std::sqrt(r2);
    }
    return result;
}

void illuminate(const Plate& t,const Scene& scene,const std::vector<V>& suns,int side,
                std::vector<Pixel>& pixels,const LightGrid& lamps,std::vector<uint8_t>& fixture) {
    auto rays=hemisphere(t);
    for (int y=0;y<t.height;++y) {
        for (int x=0;x<t.width;++x) {
            // Inset the border rather than sampling the back of a
            // perpendicular neighbour. Do not cross thin doorway reveals.
            float col=std::clamp(float(x),.14f,t.width-1.14f);
            float row=std::clamp(float(y),.14f,t.height-1.14f);
            V origin=t.point(col,row)+t.n*.026f;
            float ambient=0;
            for (V ray:rays) {
                float distance=scene.trace(origin,ray,11.f);
                ambient+=distance/(distance+2.1f);
            }
            int at=(t.y+y)*side+t.x+x;
            Pixel& dest=pixels[at];
            fixture[at]=uint8_t(std::lround(255.f*lamps.light(origin,t.n,scene)));
            dest[0]=uint8_t(std::clamp(std::lround(ambient*255.f*13.1f/(Rays*11.f)),0L,255L));
            for (int j=0;j<3;++j) {
                bool visible=t.n.dot(suns[j])>0 && scene.trace(origin,suns[j],560.f,true)==560.f;
                dest[j+1]=visible?255:0;
            }
        }
    }
}

void bake(const std::string& directory,int side) {
    Stream src(directory+"/plates.bin");
    if (src.read<std::array<char,4>>(1)[0]!=std::array<char,4>{'A','G','0','1'})
        throw std::runtime_error("Wrong light input");
    auto road=src.read<V>(src.count(20000));
    auto suns=src.read<V>(3);
    for (V sun:suns)
        if (std::abs(sun.norm()-1)>.002f || sun.y<.02f) throw std::runtime_error("Invalid sun vector");
    unsigned count=src.count(4096);
    std::vector<Mesh> meshes;
    std::vector<Plate> plates;
    Scene scene;
    LightGrid lamps;
    for (unsigned i=0;i<count;++i) {
        meshes.emplace_back(src,scene,lamps);
        collect(meshes.back(),i,road,plates);
    }
    if (plates.empty() || scene.triangles.empty() || scene.triangles.size()>8000000)
        throw std::runtime_error("Incomplete lighting geometry");
    mapCharts(meshes,plates,side);
    scene.tree.reserve(scene.triangles.size()/2);
    scene.branch(0,unsigned(scene.triangles.size()));
    if (!lamps.spots || lamps.fixtures==lamps.spots) throw std::runtime_error("Re-bake the district with ceiling fixtures");
    std::cout<<lamps.fixtures<<" emitter triangles ("<<lamps.spots<<" downlight) in "<<lamps.cells.size()<<" neighbourhoods\n";
    std::vector<Pixel> pixels(side*side);
    std::vector<uint8_t> fixture(side*side);
    std::atomic<size_t> cursor{0};
    std::vector<std::thread> workers;
    unsigned jobs=std::clamp(std::thread::hardware_concurrency(),1u,6u);
    for (unsigned j=0;j<jobs;++j) workers.emplace_back([&]{
        for (;;) {
            size_t k=cursor++;
            if (k>=plates.size()) return;
            illuminate(plates[k],scene,suns,side,pixels,lamps,fixture);
        }
    });
    for (auto& th:workers) th.join();
    // Mild cross-filter within each chart, never into a neighbouring
    // wall. In particular there are no global, bleeding atlas mipmaps.
    const auto original=pixels;
    std::vector<uint8_t> evening(2*side*side);
    for (const Plate& t:plates) {
        for (int row=0;row<t.height;++row) for (int col=0;col<t.width;++col) {
            int i=(t.y+row)*side+(t.x+col);
            for (int c=0;c<5;++c) {
                auto read=[&](int j){ return c==4 ? fixture[j] : original[j][c]; };
                int s=read(i)*8;
                s+=read(col ? i-1 : i)+read(col+1<t.width ? i+1 : i);
                s+=read(row ? i-side : i)+read(row+1<t.height ? i+side : i);
                if (c==4) evening[2*i+1]=uint8_t((s+6)/12);
                else pixels[i][c]=uint8_t((s+6)/12);
            }
            evening[2*i]=pixels[i][0];
        }
    }
    std::ofstream out(directory+"/panels.bin",std::ios::binary);
    out.exceptions(std::ios::failbit | std::ios::badbit);
    auto put=[&out](uint32_t x){ out.write(reinterpret_cast<char*>(&x),sizeof(x)); };
    put(side); put(count);
    out.write(reinterpret_cast<const char*>(pixels.data()),std::streamsize(pixels.size()*sizeof(Pixel)));
    out.write(reinterpret_cast<const char*>(evening.data()),std::streamsize(evening.size()));
    for (const auto& m:meshes) {
        put(uint32_t(m.uv.size()));
        if (!m.uv.empty())
            out.write(reinterpret_cast<const char*>(m.uv.data()),std::streamsize(m.uv.size()*sizeof(UV)));
    }
    out.close();
    std::cout<<scene.triangles.size()<<" blockers, "<<Rays<<" cosine samples, "<<side<<" square\n";
}
}  // namespace

int main(int argc,char** argv) {
    try {
        if (argc!=3) throw std::runtime_error("Expected input directory and atlas dimension");
        int size=std::stoi(argv[2]);
        if (size<256 || size>2048) throw std::runtime_error("Invalid atlas side");
        bake(argv[1],size);
        return 0;
    } catch (const std::exception& e) {
        std::cerr<<e.what()<<'\n';
        return 1;
    }
}
