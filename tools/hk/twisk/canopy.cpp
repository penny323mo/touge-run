// Route Twisk. Tileable relief for subtropical hills beyond the last 3D grove.
// Bake individual crowns, spray and occlusion. No sun direction is baked in.
// RGB = tangent X, tangent Z, indirect visibility. One metre is four texels.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <fstream>
#include <iostream>
#include <random>

namespace {
constexpr int N = 512;
constexpr double TAU = 6.283185307179586;
std::array<double,N*N> relief{};
std::mt19937 sequence(17362);

double random_unit() { return double(sequence())/4294967296.; }
double& at(int x,int z) { return relief[((z+N)%N)*N+(x+N)%N]; }

void dome(double x,double z,double rx,double rz,double y,double depth) {
    for (int j=int(std::floor(z-rz)); j<=std::ceil(z+rz); ++j) {
        for (int i=int(std::floor(x-rx)); i<=std::ceil(x+rx); ++i) {
            double u=(i-x)/rx, v=(j-z)/rz;
            double r=1.-u*u-v*v;
            if (r<=0.) continue;
            double &h=at(i,j);
            h=std::max(h,y+depth*std::sqrt(r));
        }
    }
}

void grove() {
    for (int tree=0; tree<880; ++tree) {
        double x=random_unit()*N, z=random_unit()*N;
        double r=8.5+10.5*random_unit(), crown=3.+5.*random_unit();
        double shape=.66+.63*random_unit();
        dome(x,z,r,r*shape,1.,crown);
        for (int branch=0; branch<19; ++branch) {
            double a=random_unit()*TAU, t=.98*std::sqrt(random_unit());
            double q=r*(.19+.27*random_unit());
            double u=x+r*std::cos(a)*t, v=z+r*shape*std::sin(a)*t;
            double h=1.+crown*std::sqrt(1.-t*t)+.93*random_unit();
            dome(u,v,q,q*shape,h-.45,1.8);
            for (int spray=0; spray<7; ++spray) {
                double b=random_unit()*TAU;
                double w=.95+1.45*random_unit();
                dome(u+q*.73*std::cos(b),v+q*shape*.73*std::sin(b),w,w*.82,h+.08,.36+random_unit());
            }
        }
    }
}

uint8_t unorm(double value) {
    return uint8_t(std::lround(std::clamp(value,0.,1.)*255.));
}
}

int main(int argc,char** argv) {
    if (argc!=2) {std::cerr<<"Expected an RGB output path\n";return 2;}
    std::ofstream output(argv[1],std::ios::binary);
    grove();
    for (int z=0; z<N; ++z) for (int x=0; x<N; ++x) {
        double dx=0., dz=0., occlusion=0.;
        for (int s : {1,3,7}) {
            dx+=(at(x-s,z)-at(x+s,z))*.26/s;
            dz+=(at(x,z-s)-at(x,z+s))*.26/s;
            for (int k=0; k<8; ++k) {
                double a=TAU*k/8.;
                double dh=at(x+int(std::lround(1.8*s*std::cos(a))),
                             z+int(std::lround(1.8*s*std::sin(a))))-at(x,z);
                occlusion+=std::clamp(dh/(.94*s),0.,1.)/24.;
            }
        }
        double len=std::sqrt(1.+dx*dx+dz*dz);
        uint8_t pixel[3]={unorm(.5+.5*dx/len),unorm(.5+.5*dz/len),
                          unorm(.30+at(x,z)*.057-.69*occlusion+.086*(random_unit()-.5))};
        output.write(reinterpret_cast<const char*>(pixel),sizeof(pixel));
    }
    output.close();
    return output ? 0 : 1;
}
