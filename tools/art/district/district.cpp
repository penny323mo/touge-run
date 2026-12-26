// Architecture in unit lots. Faces are clockwise as seen from outside (Godot).
// The runtime uses the original measured lot transforms and instance colours.
// One mesh per profile, including the openings, soffits and secondary structure.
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
constexpr float PI = 3.14159265359f;
enum Finish {
    Shop, Render, Bays, Cream, Stone, Copper, Iron, Plaster, Glass, Curtain,
    Roof, Vent, Accent, Louver, Tile, Trim, Lantern
};
struct P {
    float x, y, z;
    P operator-(P b) const {return {x-b.x,y-b.y,z-b.z};}
    P cross(P b) const {return {y*b.z-z*b.y,z*b.x-x*b.z,x*b.y-y*b.x};}
    float length() const {return std::sqrt(x*x+y*y+z*z);}
    P unit() const {
        float l=length();
        if (!(l>1.e-8f)) throw std::runtime_error("Zero-area district face");
        return {x/l,y/l,z/l};
    }
};
struct Vertex {
    P xyz, normal;
    float u,v,material,shade;
};
static_assert(sizeof(Vertex)==40);
using Rim = std::vector<P>;

Rim plan(float x,float z,float radius=0,int steps=1) {
    if (radius<=0) return {{-x,0,-z},{x,0,-z},{x,0,z},{-x,0,z}};
    Rim out;
    for(int i=0;i<4;i++) {
        float cx=(i==0||i==3)? x-radius : -x+radius;
        float cz=(i<2)? z-radius : -z+radius;
        for(int j=0;j<=steps;j++) {
            float angle=(float(i)+float(j)/steps)*0.5f*PI;
            out.push_back({cx+std::cos(angle)*radius,0,cz+std::sin(angle)*radius});
        }
    }
    return out;
}

Rim loop(float x,float z,int sides) {
    Rim out;
    for(int j=0;j<sides;j++) {
        float a=2*PI*j/sides;
        out.push_back({x*std::cos(a),0,z*std::sin(a)});
    }
    return out;
}

Rim level(Rim r,float y,float dx=0,float dz=0,float rise=0) {
    for(auto &p:r) {
        p.y=y+rise*p.x;
        p.x+=dx;
        p.z+=dz;
    }
    return r;
}

