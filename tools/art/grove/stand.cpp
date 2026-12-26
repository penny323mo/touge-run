// XZ radii and Y are fractions of the survey's tree height. Reuse the
// actual branch surfaces when projecting shadows onto the road.
#include "branches.h"
#include <iostream>
namespace forest {
constexpr float PI=3.14159265359f;
struct Point {
    float x,y,z;
    Point operator+(Point b)const{return {x+b.x,y+b.y,z+b.z};}
    Point operator-(Point b)const{return {x-b.x,y-b.y,z-b.z};}
    Point operator*(float k)const{return {x*k,y*k,z*k};}
    float dot(Point b)const{return x*b.x+y*b.y+z*b.z;}
    Point unit()const {
        if(dot(*this)<.00000001f)throw std::runtime_error("zero length limb");
        return *this*(1.f/std::sqrt(dot(*this)));
    }
    Point cross(Point b)const{return {y*b.z-z*b.y,z*b.x-x*b.z,x*b.y-y*b.x};}
};
constexpr Point Up={0,1,0};
Point at(float y){return {0,y,0};}
Point radial(float a){return {std::cos(a),0,std::sin(a)};}
struct Vertex {Point p,n;float u,v,kind,ao;};
static_assert(sizeof(Vertex)==40);
struct Form {
    std::vector<Vertex> vertices;
    std::vector<uint32_t> index;
    Seed rng;
    explicit Form(uint32_t seed):rng(seed) {}
    float pick(float a,float b){return rng.between(a,b);}
    void link(uint32_t i,uint32_t step) {
        uint32_t j=i+step;
        index.insert(index.end(),{i,j,i+1,i+1,j,j+1});
    }
    void stick(Point from,Point to,float base,float tip,int sides,float dark) {
        auto axis=(to-from).unit();
        auto u=axis.cross({0,0,1}).unit(),v=u.cross(axis);
        auto start=uint32_t(vertices.size());
        for(int ring=0;ring<2;ring++)for(int i=0;i<=sides;i++){
            float phase=float(i)/sides;
            float a=phase*2*PI;
            Point n=u*std::cos(a)+v*std::sin(a);
            Point p=ring ? to+n*tip : from+n*base;
            vertices.push_back({p,n,(773.f+phase*244.f)/Width,.98f-.92f*ring,0,dark+.09f*ring});
            if(!ring && i<sides)link(start+i,sides+1);
        }
    }
    void fan(Point from,Point mid,Point tip,Point across,float width,float tilt,float light,bool needles) {
        auto start=uint32_t(vertices.size());
        auto side=(across+Up*tilt).unit();
        for(int row=0;row<3;row++){
            Point point=row==0?from:(row==1?mid:tip);
            float spread=(row==0?.47f:(row==1?1.f:.778f))*width*.5f;
            for(int sign:{-1,1}) {
                float x=(needles?0:Tile)+(sign<0?2.f:Tile-2.f);
                float y=(Height-2.f)-row*(Height-4.f)*.5f;
                Point p=point+side*(spread*sign);
                p.y=std::max(.111f,p.y);
                Point outward={p.x,needles?.158f:(.162f+p.y-.58f),p.z};
                Point n=(outward.unit()+side*(sign*.22f)+Up*(row*.068f)).unit();
                vertices.push_back({p,n,x/Width,y/Height,needles?2.f:1.f,
                    light*(.59f+row*.216f+sign*.031f)});
            }
            if(row<2)link(start+uint32_t(row*2),2);
        }
    }
    // The lower spray falls away on the *outside* of its support. In a
    // chase camera the silhouette remains full even when the upper tier
    // is edge-on. Reuse the tip of the bough, aimed towards the ground.
    void skirt(Point top,Point end,Point side,Point outward,float width,float light) {
        auto start=uint32_t(vertices.size());
        for(int i=0;i<2;i++)for(int j:{-1,1}) {
            Point p=(i?end:top)+side*(j*width*(i?.302f:.468f));
            p.y=std::max(.117f,p.y);
            Point n=(outward+side*(.51f*j)+at(i?.09f:.64f)).unit();
            vertices.push_back({p,n,(j<0?2.f:Tile-2.f)/Width,i?.006f:.804f,2.f,light*(i?.78f:.95f)});
        }
        link(start,2);
    }
    void conifer(bool fir) {
        float lean=pick(-.024f,.016f);
        auto core=[&](float h){return Point{lean*h*h,h,.021f*std::sin(4.3f*h)};};
        float girth=fir?.021f:.017f;
        stick(core(-.025f),core(.057f),girth*1.58f,girth,7,.59f);
        stick(core(.057f),core(.33f),girth,girth*.72f,7,.74f);
        stick(core(.33f),core(.67f),girth*.72f,girth*.39f,6,.56f);
        stick(core(.67f),core(.946f),girth*.39f,.0021f,5,.75f);
        int layers=fir?9:8;
        float start=fir?.302f:.319f;
        for(int tier=0;tier<layers;tier++) {
            float f=float(tier)/float(layers-1);
            float h=start+(.927f-start)*f;
            float length=(fir?.301f:.258f)*(1.f-.687f*f);
            int count=tier>=layers-2?4:6;
            for(int j=0;j<count;j++) {
                float a=2*PI*(j+pick(-.18f,.18f))/count+2.4f*tier;
                Point out=radial(a),side=radial(a+PI*.5f);
                float r=length*pick(.79f,1.13f);
                float fall=pick(.22f,.39f)*r;
                Point from=core(h+pick(-.019f,.018f));
                Point bend=from+out*(r*.55f)+at(.008f-fall*.29f);
                Point tip=from+out*r+at(.009f-fall)+side*pick(-.027f,.027f);
                if(j%3==0 && tier<4)stick(from,bend,.006f,.0024f,3,.64f);
                float tilt=pick(-.59f,.61f);
                fan(from,bend,tip,side,r*pick(.965f,1.29f),tilt,.85f+f*.18f,true);
                auto top=bend+at(pick(-.025f,.022f));
                auto end=tip-out*(r*.083f)+at(-pick(.045f,.096f));
                end.y=std::max(.112f,end.y);
                skirt(top,end,(side+Up*(tilt*.62f)).unit(),out,r*1.31f,.783f+.217f*f);
            }
        }
        for(int i=0;i<4;i++) {
            auto dir=radial(i*1.57f);
            fan(core(.762f),core(.912f)+dir*.055f,core(.998f)+dir*.018f,radial(i*1.57f+PI*.5f),.14f,.19f,.78f,true);
        }
    }

