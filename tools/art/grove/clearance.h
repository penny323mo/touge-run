// The existing tree origins never move. Only compress the roadside width
// where a low canopy would protrude across the steel rail. Preserve the
// along-road spread and the height of each stand.
#pragma once
namespace forest {
struct Placement {Point x,y,z,o;};
static_assert(sizeof(Placement)==48);
template<class T> T get(std::istream &f) {
    T value{};
    f.read(reinterpret_cast<char*>(&value),sizeof(value));
    return value;
}
struct Edge {
    Point a,d,across;
    float length,grade,maxRise;
    Edge(Point start,Point end):a(start),d(end-start) {
        float rise=d.y;
        d.y=0;
        length=std::sqrt(d.dot(d));
        if(length<.001f)throw std::runtime_error("zero road segment");
        d=d*(1/length);
        across={d.z,0,-d.x};
        grade=rise/length;
        maxRise=std::max(rise,0.f);
    }
};
using Size=std::array<uint8_t,2>;
Size limit(const std::vector<Edge> &edges,const Form &model,const Placement &t) {
    // The transform stores individual tree height, rotation and stretch.
    float span=std::max(std::sqrt(t.x.dot(t.x)),std::sqrt(t.z.dot(t.z)));
    float nearest=1.e5f;
    Point side{};
    for(const auto &e:edges) {
        auto r=t.o-e.a;
        r.y=0;
        r=r-e.d*std::clamp(r.dot(e.d),0.f,e.length);
        float dist=r.dot(r);
        if(dist<nearest) {
            nearest=dist;
            side=e.across;
        }
    }
    if(nearest>(4.8f+span)*(4.8f+span))return {255,0};
    int code=int(std::round(std::atan2(side.z,side.x)*256.f/(2*PI)));
    code=(code+256)%256;
    side=radial(float(code)*2*PI/256.f);
    float scale=1;
    float sway=span*.018f;
    for(const auto &e:edges) {
        Point q=t.o-e.a;
        float reach=4.35f+sway;
        float u=q.dot(e.d);
        if(u< -span-1.f || u>e.length+span+1.f)continue;
        float dist=q.dot(e.across);
        if(std::abs(dist)>reach+span)continue;
        Point c=e.across*(dist<0?-1.f:1.f);
        float room=std::abs(dist)-reach-.09f;
        if(room<=0.f)continue;
        float ceiling=3.50f+e.maxRise+std::abs(e.grade)-q.y;
        if(ceiling<=0)continue;
        for(size_t i=0;i<model.index.size();i+=3) {
            Point tri[3];
            for(unsigned k=0;k<3;++k) {
                auto v=model.vertices[model.index[i+k]].p;
                tri[k]=t.x*v.x+t.y*v.y+t.z*v.z;
            }
            if(std::min({tri[0].y,tri[1].y,tri[2].y})>ceiling)continue;
            float lo=u+std::min({tri[0].dot(e.d),tri[1].dot(e.d),tri[2].dot(e.d)});
            float hi=u+std::max({tri[0].dot(e.d),tri[1].dot(e.d),tri[2].dot(e.d)});
            if(lo>e.length+.4f+sway || hi<-.4f-sway)continue;
            for(Point p:tri) {
                float full=-p.dot(c);
                if(full<=room)continue;
                float change=-p.dot(side)*side.dot(c);
                if(change<=0)continue;
                scale=std::min(scale,1.f-(full-room)/change);
            }
        }
    }
    if(scale>=1.f)return {255,0};
    return {uint8_t(std::clamp(int(std::floor(255.f*scale)),24,254)),uint8_t(code)};
}
void fit(const std::string&folder,const std::vector<Form>&forms){
    std::ifstream sites(folder+"/sites",std::ios::binary);
    sites.exceptions(std::ios::badbit|std::ios::failbit);
    std::ofstream sizes(folder+"/spreads",std::ios::binary);
    sizes.exceptions(std::ios::badbit|std::ios::failbit);
    auto courses=get<uint32_t>(sites);
    unsigned trimmed=0,total=0,thinnest=255;
    for(unsigned i=0;i<courses;++i){
        auto n=get<uint32_t>(sites);
        std::vector<Edge> edges;
        auto a=get<Point>(sites);
        for(unsigned j=1;j<n;++j) {
            auto b=get<Point>(sites);
            edges.emplace_back(a,b);
            a=b;
        }
        for(int group=0;group<2;++group){
            auto count=get<uint32_t>(sites);
            if(!count)continue;
            auto &form=forms.at(get<uint32_t>(sites));
            for(unsigned j=0;j<count;++j) {
                auto pose=get<Placement>(sites);
                auto code=limit(edges,form,pose);
                total++;
                trimmed+=code[0]<255;
                thinnest=std::min(thinnest,unsigned(code[0]));
                sizes.write(reinterpret_cast<const char*>(code.data()),2);
            }
        }
    }
    sizes.close();
    std::cout<<"Roadside spread "<<trimmed<<" of "<<total<<", smallest "<<thinnest<<"/255\n";
}
}