class Form {
    std::vector<Vertex> data;
    std::vector<uint32_t> indices;
    static P turn(P p,int side) {
        for(int i=0;i<side;i++) p={-p.z,p.y,p.x};
        return p;
    }
    void triangle(P a,P b,P c,Finish type,float ao) {
        auto index=uint32_t(data.size());
        P n=(c-a).cross(b-a).unit();
        for(P v:{a,b,c}) data.push_back({v,n,v.x,v.z,float(type),ao});
        indices.insert(indices.end(),{index,index+1,index+2});
    }
public:
    void quad(P a,P b,P c,P d,Finish type,float ao,float u0=0,float u1=1,float v0=0,float v1=1) {
        auto index=uint32_t(data.size());
        P n=(d-a).cross(b-a).unit();
        data.insert(data.end(),{{a,n,u0,v0,float(type),ao},{b,n,u1,v0,float(type),ao},
                                 {c,n,u1,v1,float(type),ao},{d,n,u0,v1,float(type),ao}});
        indices.insert(indices.end(),{index,index+1,index+2,index,index+2,index+3});
    }
    // Connect two closed sections. The accumulated horizontal address wraps around
    // rounded corners so mullions on the arc do not jump between projection axes.
    void join(const Rim &a,const Rim &b,Finish type,float ao=1,float repeat=1,float v0=0,float v1=1) {
        if (a.size()!=b.size()) throw std::runtime_error("Mismatched sections");
        float u=0;
        for(size_t i=0;i<a.size();i++) {
            size_t j=(i+1)%a.size();
            float end=u+(a[j]-a[i]).length()*repeat;
            quad(a[i],a[j],b[j],b[i],type,ao,u,end,v0,v1);
            u=end;
        }
    }
    void lid(const Rim &r,Finish t=Roof,float ao=1,bool underneath=false) {
        for(size_t i=1;i+1<r.size();i++)
            triangle(r[0],r[underneath?i+1:i],r[underneath?i:i+1],t,ao);
    }
    void block(float x,float z,float w,float d,float low,float high,Finish type,float ao=1,int side=0) {
        auto a=level(plan(w*.5f,d*.5f),low,x,z);
        for(auto &v:a) v=turn(v,side);
        auto b=level(a,high);
        join(a,b,type,ao);
        lid(b,type,ao);
        if(low>0)lid(a,type,ao*.59f,true);
    }
    void shelf(const Rim &r,float low,float high,Finish type,float ao=1) {
        auto lo=level(r,low),hi=level(r,high);
        join(lo,hi,type,ao);
        lid(hi,type,ao);
        lid(lo,type,ao*.50f,true);
    }
    void base() {
        // Front of the lower floor stays flush with the surveyed shop anchor.
        // At runtime y=.30 is remapped to the same lintel height on every block.
        Rim r=plan(.5f,.5f);
        join(level(r,0),level(r,.30f),Shop,.72f,4);
        lid(level(r,.30f),Stone,.62f);
    }
    void blade(float x,float z,float half,float low,float high,Finish type,int side) {
        block(x,z,half*2,.019f,low,high,type,1,side);
    }
    void arch(float middle,float half,int side) {
        // Real openings with a front, inner reveal and piers. Looking upwards
        // from the street exposes the soffit and the recessed bay behind it.
        constexpr int count=8;
        constexpr float spring=.697f, crown=.91f, front=-.497f, back=-.456f;
        auto world=[&](float x,float y,float z){return turn({x,y,z},side);};
        for(int j=0;j<count;j++) {
            float a=PI*j/count,b=PI*(j+1)/count;
            float xa=middle-half*std::cos(a),xb=middle-half*std::cos(b);
            float ya=spring+.132f*std::sin(a),yb=spring+.132f*std::sin(b);
            quad(world(xa,ya,front),world(xb,yb,front),world(xb,crown,front),world(xa,crown,front),Cream,1);
            quad(world(xa,ya,back),world(xb,yb,back),world(xb,yb,front),world(xa,ya,front),Stone,.54f);
        }
    }
    // In metres for comparing fittings with a sign and the walking surface.
    // The runtime uses the same uniform 5.2 m scale on all three axes.
    void shop(std::ostream &out,const std::string &name) {
        for(auto &v:data) v.xyz={v.xyz.x/5.2f,v.xyz.y/5.2f,(v.xyz.z-.70f)/5.2f};
        save(out,name);
    }
    void save(std::ostream &out,const std::string &name) {
        for(auto &v:data) {
            v.xyz.y-=.5f;
            if (std::max({std::abs(v.xyz.x),std::abs(v.xyz.z),std::abs(v.xyz.y)})>.5001f)
                throw std::runtime_error("Outside lot "+name);
        }
        uint32_t sizes[]={uint32_t(name.size()),uint32_t(data.size()),uint32_t(indices.size())};
        out.write(reinterpret_cast<char*>(sizes),sizeof(sizes));
        out.write(name.data(),sizes[0]);
        out.write(reinterpret_cast<char*>(data.data()),data.size()*sizeof(Vertex));
        out.write(reinterpret_cast<char*>(indices.data()),indices.size()*sizeof(uint32_t));
        std::cout<<name<<" "<<data.size()<<" vertices "<<indices.size()/3<<" triangles\n";
        data.clear();
        indices.clear();
    }
};

