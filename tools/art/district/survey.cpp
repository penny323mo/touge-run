// Offline district planning for the three city stages. Work in the XZ ground
// plane. A survey basis may be sheared, so never reduce a lot to an axis-aligned
// box when checking clearance or projecting a shadow.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>

namespace {
constexpr float pitch = .625f;       // metres per ground texel
constexpr float extent = 106.f;      // margin for grazing reflections
using Byte = std::uint8_t;
using Pixel = std::array<Byte,4>;
struct P {
    float x, z;
    P operator+(P b) const { return {x+b.x,z+b.z}; }
    P operator-(P b) const { return {x-b.x,z-b.z}; }
    P operator*(float a) const { return {a*x,a*z}; }
    P perp() const { return {-z,x}; }
    float dot(P b) const { return x*b.x+z*b.z; }
    float length() const { return std::sqrt(dot(*this)); }
    P unit() const { return *this*(1.f/std::max(length(),1e-6f)); }
};
struct Vec {
    float x,y,z;
    P flat() const { return {x,z}; }
};
struct Transform { Vec x,y,z,p; };
using Colour = std::array<float,4>;
struct Row { Vec p,r; };
struct Door { P sill,along,out; float kind; };
static_assert(sizeof(Door)==28);
using Spill=std::array<Byte,3>;
static_assert(sizeof(Transform)==48 && sizeof(Colour)==16 && sizeof(Row)==24);
struct SunRay { P p,shift; };
struct Lot {
    Transform t;
    Colour tint;
    float radius(P n) const {
        return .5f*(std::abs(n.dot(t.x.flat()))+std::abs(n.dot(t.z.flat())));
    }
    float top() const { return t.p.y+.5f*t.y.y; }
    float base() const { return t.p.y-.5f*t.y.y; }
    bool interrupts(SunRay ray,float margin=0) const {
        // Intersect a rising ray with an extruded parallelogram. The test
        // also covers the landscape's rotated and non-orthogonal lots.
        float bottom=std::max(0.f,base()),ceiling=top();
        for(auto v:{t.x,t.z}) {
            P axis=v.flat().perp().unit();
            float o=axis.dot(ray.p-t.p.flat()),d=axis.dot(ray.shift);
            float w=radius(axis)+margin;
            if(std::abs(d)<.00001f) {
                if(std::abs(o)>w) return false;
                continue;
            }
            float a=(-w-o)/d,b=(w-o)/d;
            bottom=std::max(bottom,std::min(a,b));
            ceiling=std::min(ceiling,std::max(a,b));
            if(bottom>ceiling) return false;
        }
        return true;
    }
    bool overlaps(const Lot &b) const {
        auto d=b.t.p.flat()-t.p.flat();
        if(std::abs(d.x)>90.f || std::abs(d.z)>90.f) return false;
        for(auto v : {t.x,t.z,b.t.x,b.t.z}) {
            P n=v.flat().perp().unit();
            if(std::abs(n.dot(d))>radius(n)+b.radius(n)+1.1f) return false;
        }
        return true;
    }
    bool clear(const std::vector<Row> &route) const {
        // Only generated lots have an orthonormal orientation. Leave one
        // extra metre for the middle of each 2 m centreline segment.
        const auto x=t.x.flat().unit(), z=t.z.flat().unit();
        const float a=t.x.flat().length()*.5f,b=t.z.flat().length()*.5f;
        for(auto r:route) {
            P v=r.p.flat()-t.p.flat();
            if(std::abs(v.x)>40.f || std::abs(v.z)>40.f) continue;
            const float dx=std::max(0.f,std::abs(v.dot(x))-a);
            const float dz=std::max(0.f,std::abs(v.dot(z))-b);
            if(dx*dx+dz*dz<11.1f*11.1f) return false;
        }
        return true;
    }
};

struct Random {
    std::uint32_t state=0x67f3221b;
    float operator()() {
        state=state*1664525u+1013904223u;
        return float(state>>8)/16777216.f;
    }
};
struct Site {
    std::array<Vec,3> sun;
    std::vector<Row> route;
    std::vector<Lot> lots;
    std::vector<Transform> trees;
    std::vector<Door> shops;
    float tree_top;
    size_t initial;
    explicit Site(const std::string &stem) {
        std::ifstream f(stem+".site",std::ios::binary);
        f.exceptions(std::ios::badbit|std::ios::failbit);
        auto read=[&](auto &value) { f.read(reinterpret_cast<char*>(&value),sizeof value); };
        auto count=[&]() {
            uint32_t n;
            read(n);
            if(n==0 || n>25000) throw std::runtime_error("survey extent");
            return n;
        };
        read(sun);
        route.resize(count());
        for(auto &r:route) read(r);
        initial=count();
        lots.resize(initial);
        for(auto &lot:lots) read(lot.t);
        for(auto &lot:lots) read(lot.tint);
        trees.resize(count());
        read(tree_top);
        for(auto &t:trees) read(t);
        shops.resize(count());
        for(auto &d:shops) {
            read(d);
            if(!(d.along.length()>.71f && d.along.length()<1.01f &&
                 std::abs(d.out.length()-1.f)<.001f && std::abs(d.out.dot(d.along))<.001f &&
                 d.kind>=0 && d.kind<=3 && std::floor(d.kind)==d.kind))
                throw std::runtime_error("invalid door survey: width "+std::to_string(d.along.length())+
                    " direction "+std::to_string(d.out.length())+" fit "+std::to_string(d.kind));
        }
        std::cout << shops.size() << " fitted lights\n";
    }