    void crown(bool small) {
        float w=small?.0285f:.021f;
        auto a=radial(pick(0,6.28f));
        auto b=at(.222f)+a*.023f,c=at(.424f)+a*.011f;
        auto d=at(.682f)+a*.062f;
        stick(at(-.028f),at(.073f),w*1.69f,w,7,.67f);
        stick(at(.073f),b,w,w*.852f,7,.74f);
        stick(b,c,w*.852f,w*.68f,7,.72f);
        stick(c,d,w*.68f,w*.3f,5,.79f);
        int limbs=small?5:6;
        for(int i=0;i<=limbs;i++) {
            bool middle=i==limbs;
            float turn=i*2.399963f+.169f;
            Point dir=radial(turn);
            Point from= i%2==0?c:b;
            float height=pick(.544f,.795f)+(small?.029f:0);
            float reach=pick(.212f,.341f)*(small?.81f:1.f);
            auto bend=dir*(reach*.51f)+at(.446f+pick(-.064f,.052f));
            auto centre=dir*reach+at(height);
            if(middle) {
                centre=d+at(.083f);
                stick(d,centre,.007f,.002f,4,.71f);
            } else {
                Point joint=(from+bend)*.5f+radial(turn+1.575f)*pick(-.059f,.061f);
                joint.y-=.026f;
                stick(from,joint,w*.63f,w*.483f,4,.65f);
                stick(joint,bend,w*.483f,w*.355f,3,.75f);
                stick(bend,centre,w*.355f,.0034f,3,.71f);
                stick(bend,centre+radial(turn+1.1f)*.095f-at(.028f),w*.267f,.0016f,3,.71f);
            }
            for(int j=0;j<7;j++) {
                float angle=turn+(float(j)*.8976f)+pick(-.2f,.2f);
                Point out=radial(angle),side=radial(angle+PI*.5f);
                float radius=(small?.186f:.239f)*pick(.75f,1.29f);
                float rise=middle?pick(.106f,.26f):pick(-.12f,.109f);
                if(j==1||j==4)rise=middle?rise*.66f:-.144f;
                auto tip=centre+out*radius+at(rise);
                if(!middle && j==2)tip=tip+at(.112f);
                auto base=centre-out*.081f-at(.026f);
                auto shoulder=(base+tip)*.5f+at(pick(.016f,.12f));
                fan(base,shoulder,tip,side,(small?.293f:.353f)*pick(.84f,1.31f),
                    pick(-.90f,.89f),pick(.88f,1.26f),false);
            }
        }
    }
    void write(std::ostream&out) {
        uint32_t nv=uint32_t(vertices.size()),ni=uint32_t(index.size());
        if(ni>1260)throw std::runtime_error("tree exceeds 420 faces");
        out.write(reinterpret_cast<char*>(&nv),4);
        out.write(reinterpret_cast<char*>(&ni),4);
        out.write(reinterpret_cast<const char*>(vertices.data()),nv*sizeof(Vertex));
        out.write(reinterpret_cast<const char*>(index.data()),ni*sizeof(uint32_t));
        std::cout<<nv<<" vertices "<<ni/3<<" triangles\n";
    }
};
}
#include "clearance.h"
int main(int argc,char **argv)try{
    if(argc!=2)throw std::runtime_error("one stage path required");
    std::string folder=argv[1];
    std::ofstream out(folder+"/stand",std::ios::binary);
    out.exceptions(std::ios::badbit|std::ios::failbit);
    forest::atlas(folder,out);
    std::vector<forest::Form> forms;
    for(int kind=0;kind<4;kind++) {
        forest::Form form(1199u+941u*kind);
        if(kind<2)form.crown(kind==1);
        else form.conifer(kind==3);
        form.write(out);
        forms.push_back(std::move(form));
    }
    out.close();
    forest::fit(folder,forms);
    return 0;
}catch(const std::exception &err) {
    std::cerr<<err.what()<<"\n";
    return 1;
}