void streets(Form &m,std::ostream &out) {
    // A Portuguese-style open loggia over a deep gallery. Behind each arch
    // a real setback leaves almost two metres between the pier and the glass.
    m.base();
    auto r=plan(.391f,.391f,.035f);
    m.join(level(r,.30f),level(r,.955f),Bays,.70f,5.1f,0,2);
    m.shelf(plan(.5f,.5f),.552f,.582f,Cream);
    for(int side=0;side<4;side++) {
        for(int bay=-1;bay<=1;bay++)m.arch(.30f*bay,.13f,side);
        for(float x:{-.45f,-.15f,.15f,.45f}) {
            m.block(x,-.476f,.04f,.042f,.30f,.907f,Cream,.93f,side);
            m.block(x,-.475f,.056f,.050f,.676f,.698f,Plaster,1,side);
        }
        for(int i=-1;i<=1;i++)m.blade(i*.30f,-.479f,.129f,.575f,.623f,Stone,side);
    }
    m.shelf(plan(.493f,.493f,.024f),.899f,.927f,Cream);
    m.join(level(plan(.489f,.489f,.02f),.927f),level(plan(.37f,.37f,.02f),.995f),Tile);
    m.lid(level(plan(.37f,.37f,.02f),.995f));
    m.save(out,"street_arcade");

    // Cantilevered verandahs. Floors and rails are separated by open air.
    m.base();
    r=plan(.411f,.411f,.039f);
    m.join(level(r,.30f),level(r,.995f),Bays,.82f,5,0,3);
    m.lid(level(r,.995f));
    for(int i=0;i<3;i++) {
        float h=.305f+i*.22f;
        m.shelf(plan(.496f,.496f,.034f),h,h+.017f,Plaster);
        m.join(level(plan(.487f,.487f,.027f),h+.017f),
               level(plan(.487f,.487f,.027f),h+.065f),Louver,.93f,6);
        m.join(level(plan(.49f,.49f,.03f),h+.076f),level(plan(.49f,.49f,.03f),h+.084f),Iron);
    }
    for(int side=0;side<4;side++) {
        for(float x:{-.429f,-.153f,.153f,.429f})m.blade(x,-.471f,.009f,.30f,.965f,Plaster,side);
        m.blade(.32f,-.421f,.009f,.30f,.951f,Copper,side);
    }
    m.shelf(plan(.50f,.50f,.038f),.947f,.97f,Cream);
    m.save(out,"street_verandah");

    // Rounded streamlined corners with continuous ribbon windows, a shaded
    // recess and paired cap mouldings. Every ledge projects into the street view.
    m.base();
    r=plan(.432f,.432f,.178f,3);
    m.join(level(r,.3f),level(r,.953f),Glass,.94f,6.5f,0,3);
    for(int i=0;i<4;i++){
        float y=.304f+.208f*i;
        m.shelf(plan(.497f,.497f,.18f,3),y,y+.032f,Cream);
    }
    for(int side=0;side<4;side++) {
        m.block(-.18f,-.434f,.08f,.11f,.32f,.968f,Accent,1,side);
        m.blade(-.119f,-.435f,.008f,.32f,.975f,Plaster,side);
    }
    m.shelf(plan(.445f,.445f,.16f,2),.958f,.979f,Stone);
    m.block(0,0,.65f,.65f,.977f,1,Roof);
    m.save(out,"street_streamline");

    // A brick mill converted into apartments. Recessed curtain walls,
    // projecting oriels, limestone lintels and a stepped parapet.
    m.base();
    r=plan(.427f,.427f);
    m.join(level(r,.30f),level(r,.958f),Render,.83f,5.85f,0,3);
    m.lid(level(r,.958f));
    for(int side=0;side<4;side++){
        for(float x:{-.235f,.235f}){
            auto bay=level(plan(.104f,.052f,.022f),.365f,x,-.44f);
            for(auto &v:bay)for(int i=0;i<side;i++)v={-v.z,v.y,v.x};
            m.join(bay,level(bay,.904f),Glass,.96f,10,0,3);
            m.lid(bay,Stone,.55f,true);
            m.lid(level(bay,.904f),Copper);
            for(float y:{.344f,.514f,.704f,.899f})
                m.block(x,-.46f,.222f,.079f,y,y+.022f,Cream,.96f,side);
        }
        m.block(0,-.418f,.208f,.043f,.942f,1,Stone,1,side);
    }
    m.shelf(plan(.471f,.471f,.025f),.931f,.956f,Plaster);
    m.block(0,0,.60f,.60f,.958f,1,Roof);
    m.save(out,"street_oriel");
}