    void plan() {
        // Complete interrupted frontages first. Deep blocks enclose cross
        // streets. Deliberate gaps retain sight lines to the distant high-rise
        // ring. A consistent setback follows each side of the street.
        Random rnd;
        std::vector<SunRay> shafts;
        for(auto light:sun) {
            auto start=shafts.size();
            for(size_t j=0;j<route.size();j+=6) {
                const Row &at=route[j];
                for(float offset:{-7.5f,0.f,7.5f}) {
                    SunRay ray{at.p.flat()+at.r.flat()*offset,light.flat()*(1.f/light.y)};
                    if(std::none_of(lots.begin(),lots.end(),[&](const Lot &b){return b.interrupts(ray);}))
                        shafts.push_back(ray);
                }
            }
            std::cout << " protected light paths " << shafts.size()-start;
        }
        std::cout << std::endl;
        for(int row=0;row<3;row++) for(int sign:{-1,1}) {
            for(size_t j=4;j+3<route.size();j+=row==0?3:6) {
                if(rnd()<(row==0?.04f:.215f)) continue;
                const auto &at=route[j];
                const P across=at.r.flat().unit(), along=across.perp();
                float depth=(row==0?9.f:15.f)+rnd()*(row==0?6.f:9.f);
                float w=(row==0?9.f:17.f)+rnd()*(row==0?11.f:14.f);
                float setback=row==0?11.4f+rnd()*5.f:(row==1?34.f:60.f)+rnd()*9.f;
                float h=row==0?10.5f+3.f*std::floor(rnd()*4.f):
                        (row==1?22.f:32.f)+3.25f*std::floor(rnd()*(row==1?5.f:14.f));
                P c=at.p.flat()+across*(sign*(setback+depth*.5f));
                P x=across*depth,z=along*w;
                Lot b{{{x.x,0,x.z},{0,h,0},{z.x,0,z.z},{c.x,h*.5f-.6f,c.z}},
                      {rnd(),rnd(),rnd(),1.f}};
                if(!b.clear(route)) continue;
                if(std::any_of(lots.begin(),lots.end(),[&](const Lot&a){return b.overlaps(a);})) continue;
                // Keep the original light corridors. Step the cornice down
                // if needed and preserve a courtyard where even a low
                // building would put a lit part of the racing line in shade.
                auto occludes=[&](){
                    return std::any_of(shafts.begin(),shafts.end(),[&](SunRay ray){return b.interrupts(ray,1.3f);});
                };
                if(occludes()) {
                    b.t.y.y=9.2f;
                    b.t.p.y=4.f;
                    if(occludes()) continue;
                }
                lots.push_back(b);
            }
        }
        size_t added=lots.size()-initial;
        if(added<40 || added>1100) throw std::runtime_error("parcel count");
    }
};

float sat(float x) { return std::clamp(x,0.f,1.f); }
Byte norm(float x) { return Byte(std::round(255.f*sat(x))); }
Byte quant(float x) { return Byte(std::round(15.f*sat(x))*17); }
struct Atlas {
    P origin;
    int width,height;
    std::vector<Pixel> ground,roof;
    std::vector<Spill> spill;
    explicit Atlas(const Site &site) {
        auto lo=site.route[0].p.flat(),hi=lo;
        for(const auto &v:site.route) {
            lo={std::min(lo.x,v.p.x),std::min(lo.z,v.p.z)};
            hi={std::max(hi.x,v.p.x),std::max(hi.z,v.p.z)};
        }
        origin=lo-P{extent,extent};
        auto dimension=[](float m){return 8*int(std::ceil((2*extent+m)/(pitch*8)));};
        width=dimension(hi.x-lo.x);
        height=dimension(hi.z-lo.z);
        ground.resize(width*height);
        roof.resize(width*height/4,{0,0,255,0});
        spill.resize(roof.size());
    }

