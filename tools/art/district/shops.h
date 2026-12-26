// Shop windows, doors and signs are mounted separately, enabling their
// parallax, lettering and tint to vary without rebuilding a wall.
void shops(Form &m,std::ostream &out) {
    auto casing=[&](Finish side) {
        m.block(0,-.17f,4.97f,.36f,.0f,3.42f,Stone,.72f);
        for(float x:{-2.4f,2.4f}) {
            m.block(x,.117f,.19f,.27f,0,3.39f,side);
            m.block(x,.16f,.23f,.35f,0,.23f,Stone,.67f);
        }
        m.block(0,.10f,4.87f,.21f,2.32f,2.49f,side,.78f);
        m.block(0,.23f,4.74f,.45f,.0f,.073f,Stone,.76f);
    };
    auto sheet=[&](float top,float fall,float end,Finish t) {
        auto a=level(plan(2.41f,end*.5f),top,0,end*.5f);
        for(auto &p:a) p.y-=p.z*fall/end;
        Rim b=a;
        for(auto &p:b) p.y+=.083f;
        m.join(a,b,t);
        m.lid(a,t,.52f,true);
        m.lid(b,t);
    };
    auto round=[&](float x,float z,float r,float lo,float hi,Finish t,int sides=8) {
        auto a=level(loop(r,r,sides),lo,x,z),b=level(a,hi);
        m.join(a,b,t);
        m.lid(b,t);
    };
    // Evening food counter. Segmented cloth noren hang on a single rod.
    casing(Tile);
    sheet(3.23f,.40f,1.14f,Iron);
    m.block(0,.56f,4.65f,.061f,2.55f,2.62f,Tile);
    for(int k=-3;k<=3;k++) {
        float z=.555f+.028f*std::cos(float(k)*4);
        m.block(.517f*k,z,.482f,.032f,2.02f+.017f*(k%2),2.576f,Accent);
    }
    for(float x:{-2.05f,2.05f}) {
        round(x,.86f,.045f,2.5f,2.983f,Iron,5);
        round(x,.86f,.156f,1.74f,2.57f,Iron);
        auto a=level(loop(.134f,.134f,10),1.793f,x,.86f);
        auto b=level(loop(.225f,.225f,10),1.91f,x,.86f);
        auto c=level(b,2.40f),d=level(a,2.52f);
        m.join(a,b,Lantern,.76f);
        m.join(b,c,Lantern);
        m.join(c,d,Lantern);
    }
    m.shop(out,"Counter");

    // Curved café canopy, front lip, two stools and a pedestal table.
    casing(Copper);
    auto outer=level(plan(2.427f,.683f,.322f,3),2.78f,0,.651f);
    m.shelf(outer,2.78f,2.966f,Accent);
    m.shelf(outer,2.969f,3.02f,Cream);
    for(float x:{-.86f,.86f}){
        round(x,1.07f,.295f,.416f,.493f,Tile);
        round(x,1.07f,.087f,.0f,.422f,Iron,6);
        round(x,1.07f,.22f,.02f,.075f,Iron);
    }
    round(0,.91f,.54f,.732f,.802f,Cream,10);
    round(0,.91f,.092f,0,.733f,Iron);
    round(0,.91f,.303f,.006f,.062f,Iron,8);
    m.block(-1.81f,.245f,.975f,.17f,1.14f,1.96f,Tile);
    m.block(-1.81f,.352f,.897f,.046f,1.192f,1.90f,Louver);
    m.shop(out,"Terrace");

    // Workshop with a raised shutter, a deep rolled cassette and a stack
    // of tyres. Shoulders are bevelled so each tyre catches overhead light.
    casing(Iron);
    sheet(3.28f,.15f,1.277f,Copper);
    m.block(0,.23f,4.72f,.49f,2.47f,2.89f,Iron);
    m.block(0,.49f,4.59f,.12f,2.58f,2.77f,Accent);
    m.block(0,.245f,4.47f,.111f,1.69f,2.56f,Vent);
    for(int j=0;j<4;j++){
        float y0=j*.24f+.031f;
        auto a=level(loop(.33f,.33f,10),y0,1.68f,.911f);
        auto b=level(loop(.39f,.39f,10),y0+.035f,1.68f,.911f);
        auto c=level(b,y0+.187f),d=level(a,y0+.23f);
        m.join(a,b,Roof,.47f);
        m.join(b,c,Roof);
        m.join(c,d,Roof,.89f);
        if(j==3) m.join(d,level(loop(.185f,.185f,10),y0+.231f,1.68f,.911f),Roof);
    }
    for(float x:{-2.38f,2.38f})
        m.block(x,.286f,.15f,.08f,.262f,1.14f,Trim);
    m.shop(out,"Workshop");

    // Market. Valance follows the tilted canvas rather than the wall.
    casing(Cream);
    sheet(3.27f,.66f,1.475f,Render);
    m.block(0,1.435f,4.822f,.08f,2.351f,2.657f,Render);
    for(float x:{-2.32f,2.32f}) {
        m.block(x,.792f,.054f,1.293f,2.507f,2.566f,Iron);
        m.block(x,.553f,.1f,.767f,2.307f,2.507f,Tile);
    }
    for(int k=0;k<2;k++) {
        float x=.35f+.95f*k,hi=k==0?.65f:.887f;
        m.block(x,.624f,.912f,.753f,.078f,hi,Tile);
        m.block(x,.624f,.924f,.762f,hi-.084f,hi+.05f,Cream);
        m.block(x,.624f,.863f,.71f,hi+.05f,hi+.113f,k==0?Copper:Accent);
        m.block(x,1.01f,.45f,.012f,hi-.28f,hi-.136f,Cream);
    }
    m.shop(out,"Market");
}