void towers(Form &m,std::ostream &out) {
    auto r=loop(.48f,.46f,16);
    m.join(level(r,0),level(r,.844f),Curtain);
    m.join(level(r,.844f),level(loop(.409f,.38f,16),.871f),Trim);
    auto c=loop(.409f,.38f,16);
    m.join(level(c,.871f),level(c,.982f),Glass,1,7,0,4);
    m.join(level(c,.982f),level(c,1),Lantern);
    m.lid(level(c,1));
    for(float y:{.30f,.61f,.828f})m.shelf(loop(.491f,.47f,16),y,y+.007f,Trim);
    m.save(out,"tower_round");

    // A sequence of displaced steps. The flat centre receives the rooftop module.
    auto step=plan(.5f,.45f,.08f);
    m.join(level(step,0),level(step,.59f),Curtain);
    m.lid(level(step,.59f));
    m.join(level(plan(.43f,.41f,.065f),.586f,-.04f),level(plan(.43f,.41f,.065f),.812f,-.04f),Curtain);
    m.lid(level(plan(.43f,.41f,.065f),.812f,-.04f));
    m.join(level(plan(.35f,.35f,.06f),.81f,-.066f),level(plan(.35f,.35f,.06f),1,-.066f),Curtain);
    m.lid(level(plan(.35f,.35f,.06f),1,-.066f));
    for(int side:{0,2}){
        for(float x:{-.22f,0.f,.22f})m.blade(x,-.461f,.015f,0,.605f,Stone,side);
        m.blade(0,-.36f,.109f,.805f,1,Trim,side);
    }
    m.save(out,"tower_step");

    // Two separate wings around a recessed core, with an inclined crown.
    m.block(0,0,.52f,.58f,0,1,Curtain);
    for(int sign:{-1,1}){
        float centre=.337f*sign;
        auto wing=plan(.155f,.496f,.084f,2);
        auto cap=level(wing,sign>0?.948f:.782f,centre,0,.28f);
        m.join(level(wing,0,centre),cap,Curtain);
        m.lid(cap,Trim);
        m.block(centre,-.483f,.077f,.033f,0,sign>0?.976f:.80f,Cream);
    }
    m.save(out,"tower_split");

    auto front=plan(.473f,.472f,.139f);
    auto upper=level(plan(.34f,.34f,.054f),.94f);
    m.join(level(front,0),upper,Curtain);
    m.join(upper,level(plan(.301f,.301f,.04f),1),Louver,1,6);
    m.lid(level(plan(.301f,.301f,.04f),1));
    for(int i=0;i<4;i++)m.block(.065f,-.418f,.09f,.16f,0,.71f,Accent,1,i);
    m.save(out,"tower_spire");

    // Screened compressor room, vent bank and header tank.
    m.block(0,0,.98f,.976f,0,.18f,Stone);
    m.block(-.13f,-.081f,.646f,.731f,.16f,.813f,Vent);
    m.block(-.13f,-.081f,.682f,.776f,.798f,.858f,Trim);
    m.block(.327f,.049f,.232f,.65f,.17f,.469f,Louver);
    r=loop(.119f,.093f,8);
    m.join(level(r,.45f,.326f,.18f),level(r,.971f,.326f,.18f),Copper);
    m.lid(level(r,.971f,.326f,.18f),Iron);
    m.save(out,"plant_room");
}
} // namespace

#include "shops.h"
#include "harbour.h"

int main(int argc,char **argv) try {
    if (argc!=3) throw std::runtime_error("Expected city and distant skyline output paths");
    std::ofstream stream(argv[1],std::ios::binary);
    stream.exceptions(std::ios::badbit|std::ios::failbit);
    Form form;
    streets(form,stream);
    towers(form,stream);
    shops(form,stream);
    stream.close();
    stream.open(argv[2],std::ios::binary);
    harbour(form,stream);
    stream.close();
    return 0;
} catch(const std::exception &err) {
    std::cerr<<err.what()<<"\n"; return 1;
}
