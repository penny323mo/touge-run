// Offline, metric light charts for Macau's arcades. A street may have a
// driveway under the first floor, an open lane and an elevated road above
// it. Each actual plane gets its own samples, independent of camera or lap.
#include <algorithm>
#include <array>
#include <atomic>
#include <cmath>
#include <cstdint>
#include <fstream>
#include <iostream>
#include <limits>
#include <numeric>
#include <stdexcept>
#include <string>
#include <thread>
#include <vector>

namespace {
struct V {
    float x, y, z;
    V operator+(V b) const { return {x+b.x,y+b.y,z+b.z}; }
    V operator-(V b) const { return {x-b.x,y-b.y,z-b.z}; }
    V operator*(float v) const { return {x*v,y*v,z*v}; }
    float dot(V b) const { return x*b.x + y*b.y + z*b.z; }
    float norm() const { return std::sqrt(dot(*this)); }
    V unit() const { return *this*(1.f/std::max(norm(),1.e-8f)); }
    V cross(V b) const { return {y*b.z-z*b.y,z*b.x-x*b.z,x*b.y-y*b.x}; }
    float at(int d) const { return d==0 ? x : d==1 ? y : z; }
};
struct UV { float u,v; };
using Pixel=std::array<uint8_t,4>;
using Colour=std::array<float,4>;
static_assert(sizeof(V)==12 && sizeof(UV)==8 && sizeof(Colour)==16);
struct Stream {
    std::ifstream in;
    explicit Stream(const std::string& name):in(name,std::ios::binary) {
        in.exceptions(std::ios::failbit | std::ios::badbit);
    }
    unsigned count(unsigned limit) {
        uint32_t n=0;
        in.read(reinterpret_cast<char*>(&n),sizeof(n));
        if (!n || n>limit) throw std::runtime_error("Bad geometry size");
        return n;
    }
    template<class T> std::vector<T> read(size_t n) {
        std::vector<T> data(n);
        in.read(reinterpret_cast<char*>(data.data()),sizeof(T)*n);
        return data;
    }
};

struct Bounds {
    V lo{1e9f,1e9f,1e9f},hi{-1e9f,-1e9f,-1e9f};
    void add(V p) {
        lo={std::min(lo.x,p.x),std::min(lo.y,p.y),std::min(lo.z,p.z)};
        hi={std::max(hi.x,p.x),std::max(hi.y,p.y),std::max(hi.z,p.z)};
    }
    bool crosses(V p,V inv,float length) const {
        V a=lo-p,b=hi-p;
        float x=a.x*inv.x,X=b.x*inv.x,y=a.y*inv.y,Y=b.y*inv.y,z=a.z*inv.z,Z=b.z*inv.z;
        float first=std::max(std::min(x,X),std::max(std::min(y,Y),std::min(z,Z)));
        float last=std::min(std::max(x,X),std::min(std::max(y,Y),std::max(z,Z)));
        return first<=last && last>0 && first<length;
    }
};
struct Face { V a,b,c; };
struct Node {
    Bounds box;
    unsigned begin,end,right=0;
};
struct Scene {
    std::vector<Face> triangles;
    std::vector<Node> tree;
    unsigned branch(unsigned begin,unsigned end) {
        unsigned id=unsigned(tree.size());
        tree.push_back({{},begin,end});
        auto& box=tree.back().box;
        for (unsigned i=begin;i<end;++i) {
            const auto& t=triangles[i];
            box.add(t.a); box.add(t.b); box.add(t.c);
        }
        if (end-begin>6) {
            V extent=box.hi-box.lo;
            int dim=extent.x>extent.y ? 0 : 1;
            if (extent.z>extent.at(dim)) dim=2;
            unsigned mid=(begin+end)/2;
            std::nth_element(triangles.begin()+begin,triangles.begin()+mid,triangles.begin()+end,
                [dim](const Face& a,const Face& b) {
                    return (a.a+a.b+a.c).at(dim)<(b.a+b.b+b.c).at(dim);
                });
            branch(begin,mid);
            auto right=branch(mid,end);
            tree[id].right=right;
        }
        return id;
    }
    float trace(V origin,V ray,float limit,bool any=false) const {
        auto inv=[](float f) { return std::abs(f)>1.e-8f ? 1.f/f : std::copysign(1.e8f,f); };
        V inverse{inv(ray.x),inv(ray.y),inv(ray.z)};
        unsigned stack[48]={0},depth=1;
        while (depth) {
            unsigned id=stack[--depth];
            const auto& node=tree[id];
            if (!node.box.crosses(origin,inverse,limit)) continue;
            if (node.right) {
                stack[depth++]=node.right;
                stack[depth++]=id+1;
                continue;
            }
            for (unsigned k=node.begin;k<node.end;++k) {
                const Face& t=triangles[k];
                V b=t.b-t.a,c=t.c-t.a,h=ray.cross(c);
                float det=b.dot(h);
                if (std::abs(det)<1.e-8f) continue;
                V rel=origin-t.a;
                float u=rel.dot(h)/det;
                if (u<0 || u>1) continue;
                V q=rel.cross(b);
                float v=ray.dot(q)/det;
                if (v<0 || u+v>1) continue;
                float d=c.dot(q)/det;
                if (d>.001f && d<limit) {
                    if (any) return d;
                    limit=d;
                }
            }
        }
        return limit;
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
    Mesh(Stream& src,Scene& scene) {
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
        if (!t.density || std::min(w,h)<.28f || std::max(w,h)>132.f || w*h<.72f) continue;
        auto p=t.origin+t.u*((t.minU+t.maxU)*.5f)+t.v*((t.minV+t.maxV)*.5f);
        float best=1e9f,level=0;
        for (const V& r:road) {
            float d=(p.x-r.x)*(p.x-r.x)+(p.z-r.z)*(p.z-r.z);
            if (d<best) { best=d; level=p.y-r.y; }
        }
        auto tag=m.tint[t.key][3];
        bool street=tag>.60f && tag<.706f;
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

void illuminate(const Plate& t,const Scene& scene,const std::vector<V>& suns,int side,std::vector<Pixel>& pixels) {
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
            Pixel& dest=pixels[(t.y+y)*side+t.x+x];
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
    for (unsigned i=0;i<count;++i) {
        meshes.emplace_back(src,scene);
        collect(meshes.back(),i,road,plates);
    }
    if (plates.empty() || scene.triangles.empty() || scene.triangles.size()>8000000)
        throw std::runtime_error("Incomplete lighting geometry");
    mapCharts(meshes,plates,side);
    scene.tree.reserve(scene.triangles.size()/2);
    scene.branch(0,unsigned(scene.triangles.size()));
    std::vector<Pixel> pixels(side*side);
    std::atomic<size_t> cursor{0};
    std::vector<std::thread> workers;
    unsigned jobs=std::clamp(std::thread::hardware_concurrency(),1u,6u);
    for (unsigned j=0;j<jobs;++j) workers.emplace_back([&]{
        for (;;) {
            size_t k=cursor++;
            if (k>=plates.size()) return;
            illuminate(plates[k],scene,suns,side,pixels);
        }
    });
    for (auto& th:workers) th.join();
    // Mild cross-filter within each chart, never into a neighbouring
    // wall. In particular there are no global, bleeding atlas mipmaps.
    const auto original=pixels;
    for (const Plate& t:plates) {
        for (int row=0;row<t.height;++row) for (int col=0;col<t.width;++col) {
            int i=(t.y+row)*side+(t.x+col);
            for (int c=0;c<4;++c) {
                int s=original[i][c]*8;
                s+=original[col ? i-1 : i][c]+original[col+1<t.width ? i+1 : i][c];
                s+=original[row ? i-side : i][c]+original[row+1<t.height ? i+side : i][c];
                pixels[i][c]=uint8_t((s+6)/12);
            }
        }
    }
    std::ofstream out(directory+"/panels.bin",std::ios::binary);
    out.exceptions(std::ios::failbit | std::ios::badbit);
    auto put=[&out](uint32_t x){ out.write(reinterpret_cast<char*>(&x),sizeof(x)); };
    put(side); put(count);
    out.write(reinterpret_cast<const char*>(pixels.data()),std::streamsize(pixels.size()*sizeof(Pixel)));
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
