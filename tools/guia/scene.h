#pragma once
// Offline world-space geometry used by the arcade light and car reflection bakes.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <fstream>
#include <stdexcept>
#include <string>
#include <vector>

namespace guia {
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
// Optional reference into per-triangle material data. The BVH partitions
// faces in place. The reference follows each face through the sort.
struct Face { V a,b,c; unsigned surface=0; };
struct Hit { unsigned surface=0; float u=0,v=0; };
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
    float trace(V origin,V ray,float limit,bool any=false,Hit* first=nullptr) const {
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
                    if (first) *first={t.surface,u,v};
                }
            }
        }
        return limit;
    }
};
}  // namespace guia