    // Iterate only the covered area, including a soft penumbra.
    template<class F> void pixels(P a,P b,P radii,int scale,F fn) {
        const float step=pitch*scale;
        auto first=[&](float x){return std::max(0,int(std::floor(x/step)));};
        auto last=[&](float x,int lim){return std::min(lim/scale,int(std::ceil(x/step)));};
        P lo=P{std::min(a.x,b.x),std::min(a.z,b.z)}-radii-origin;
        P hi=P{std::max(a.x,b.x),std::max(a.z,b.z)}+radii-origin;
        int x0=first(lo.x),x1=last(hi.x,width),z0=first(lo.z),z1=last(hi.z,height);
        for(int z=z0;z<z1;z++) for(int x=x0;x<x1;x++) {
            P p=origin+P{x+.5f,z+.5f}*step;
            fn(z*(width/scale)+x,p);
        }
    }

    void block(const Lot &b,const std::array<Vec,3>& lights) {
        auto p=b.t.p.flat();
        P n=b.t.x.flat().perp().unit(),m=b.t.z.flat().perp().unit();
        const float a=b.radius(n),c=b.radius(m);
        P bounds{b.radius({1,0})+4.8f,b.radius({0,1})+4.8f};
        auto dist=[&](P q) {
            P d=q-p;
            return std::max(std::abs(d.dot(n))-a,std::abs(d.dot(m))-c);
        };
        pixels(p,p,bounds,2,[&](int i,P q){
            auto &tex=roof[i];
            if(dist(q)<=0 && b.top()>tex[0]*(200.f/255.f)) {
                tex[0]=norm(b.top()/200.f);
                tex[1]=norm(.03f+.95f*b.tint[1]);
            }
        });
        if(b.base()<1) {
            pixels(p,p,bounds,1,[&](int i,P q){
                float d=dist(q);
                // Arcades have a covered strip before the wall. Dark contact
                // at the base diffuses into cool occlusion on the pavement.
                Byte ao=quant(.59f*sat(1.f-d*.86f)+.41f*sat(1.f-d*.226f));
                ground[i][0]=std::max(ground[i][0],ao);
            });
        }
        for(int j=0;j<3;j++) {
            const auto sun=lights[j];
            const P cast=sun.flat()*(-1.f/sun.y);
            P u=p+cast*std::max(0.f,b.base()),v=p+cast*b.top();
            P middle=(u+v)*.5f,shift=(v-u)*.5f;
            P k=cast.perp().unit();
            // The swept shadow is a convex hexagon. Its separating axes
            // are the two wall normals and the normal of the sweep.
            auto an=a+std::abs(shift.dot(n)),am=c+std::abs(shift.dot(m)),ak=b.radius(k);
            pixels(u,v,bounds,1,[&](int i,P q){
                auto &px=ground[i][j+1];
                if(px==255) return;
                P d=q-middle;
                float sep=std::max({std::abs(d.dot(n))-an,std::abs(d.dot(m))-am,std::abs(d.dot(k))-ak});
                px=std::max(px,quant(.5f-sep*.84f));
            });
        }
    }

    void tree(const Transform&t, float top,const std::array<Vec,3>& lights) {
        P p=t.p.flat();
        float h=top*t.y.y, radius=std::clamp(.37f*h,1.55f,4.1f);
        pixels(p,p,{radius,radius},2,[&](int i,P q){
            roof[i][3]=std::max(roof[i][3],quant(1.6f-(q-p).length()*1.5f/radius));
        });
        pixels(p,p,{4,4},1,[&](int i,P q){
            float d=(q-p).length();
            auto &px=ground[i][0];
            px=std::max(px,quant(.66f*sat(1.28f-d*.98f)+.32f*sat(1.f-d*.27f)));
        });
        for(int j=0;j<3;j++) {
            const auto sun=lights[j];
            P delta=sun.flat()*(-h/sun.y);
            P along=delta.unit(),across=along.perp();
            P centre=p+delta*.69f;
            const float reach=radius+.19f*delta.length();
            pixels(p,p+delta,{radius,radius},1,[&](int i,P q){
                P d=q-centre;
                float x=d.dot(across)/radius,y=d.dot(along)/reach;
                float holes=.12f*std::sin(q.x*3.1f)*std::sin(q.z*2.f);
                Byte blob=quant(.72f*sat((.91f+holes-x*x-y*y)*3.f));
                auto &px=ground[i][j+1];
                px=std::max(px,blob);
            });
        }
    }

