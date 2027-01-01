// Project the actual grove surfaces and surveyed architecture into a strip
// on the road ribbon. No ray tracing or scene searches in the browser.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <string>
#include <unordered_map>
#include <vector>

namespace {
constexpr int Border = 4;
constexpr float Pitch = 0.16f, Cell = 5.f;

struct Vec {
    float x, y, z;
    Vec operator+(Vec b) const { return {x + b.x, y + b.y, z + b.z}; }
    Vec operator-(Vec b) const { return {x - b.x, y - b.y, z - b.z}; }
    Vec operator*(float f) const { return {x * f, y * f, z * f}; }
    float dot(Vec b) const { return x * b.x + y * b.y + z * b.z; }
    Vec cross(Vec b) const { return {y * b.z - z * b.y, z * b.x - x * b.z, x * b.y - y * b.x}; }
    Vec unit() const { return *this * (1.f / std::sqrt(dot(*this))); }
};
struct Sample { Vec centre, right; };
struct Transform { Vec x, y, z, origin; };
static_assert(sizeof(Transform) == 48 && sizeof(Sample) == 24);

struct Input {
    std::ifstream in;
    explicit Input(const std::string &file) : in(file, std::ios::binary) {
        in.exceptions(std::ios::badbit | std::ios::failbit);
    }
    template<class T> T read() {
        T value{};
        in.read(reinterpret_cast<char *>(&value), sizeof(T));
        return value;
    }
    template<class T> std::vector<T> array(size_t count) {
        std::vector<T> result(count);
        if (count)
            in.read(reinterpret_cast<char *>(result.data()), sizeof(T) * count);
        return result;
    }
    uint32_t count(uint32_t max) {
        auto n = read<uint32_t>();
        if (!n || n > max) throw std::runtime_error("Invalid geometry count");
        return n;
    }
};

struct Texcoord { float u, v; };
struct Branches {
    std::vector<Vec> positions;
    std::vector<Texcoord> uv;
    std::vector<uint32_t> indices;
};
struct Canopy {
    int width, height;
    std::vector<uint8_t> rgba;
    std::vector<Branches> models;
    explicit Canopy(const std::string &file) {
        Input in(file);
        width = in.read<int>();
        height = in.read<int>();
        if(width != 1024 || height != 512)
            throw std::runtime_error("Wrong foliage texture dimensions");
        rgba.resize(width * height * 4);
        in.in.read(reinterpret_cast<char*>(rgba.data()),rgba.size());
        auto count = in.read<uint32_t>();
        // A Hong Kong export appends the subtropical crown to the four shared forms.
        if(count != 4 && count != 5)throw std::runtime_error("Unexpected grove size");
        models.resize(count);
        for(auto &m: models) {
            auto nv=in.read<uint32_t>(),ni=in.read<uint32_t>();
            if(nv==0 || nv>2200 || ni>1260 || ni%3)
                throw std::runtime_error("Invalid branch surface");
            for(unsigned i=0;i<nv;i++)m.positions.push_back(in.read<Vec>());
            for(unsigned i=0;i<nv;i++)m.uv.push_back(in.read<Texcoord>());
            for(unsigned i=0;i<ni;i++) {
                auto j=in.read<uint32_t>();
                if(j>=nv)throw std::runtime_error("Invalid branch index");
                m.indices.push_back(j);
            }
        }
    }
    bool covered(float u, float v) const {
        int x=std::clamp(int(u*width),0,width-1), y=std::clamp(int(v*height),0,height-1);
        return rgba[4*(y*width+x)+3] >= 79;
    }
};

// A column of parallel rays becomes one cell in the plane normal to
// the sun. Store the inverse of each projected quad once.
struct Quad {
    Vec top, across, down;
    float ia, ib, ic, id;
    bool blocks(Vec ray) const {
        Vec p = ray - top;
        const float u = p.x * ia + p.y * ib, v = p.x * ic + p.y * id;
        if (u < 0 || u >= 1 || v < 0 || v >= 1 || p.z + 0.02f >= across.z * u + down.z * v)
            return false;
        return true;
    }
};

using Key = uint64_t;
Key key(int x, int y) { return (Key(uint32_t(x)) << 32) | uint32_t(y); }
int cell(float x) { return int(std::floor(x / Cell)); }
struct Sun {
    Vec sun, right, up;
    std::vector<Quad> quads;
    std::unordered_map<Key, std::vector<size_t>> bins;
    explicit Sun(Vec dir) : sun(dir), right(Vec{dir.z, 0, -dir.x}.unit()), up(dir.cross(right)) {}
    Vec project(Vec p) const { return {right.dot(p), up.dot(p), sun.dot(p)}; }

