// Purpose-built silhouettes for the shelf beneath the hills. A separate
// library keeps the large street meshes out of the mountain download.
void harbour(Form &m,std::ostream &out) {
    auto c=loop(.489f,.43f,12);
    m.join(level(c,0),level(c,.76f),Curtain);
    m.join(level(c,.76f),level(loop(.405f,.378f,12),.805f),Trim);
    auto crown=loop(.405f,.378f,12);
    m.join(level(crown,.805f),level(crown,.979f,0,0,.046f),Glass);
    m.lid(level(crown,.979f,0,0,.046f),Cream);
    m.save(out,"port_lantern");

    // A hotel with the penthouse pulled towards the back of the site.
    auto terrace=plan(.49f,.47f,.10f);
    m.join(level(terrace,0),level(terrace,.709f),Render);
    m.lid(level(terrace,.709f));
    m.block(-.113f,0,.667f,.72f,.70f,.875f,Bays);
    m.block(-.203f,0,.468f,.51f,.872f,.950f,Cream);
    m.block(-.291f,.114f,.153f,.186f,.94f,1,Vent);
    m.save(out,"port_terrace");

    // Two wings with a pedestrian skybridge and open air on either side.
    for(int side:{-1,1}) {
        auto end=plan(.17f,.447f,.063f);
        float x=.312f*side, tip=side<0?.964f:.778f;
        auto top=level(end,tip,x,0,-.206f);
        m.join(level(end,0,x),top,Curtain);
        m.lid(top);
    }
    m.block(0,.03f,.45f,.343f,.664f,.706f,Trim);
    m.block(0,.067f,.504f,.67f,0,.42f,Glass);
    m.save(out,"port_bridge");

    // The flared shoulders of an inclined financial tower.
    auto base=plan(.48f,.438f,.164f);
    auto high=level(plan(.38f,.34f,.112f),.884f,-.093f,0,.29f);
    m.join(level(base,0),high,Curtain);
    m.lid(high);
    m.block(-.06f,.02f,.053f,.072f,.84f,1,Iron);
    m.block(-.234f,.01f,.249f,.442f,.71f,.903f,Louver);
    m.save(out,"port_fin");

    // A narrow observation needle on four raked pylons. Pod and beacon
    // keep their hardware silhouette at phone scale without an alpha card.
    for(int i:{-1,1}) for(int k:{-1,1}) {
        auto foot=level(plan(.078f,.078f),0,i*.40f,k*.4f);
        auto beam=level(plan(.060f,.06f),.698f,i*.096f,k*.096f);
        m.join(foot,beam,Iron);
    }
    auto pod=loop(.489f,.489f,10);
    m.join(level(loop(.155f,.155f,10),.65f),level(pod,.708f),Cream);
    m.join(level(pod,.708f),level(pod,.744f),Lantern);
    m.lid(level(pod,.744f),Iron);
    m.block(0,0,.176f,.176f,.744f,.849f,Iron);
    m.block(0,0,.07f,.07f,.844f,1,Copper);
    m.save(out,"port_needle");
}
