// Included after the C1 geometry loader. The chart is in road survey XZ,
// with a border of at least 500 m around all starting/finishing positions.
// It answers a different question from the probes on the centre line:
// how high up the opposite facade does this particular roof cast shade?
struct Solar {
    using Pixel = std::array<uint8_t,4>;
    static constexpr int W=1856,H=1984;
    static constexpr float pitch=2.75f, originX=-2368.f, originZ=-4896.f;
    static constexpr float rangeY=350.f;
    std::vector<float> top;
    std::vector<Pixel> atlas;

    Solar(): top(W*H),atlas(W*H) {}
    static V grid(V p) {
        return {(p.x-originX)/pitch-.5f,p.y,(p.z-originZ)/pitch-.5f};
    }
    static uint8_t encode(float v) {
        return uint8_t(std::clamp(std::lround(v*255.f/rangeY),0L,255L));
    }
    void roof(V a,V b,V c) {
        a=grid(a); b=grid(b); c=grid(c);
        int x0=std::max(0,int(std::ceil(std::min({a.x,b.x,c.x}))));
        int x1=std::min(W-1,int(std::floor(std::max({a.x,b.x,c.x}))));
        int z0=std::max(0,int(std::ceil(std::min({a.z,b.z,c.z}))));
        int z1=std::min(H-1,int(std::floor(std::max({a.z,b.z,c.z}))));
        V ab=b-a,ac=c-a;
        float det=ab.x*ac.z-ab.z*ac.x;
        if (std::abs(det)<1.e-6f) return;
        for(int z=z0;z<=z1;++z) for(int x=x0;x<=x1;++x) {
            float u=((x-a.x)*ac.z-(z-a.z)*ac.x)/det;
            float v=((z-a.z)*ab.x-(x-a.x)*ab.z)/det;
            if(u<-.0001f||v<-.0001f||u+v>1.0001f) continue;
            float& h=top[z*W+x];
            h=std::max(h,a.y+ab.y*u+ac.y*v);
        }
    }
    void cast(V sun,int layer) {
        // Each row inherits the upper envelope of all rows towards the
        // sun, minus the exact rise over one grid step. Carry the fractional
        // phase across steps. Rounding each step alone would skew the sun.
        const bool alongX=std::abs(sun.x)>std::abs(sun.z);
        const float major=alongX?sun.x:sun.z;
        if(std::abs(major)<.01f||sun.y<=0) throw std::runtime_error("Invalid C1 daylight");
        const int side=major>0 ? 1 : -1;
        const float slope=(alongX?sun.z:sun.x)/major;
        const float rise=pitch*sun.y/std::abs(major);
        const int length=alongX?W:H, width=alongX?H:W;
        std::vector<float> next(width),line(width);
        for(int step=0;step<length;++step) {
            const int i=side>0 ? length-1-step : step;
            const int d=int(std::lround((i+side)*slope)-std::lround(i*slope));
            for(int j=0;j<width;++j) {
                const int k=alongX ? j*W+i : i*W+j;
                float h=(j+d>=0 && j+d<width) ? std::max(0.f,next[j+d]-rise) : 0.f;
                atlas[k][layer]=encode(h);
                line[j]=std::max(top[k],h);
            }
            next.swap(line);
        }
    }
    void control() {
        // A 50 m test block north of the observer. Check the two limits
        // of the shadow and the opposite direction, then discard the block.
        int i=H/2*W+W/2;
        top[i]=50.f;
        cast({0.f,1.f,-1.f},1);
        if(atlas[i+5*W][1]!=encode(50.f-5.f*pitch) || atlas[i+19*W][1] || atlas[i-W][1] ||
           atlas[i+W+1][1]) throw std::runtime_error("C1 solar control");
        top[i]=0;
    }
    void audit(const City& city,int hour,float offset,float bias,int split) const {
        // Independent intersections include the crowns and portals omitted
        // from the coarse roof model. Report both misses and false shade.
        int TP=0,TN=0,FP=0,FN=0;
        const V sun=city.sun[hour];
        for(const auto& tri:city.mesh.triangles) {
            const Panel& p=city.panels[tri.surface];
            if(int(tri.surface%5)!=split || p.layer>Skyline || p.normal.dot(sun)<.18f ||
               std::abs(p.normal.y)>.25f || (tri.b-tri.a).cross(tri.c-tri.a).norm()<10.f) continue;
            V at=(tri.a+tri.b+tri.c)*(1.f/3.f);
            auto q=grid(at+p.normal*offset);
            int x=int(std::floor(q.x)),z=int(std::floor(q.z));
            if(x<2 || z<2 || x+2>=W || z+2>=H) continue;
            float s=q.x-x,t=q.z-z;
            float y=0;
            for(int a=0;a<2;++a) for(int b=0;b<2;++b)
                y+=atlas[(z+b)*W+x+a][hour+1]*(a?s:1-s)*(b?t:1-t);
            bool chart=y*(rangeY/255.f)>at.y+bias;
            bool hit=city.mesh.trace(at+p.normal*.075f,sun,1600.f,true)<1600.f;
            if(chart && hit) ++TP;
            else if(chart) ++FP;
            else if(hit) ++FN;
            else ++TN;
        }
        std::cout<<offset<<" "<<bias<<" Solar "<<hour<<" shade "<<TP<<" lit "<<TN<<" missed "<<FN<<" false "<<FP
                 <<" agreement "<<(TP+TN)/float(std::max(1,TP+TN+FP+FN))<<'\n';
        if(TP<250||TN<250) throw std::runtime_error("Insufficient C1 vertical receivers");
    }
    void bake(const City& city,const std::string& folder) {
        control();
        for(auto& tri:city.mesh.triangles) {
            const auto layer=city.panels[tri.surface].layer;
            if(layer==Crowns||layer==Tube) continue;
            roof(tri.a,tri.b,tri.c);
        }
        for(int k=0;k<W*H;++k) atlas[k][0]=encode(top[k]);
        for(int h=0;h<3;++h) {
            cast(city.sun[h],h+1);
            // Surface ids divisible by five were used during calibration.
            // Report a separate subset against the full ray-traced mesh.
            audit(city,h,1.70f,1.f,1);
        }
        std::ofstream out(folder+"/solar.bin",std::ios::binary);
        out.write(reinterpret_cast<const char*>(atlas.data()),std::streamsize(atlas.size()*sizeof(Pixel)));
        out.close();
        if(!out) throw std::runtime_error("Solar chart write failure");
        std::cout<<W<<" x "<<H<<" pitch "<<pitch<<" origin "<<originX<<" "<<originZ
                 <<" peak "<<*std::max_element(top.begin(),top.end())<<'\n';
    }
};