    void face(Vec a, Vec side, Vec height) {
        a = project(a);
        auto b = project(side), c = project(height);
        float determinant = b.x * c.y - c.x * b.y;
        if (std::abs(determinant) < 0.00001f)
            return;
        size_t index = quads.size();
        quads.push_back({a, b, c, c.y / determinant, -c.x / determinant,
                         -b.y / determinant, b.x / determinant});
        auto lower = [](float o, float x, float y) { return cell(o + std::min(0.f,x) + std::min(0.f,y)); };
        auto upper = [](float o, float x, float y) { return cell(o + std::max(0.f,x) + std::max(0.f,y)); };
        for (int y = lower(a.y,b.y,c.y); y <= upper(a.y,b.y,c.y); ++y)
            for (int x = lower(a.x,b.x,c.x); x <= upper(a.x,b.x,c.x); ++x)
                bins[key(x,y)].push_back(index);
    }

    // Only allocate light-plane tiles near the actual driving surface.
    // A 5 cm sample is finer than both the texture pitch and the pixel
    // offsets in render(). This bounds memory independently of world area.
    static constexpr int Side=100;
    using Depth=std::array<float,Side*Side>;
    std::unordered_map<Key,Depth> heights;
    void reserve(const std::vector<Sample> &path, float radius) {
        for(const auto &station:path) {
            auto centre=project(station.centre);
            for(int x=cell(centre.x-radius);x<=cell(centre.x+radius);++x)
                for(int y=cell(centre.y-radius);y<=cell(centre.y+radius);++y) {
                    auto pair=heights.try_emplace(key(x,y));
                    if(pair.second)pair.first->second.fill(-1e7f);
                }
        }
    }
    void tree(const Transform &t, const Canopy &forest, const Branches &mesh) {
        std::vector<Vec> positions;
        positions.reserve(mesh.positions.size());
        for(auto p:mesh.positions)positions.push_back(project(t.origin+t.x*p.x+t.y*p.y+t.z*p.z));
        for(size_t i=0;i<mesh.indices.size();i+=3) {
            auto a=mesh.indices[i], b=mesh.indices[i+1], c=mesh.indices[i+2];
            raster(positions[a],positions[b],positions[c],&forest,mesh.uv[a],mesh.uv[b],mesh.uv[c]);
        }
    }

    // Triangles have already been projected to light space. Bark and
    // leaves use the alpha atlas. Terrain and architecture are opaque.
    void raster(Vec p, Vec q, Vec r, const Canopy *forest=nullptr,
                Texcoord u={}, Texcoord v={}, Texcoord w={}) {
        auto e=q-p, f=r-p;
        float determinant=e.x*f.y-e.y*f.x;
        if(std::abs(determinant)<.00001f)return;
        float ix=f.y/determinant, iy=-f.x/determinant, jx=-e.y/determinant, jy=e.x/determinant;
        float x0=std::min({p.x,q.x,r.x}), y0=std::min({p.y,q.y,r.y});
        float x1=std::max({p.x,q.x,r.x}), y1=std::max({p.y,q.y,r.y});
        for(int x=cell(x0);x<=cell(x1);++x)for(int y=cell(y0);y<=cell(y1);++y) {
            auto tile=heights.find(key(x,y));
            if(tile==heights.end())continue;
            auto pos=[](float a,int origin){return std::clamp(int((a-origin*Cell)*(Side/Cell)),0,Side-1);};
            int left=pos(x0,x),right_edge=pos(x1,x),top=pos(y0,y),bottom=pos(y1,y);
            for(int ty=top;ty<=bottom;ty++) {
                float dy=y*Cell+(ty+.5f)*(Cell/Side)-p.y;
                for(int tx=left;tx<=right_edge;tx++) {
                    float dx=x*Cell+(tx+.5f)*(Cell/Side)-p.x;
                    float s=dx*ix+dy*iy, l=dx*jx+dy*jy;
                    if(s<0 || l<0 || s+l>1)continue;
                    float z=p.z+e.z*s+f.z*l;
                    auto &d=tile->second[ty*Side+tx];
                    if(z>d && (!forest || forest->covered(u.u+(v.u-u.u)*s+(w.u-u.u)*l,u.v+(v.v-u.v)*s+(w.v-u.v)*l)))d=z;
                }
            }
        }
    }