    // Integrate light over each display opening. The normal points at the
    // kerb. Local X follows the actual fitted width, including on tight bends.
    void shop(const Door &d) {
        const float inverse=1.f/d.along.dot(d.along);
        const int type=int(d.kind);
        constexpr float tint[][3]={{1.f,.50f,.19f},{1.f,.76f,.47f},{.42f,.77f,1.f},{1.f,.69f,.39f}};
        pixels(d.sill,d.sill+d.out*3.6f,{4.7f,4.7f},2,[&](int i,P q){
            if(roof[i][2]<43) return; // no pavement inside the carriageway
            const P v=q-d.sill;
            const float z=v.dot(d.out);
            if(z<-.42f || z>6.5f) return;
            const float x=v.dot(d.along)*inverse;
            const auto radiance=[&](float u,float width,float height,float offset){
                float dx=std::max(0.f,std::abs(x-u)-width);
                float r=(dx*dx*1.64f+(z-offset)*(z-offset))/(height*height);
                return 1.f/((1.f+r)*(1.f+r));
            };
            float light=0;
            if(type==0) {
                // Two lanterns beside a short counter, matching shops.h.
                light=.47f*radiance(0,1.72f,1.55f,.20f);
                for(float pos:{-2.05f,2.05f}) light+=.66f*radiance(pos,.15f,2.12f,.86f);
            } else {
                float opening=type==1 ? -.63f : .63f;
                light=.82f*radiance(opening,1.46f,type==2?1.65f:2.15f,.45f);
                light+=.52f*radiance(type==1?1.63f:-1.63f,.52f,1.62f,.23f);
            }
            light*=sat((z+.42f)*1.54f)*sat((6.5f-z)*.75f);
            for(int j=0;j<3;j++)
                spill[i][j]=norm(spill[i][j]/255.f+light*tint[type][j]);
        });
    }

    void draw(const Site&s) {
        for(auto &b:s.lots) block(b,s.sun);
        for(const auto &t:s.trees) tree(t,s.tree_top,s.sun);
        for(size_t i=1;i<s.route.size();i++) {
            const P a=s.route[i-1].p.flat(),b=s.route[i].p.flat(),ab=b-a;
            float inverse=1.f/std::max(ab.dot(ab),.0001f);
            pixels(a,b,{32,32},2,[&](int idx,P q) {
                P offset=q-a;
                float f=sat(offset.dot(ab)*inverse);
                float d=(offset-ab*f).length();
                roof[idx][2]=std::min(roof[idx][2],norm(d/32.f));
            });
        }
        for(const auto &d:s.shops) shop(d);
    }

    void write(const Site &site,const std::string &stem) const {
        std::ofstream f(stem+".atlas",std::ios::binary);
        f.exceptions(std::ios::badbit|std::ios::failbit);
        auto put=[&](const auto&v) { f.write(reinterpret_cast<const char*>(&v),sizeof v); };
        put(origin);
        put(1.f/(pitch*width));
        put(1.f/(pitch*height));
        put(uint32_t(width));
        put(uint32_t(height));
        put(uint32_t(site.lots.size()-site.initial));
        for(size_t i=site.initial;i<site.lots.size();i++) put(site.lots[i].t);
        for(size_t i=site.initial;i<site.lots.size();i++) put(site.lots[i].tint);
        for(const auto &img:{&ground,&roof})
            f.write(reinterpret_cast<const char*>(img->data()),img->size()*sizeof(Pixel));
        f.write(reinterpret_cast<const char*>(spill.data()),spill.size()*sizeof(Spill));
    }
};
} // namespace

int main(int argc,char **argv) {
    try {
        if(argc!=2) throw std::runtime_error("expected survey stem");
        Site site(argv[1]);
        site.plan();
        Atlas atlas(site);
        atlas.draw(site);
        atlas.write(site,argv[1]);
        return 0;
    } catch(const std::exception &e) {
        std::cerr << "Survey failed " << e.what() << "\n";
        return 1;
    }
}
