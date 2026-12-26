// Sample a public-domain USGS elevation field into radial elevation profiles.
// All dimensions below are metres except sample column/row and angular grades.
// The viewpoints, compression of relief and orientation serve fictional roads.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <vector>

namespace {
constexpr int Width=3612, Bearings=512, Levels=8;
constexpr double Tau=6.283185307179586;
struct Basin {
    int x,y;
    enum Kind {Woodland,Alpine,Islands} type;
};
constexpr std::array<Basin,6> basins{{
    {910,1730,Basin::Woodland}, {1950,1755,Basin::Woodland},
    {1035,1150,Basin::Woodland}, {1120,1020,Basin::Alpine},
    {1490,995,Basin::Alpine}, {1230,1690,Basin::Islands}
}};
struct Data {
    std::vector<float> z;
    explicit Data(const char* path):z(Width*Width) {
        std::ifstream input(path,std::ios::binary);
        if(!input.read(reinterpret_cast<char*>(z.data()),sizeof(float)*z.size()))
            throw std::runtime_error("expected float32 elevations");
    }
    double at(double col,double row) const {
        int i=int(col),j=int(row);
        if(i<0||j<0||i>=Width-1||j>=Width-1)throw std::out_of_range("elevation edge");
        auto sample=[&](int base){return z[base]+(col-i)*(z[base+1]-z[base]);};
        int a=j*Width+i;
        return sample(a)*(1-(row-j))+sample(a+Width)*(row-j);
    }
};
// The coarse radial cuts preserve changing skylines on the road. Keep
// smaller folds and drainage between those cuts as one tile of signed
// slopes. Blend gradients across the last quarter rather than wrapping
// heights across a step. Inclination is reconstructed in the shader.
void folds(const Data &data,std::ostream &out){
    constexpr int size=208,ox=2260,oy=1110;
    const double col=30.92*std::cos((49.-(oy-5.5)/3600.)*Tau/360.);
    auto weight=[](double t){
        t=std::clamp(4.*t-3.,0.,1.);
        return t*t*(3.-2.*t);
    };
    auto encode=[&out](double tilt) {
        uint8_t b=uint8_t(std::lround(127.5+127.5*std::tanh(1.38*tilt)));
        out.write(reinterpret_cast<const char*>(&b),1);
    };
    for(int v=0;v<size;v++) for(int u=0;u<size;u++) {
        double wx=weight(double(u)/size),wy=weight(double(v)/size);
        double dx=0.,dz=0.;
        for(int j=0;j<2;j++) for(int i=0;i<2;i++) {
            double a=ox+(u-size*i)*30.88/col,b=oy+v-size*j;
            double w=(i?wx:1.-wx)*(j?wy:1.-wy);
            dx+=w*(data.at(a-1,b)-data.at(a+1,b))/(2.*col);
            dz+=w*(data.at(a,b-1)-data.at(a,b+1))/(2.*30.88);
        }
        encode(dx);
        encode(dz);
    }
}
using Horizon=std::array<double,Bearings>;
void measure(const Basin &b,const Data &data,std::ostream &out){
    const bool snow=b.type==Basin::Alpine;
    const bool coast=b.type==Basin::Islands;
    double observer=data.at(b.x,b.y);
    // Longitude degrees shorten with latitude. The n49 tile begins six
    // pixels west and north of the whole-degree corner (pixel centres).
    double column=30.92*std::cos((49.-(b.y-5.5)/3600.)*Tau/360.);
    std::array<double,4> rings{2250.,5340.,9800.,17300.};
    Horizon sky;
    sky.fill(-2.);
    for(int layer=0;layer<(coast?1:3);++layer) {
        for(int slice=0;slice<Levels;++slice) {
            Horizon grade{};
            for(int i=0;i<Bearings;++i) {
                double angle=i*Tau/Bearings;
                double dx=std::cos(angle)/column,dy=std::sin(angle)/30.88;
                double high=-1.e6,mean=0;
                // Preserve ridge crests narrower than a radial strip.
                for(int k=0;k<24;k++) {
                    double t=(slice+(k+.5)/24.)/Levels;
                    double range=rings[layer]+t*(rings[layer+1]-rings[layer]);
                    double slope=(data.at(b.x+dx*range,b.y+dy*range)-observer)/range;
                    high=std::max(high,slope);
                    mean+=slope;
                }
                double rise=(high*.74+mean*(.26/24.));
                // Keep the valley floor open. A gentle shoulder on the first
                // contour leads into the steep faces, without a vertical lip.
                if(coast){
                    grade[i]=.102*std::tanh(6.2*rise)-.030;
                }else{
                    double amp=snow?.327:.154;
                    double slope=snow?1.25:.772;
                    double shelf=(snow?.031:.011)*layer;
                    grade[i]=amp*std::tanh(slope*rise/amp)+shelf;
                }
                if(slice<2)grade[i]*=slice==0?.46:.83;
            }
            Horizon soft{};
            for(int i=0;i<Bearings;i++){
                auto f=[&](int k){return grade[(i+Bearings+k)%Bearings];};
                double rounded=.40*f(0)+.24*(f(-1)+f(1))+.06*(f(-2)+f(2));
                soft[i]=snow?.53*rounded+.47*f(0):rounded;
                sky[i]=std::max(sky[i],soft[i]);
                auto code=int16_t(std::lround(std::clamp(soft[i],-.22,.398)*64000.));
                out.write(reinterpret_cast<const char*>(&code),sizeof(code));
            }
        }
    }
    std::sort(sky.begin(),sky.end());
    std::cout<<b.x<<" "<<b.y<<" crest range "<<sky.front()<<" "<<sky[Bearings/2]<<" "<<sky.back()<<"\n";
}
}
int main(int n,char **a)try{
    if(n!=3) throw std::runtime_error("Expected a float32 elevation raster and output file");
    Data data(a[1]);
    std::ofstream out(a[2],std::ios::binary);
    out.exceptions(std::ios::badbit|std::ios::failbit);
    for(const Basin &b:basins) measure(b,data,out);
    folds(data,out);
    out.close();
    return 0;
}catch(const std::exception &e){std::cerr<<e.what()<<"\n";return 1;}