    // Stream one mesh at a time so the whole city need not remain in
    // memory alongside the sparse light-plane tiles for this sun.
    void city(Input &input) {
        if (input.read<std::array<char,4>>() != std::array<char,4>{'G','S','A','1'})
            throw std::runtime_error("Missing Guia surfaces");
        for (int layer=0; layer<3; ++layer) {
            auto meshes=input.count(4096);
            for (unsigned m=0; m<meshes; ++m) {
                auto surfaces=input.count(256);
                for (unsigned s=0; s<surfaces; ++s) {
                    auto nv=input.count(2000000), ni=input.read<uint32_t>();
                    if (ni>6000000 || (ni ? ni : nv)%3)
                        throw std::runtime_error("Invalid Guia face count");
                    auto v=input.array<Vec>(nv);
                    auto idx=input.array<uint32_t>(ni);
                    for (auto &p:v) {
                        if (!(p.dot(p)<1e8f))
                            throw std::runtime_error("Out-of-bounds Guia vertex");
                        p=project(p);
                    }
                    for (unsigned i=0; i<(ni ? ni : nv); i+=3) {
                        if (ni) raster(v.at(idx[i]),v.at(idx[i+1]),v.at(idx[i+2]));
                        else raster(v[i],v[i+1],v[i+2]);
                    }
                }
            }
        }
        if (input.in.peek()!=std::char_traits<char>::eof())
            throw std::runtime_error("Trailing Guia data");
    }

    void building(const Transform &t) {
        // Three faces looking into the light cover the whole projected volume.
        Vec corner = t.origin - (t.x + t.y + t.z) * .5f;
        face(corner + (sun.dot(t.x) > 0 ? t.x : Vec{}), t.y, t.z);
        face(corner + (sun.dot(t.y) > 0 ? t.y : Vec{}), t.x, t.z);
        face(corner + (sun.dot(t.z) > 0 ? t.z : Vec{}), t.x, t.y);
    }

    bool blocked(Vec p) const {
        int x=cell(p.x),y=cell(p.y);
        auto k=key(x,y);
        auto tile=heights.find(k);
        if(tile!=heights.end()) {
            int px=std::clamp(int((p.x-x*Cell)*(Side/Cell)),0,Side-1);
            int py=std::clamp(int((p.y-y*Cell)*(Side/Cell)),0,Side-1);
            if(tile->second[py*Side+px]>p.z+.02f)return true;
        }
        auto it = bins.find(k);
        if (it != bins.end())
            for (auto i : it->second)
                if (quads[i].blocks(p))
                    return true;
        return false;
    }
};

// Soften the continuous road ribbon first. Longitudinal taps wrap across
// the grid line, lateral taps stop at the respective road edge. Only then
// copy all four rows of each apron, including the unused final tile tail.
template<int W, int H>
void pack_loop(std::vector<uint8_t> &tex, std::vector<uint8_t> &road, int rows, int width) {
    constexpr int Rows = H - 2 * Border;
    std::vector<uint8_t> across(road.size());
    auto filter=[](int a,int b,int c,int d,int e) { return uint8_t((a+4*b+6*c+4*d+e+8)>>4); };
    for (int row=0; row<rows; ++row) {
        auto p=road.data()+row*W;
        for (int x=0; x<W; ++x)
            across[row*W+x]=filter(p[std::max(x-2,0)],p[std::max(x-1,0)],p[x],
                                   p[std::min(x+1,W-1)],p[std::min(x+2,W-1)]);
    }
    for (int row=0; row<rows; ++row) {
        auto tap=[&](int offset) { return across.data()+((row+rows+offset)%rows)*W; };
        auto a=tap(-2), b=tap(-1), c=tap(0), d=tap(1), e=tap(2);
        for (int x=0; x<W; ++x)
            road[row*W+x]=filter(a[x],b[x],c[x],d[x],e[x]);
    }
    for (int block=0; block<width/W; ++block) {
        for (int y=0; y<H; ++y) {
            int row=(block*Rows+y-Border+rows)%rows;
            std::copy_n(road.data()+row*W,W,tex.data()+y*width+block*W);
        }
    }
}

template<int W, int H>
void render(const std::string &out, const Sun &light, const std::vector<Sample> &path, float length, bool closed, bool terrain) {
    constexpr int Rows = H - 2 * Border;
    const int blocks = int(std::ceil(length / (Pitch * Rows)));
    const int width = blocks * W;
    if (blocks < 1 || width > 4096 || path.size() < 2)
        throw std::runtime_error("Unsupported route extent");
    std::vector<uint8_t> tex(width * H);
    int64_t coverage = 0;
    // Round only the loop boundary, keeping the original 16 cm pitch.
    const int start = closed ? 0 : -Border;
    const int stop = closed ? int(std::lround(length / Pitch)) : blocks * Rows + Border;
    std::vector<uint8_t> road(closed ? W*stop : 0);
    for (int row = start; row < stop; ++row) {
        float index = std::clamp((row + .5f) * Pitch / length, 0.f, 1.f) * (path.size() - 1);
        size_t i = std::min(size_t(index), path.size() - 2);
        float f = index - i;
        Vec mid = light.project(path[i].centre * (1-f) + path[i+1].centre * f);
        Vec side = light.project(path[i].right * (1-f) + path[i+1].right * f);
        // On surveyed roads the ground is a caster. Lift the receiver above
        // the four jittered rays and the 5 cm depth cell, in world up.
        if (terrain) mid=mid+light.project({0,.10f,0});
        // Overlap the end of each strip for bilinear filtering and the two nearest mips.
        const int first = std::max(0, (row - Border + Rows) / Rows - 1);
        const int last = std::min(blocks - 1, (row + Border) / Rows);
        for (int x = 0; x < W; ++x) {
            Vec p = mid + side * ((x + .5f - W * .5f) * Pitch);
            int hits = 0;
            for (Vec delta : {Vec{.049f,.017f,0}, Vec{-.049f,-.017f,0},
                              Vec{-.017f,.049f,0}, Vec{.017f,-.049f,0}})
                hits += light.blocked(p + delta);
            coverage += hits;
            if (closed) {
                road[row*W+x]=uint8_t((hits*218+2)/4);
                continue;
            }
            for (int block = first; block <= last; ++block) {
                int y = row - block * Rows + Border;
                tex.at(y * width + block * W + x) = uint8_t((hits * 255 + 2) / 4);
            }
        }
    }
    if (closed) pack_loop<W,H>(tex,road,stop,width);
    std::ofstream file(out, std::ios::binary);
    file.exceptions(std::ios::badbit | std::ios::failbit);
    file.write(reinterpret_cast<const char *>(tex.data()), tex.size());
    file.close();
    std::cout << " " << int(coverage * 25 / (W * (stop-start))) << "%";
}

void bake(const std::string &folder, const std::string &key, const Canopy &forest) {
    Input input(folder + "/" + key + ".course");
    auto length = input.read<float>();
    std::array<Vec,3> directions{input.read<Vec>(),input.read<Vec>(),input.read<Vec>()};
    const bool guia=key=="trk15";
    const bool hong_kong=key=="trk16" || key=="trk17";
    const bool shuto=key=="trk18";
    const bool closed=guia || key=="trk16" || shuto;
    if (!(length>1 && length<=Pitch*(shuto ? 2040*46 : hong_kong ? 2040*42 : 1016*64)))
        throw std::runtime_error("Unsupported road length");
    auto count = input.count(100000);
    std::vector<Sample> path;
    for (unsigned i = 0; i < count; ++i)
        path.push_back(input.read<Sample>());
    if (path.size()<2 || (closed && (path.front().centre-path.back().centre).dot(
            path.front().centre-path.back().centre)>.0001f))
        throw std::runtime_error("Incomplete road path");
    std::array<std::vector<Transform>,4> groups;
    std::array<uint32_t,2> species{};
    for (int k : {0,1,2,3}) {
        count=input.read<uint32_t>();
        if (count>1000000 || (guia && ((k==0) != (count!=0))) ||
            ((hong_kong || shuto) && ((k==0 && !count) || (k>=2 && count))))
            throw std::runtime_error("Invalid road caster count");
        if (count && k<2)species[k]=input.read<uint32_t>();
        for(unsigned i=0;i<count;++i)groups[k].push_back(input.read<Transform>());
    }
    const auto geometry=input.in.tellg();
    std::cout << key << std::flush;
    const std::array<std::string,3> times{"day","dusk","dawn"};
    // Only the current projection is resident. City shops, trees and
    // poles use exactly the same coordinate system as the four road taps.
    for(size_t t=0;t<times.size();++t) {
        Sun light(directions[t]);
        light.reserve(path,(hong_kong || shuto) ? 8.9f : 6.5f);
        for (int k : {0,1,2,3})for(const auto &xf:groups[k]) {
            if(k>=2)light.building(xf);
            else light.tree(xf,forest,forest.models.at(species[k]));
        }
        if (guia || hong_kong || shuto) {
            input.in.seekg(geometry);
            light.city(input);
        }
        const auto out=folder+"/"+key+"_sun_"+times[t]+".raw";
        if (shuto) render<88,2048>(out,light,path,length,true,true);
        else if (hong_kong) render<96,2048>(out,light,path,length,closed,true);
        else render<64,1024>(out,light,path,length,closed,guia);
    }
    std::cout << std::endl;
}
} // namespace

int main(int argc, char **argv) {
    if (argc < 3)
        return 1;
    try {
        std::string folder = argv[1];
        Canopy forest(folder + "/branches");
        for (int i = 2; i < argc; ++i)
            bake(folder, argv[i], forest);
    } catch (const std::exception &e) {
        std::cerr << e.what() << '\n';
        return 1;
    }
}
