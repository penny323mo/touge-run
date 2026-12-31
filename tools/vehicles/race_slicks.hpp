#pragma once
#include "race_workshop.hpp"

namespace touge::openwheel {
// A radial lathe around the actual Spin pivot. Sidewall bands and tyre marks
// belong to the wheel so graphics roll with it. Axle hardware stays on Body.
inline Mesh slick(const Layout &d, int end, int side) {
    Mesh m;
    const bool kart = d.kart(), gp = d.gp();
    const double r = d.radius, w = d.breadth(end) * .5, rim = kart ? .522 : (gp ? .688 : .591);
    const int n = 64;
    const Color accent = kart ? cream : (gp ? 0xf54054 : gold);
    auto polar = [&](double t) { return Y * std::cos(t) + Z * std::sin(t); };
    auto torus = [&](const char *role, Color color, double xa, double ra, double xb, double rb,
                     int count = 64) {
        V a = X * (side * xa * w), b = X * (side * xb * w);
        V y = Y * r, z = Z * r;
        if (xa == xb && side * xa < 0)
            std::swap(y, z);
        m.ring(role, color, a, b, y, z, ra, rb, count);
    };
    // The compound rolls over the shoulder into a raised buttress and two
    // light-catching lips. The tread stays continuous across its contact.
    struct Bead {
        double x, r;
        Color color;
    };
    const std::vector<Bead> section = {
        {0, 1, 0x292c31},       {.19, .9995, 0x292c31},       {.53, .997, 0x272a30},
        {.75, .992, 0x272a30},  {.84, .984, 0x24272d},        {.91, .964, 0x22252b},
        {.956, .932, 0x212329}, {.98, .89, 0x181a20},         {.986, .863, 0x1e2128},
        {.987, .755, 0x20232a}, {.976, rim + .033, 0x181b21}, {.939, rim, 0x101319}};
    for (int wall : {-1, 1}) {
        auto &g = m.groups[rubber];
        auto base = uint32_t(g.verts.size());
        for (int j = 0; j < int(section.size()); j++) {
            Bead cur = section[j], prev = j ? section[j - 1] : Bead{-section[1].x, section[1].r, 0};
            Bead next = section[std::min(size_t(j + 1), section.size() - 1)];
            for (int i = 0; i < n; i++) {
                V v = polar(i * 2 * pi / n);
                V normal = (v * ((next.x - prev.x) * w) - X * (side * wall * (next.r - prev.r) * r)).unit();
                g.verts.push_back({X * (wall * side * cur.x * w) + v * (cur.r * r), normal, cur.color, {}});
            }
            if (j)
                for (int i = 0; i < n; i++) {
                    unsigned a = base + j * n + i, b = base + j * n + (i + 1) % n;
                    g.tri(a - n, b - n, b);
                    g.tri(a - n, b, a);
                }
        }
        torus(rubber, 0x363a40, wall * .988, .884, wall * .99, .893);
        torus(rubber, 0x343942, wall * .988, rim + .058, wall * .99, rim + .066);
        torus(alloy, 0x535d6d, wall * .934, rim, wall * .978, rim - .006);
        torus(alloy, kart ? zinc : 0xadb4ba, wall * .978, rim - .006, wall * .978, rim - .032);
        torus(alloy, 0x222836, wall * .978, rim - .032, wall * .799, rim - .06);
        torus(alloy, 0x323b49, wall * .799, rim - .06, wall * .799, 0., 32);
    }
    torus(alloy, graphite, -.94, rim + .004, .94, rim + .004);
    auto ink = [&](Color c, double a, double b, double lo, double hi, int count) {
        m.patch(rubber, c, count, 1, X * side, [&](double u, double v) {
            double angle = mix(a, b, u) + v * .008;
            return X * (side * w * .997) + polar(angle) * (r * mix(lo, hi, v));
        });
    };
    for (int i = 0; i < 2; i++) {
        double a = i * pi - .46;
        ink(accent, a, a + .81, .832, .86, 16);
        ink(accent, a + .87, a + 1.03, .832, .86, 3);
        ink(accent, a + 1.06, a + 1.14, .832, .86, 2);
        ink(accent, a + 1.21, a + 2.55, gp ? .77 : .766, gp ? .786 : .782, 24);
        for (int j = 0; j < 5; j++)
            ink(j == 4 ? cream : accent, a + 1.45 + j * .117, a + 1.49 + j * .117, .797, .854, 2);
        ink(0x4e555e, a + 2.68, a + 3.08, .8, .817, 8);
    }
    // Deep dished centres on kart and Formula R. A flush, ribbed wheel cover
    // on Grand Prix changes the profile at both full lock and high speed.
    double hub = kart ? .187 : (gp ? .159 : .142);
    if (gp) {
        torus(alloy, 0x303546, .809, rim - .061, .895, rim - .115);
        torus(alloy, 0x3e4654, .895, rim - .115, .943, hub + .045);
        torus(alloy, 0x686f77, .943, hub + .045, .914, hub);
        torus(alloy, d.stripe, .902, rim - .132, .903, rim - .144);
        for (int j = 0; j < 16; j++) {
            double a = j * pi / 8;
            auto face = [&](double t, double u) {
                return X * (side * w * mix(.948, .902, u)) +
                       polar(a + t * .086 + u * .235) * (r * mix(.21, .535, u));
            };
            m.patch(alloy, j % 4 == 0 ? 0x92969d : 0x232a3a, 1, 4, X * side, face);
        }
    } else {
        const int spokes = kart ? 5 : 10;
        Color rimC = kart ? 0xaf8953 : 0xd4dfe6;
        torus(alloy, 0x7b828a, .802, rim - .12, .802, hub, 40);
        torus(alloy, graphite, .804, hub + .06, .804, hub - .014, 32);
        for (int j = 0; j < spokes; j++) {
            double a = 2 * pi * j / spokes + (side < 0 ? .08 : 0.);
            for (int k : {-1, 1}) {
                auto p = [&](double u, double v) {
                    return X * (side * w * (.89 + .067 * u)) +
                           polar(a + (.24 - u * .143) * (2 * v - 1) * .58 + k * (.046 + .12 * u) * .72) *
                               (r * mix(hub * .82, rim - .026, u));
                };
                m.patch(alloy, rimC, 4, 1, X * side, p);
                for (int b : {0, 1})
                    m.patch(alloy, 0x646d76, 4, 1, polar(a + pi * .5) * (b ? 1 : -1),
                            [&](double t, double u) { return p(t, b) - X * (u * w * side * .128); });
            }
            for (int k = 0; k < (kart ? 2 : 3); k++) {
                V p = X * (.806 * side * w) + polar(a + .32 + k * .118) * (.37 * r);
                m.ring(alloy, black, p, p, Y * .008, Z * (side * .008), 0, 1, 6);
            }
        }
    }
    // Wheel centre, lock washer and recessed six-flat spindle nut.
    torus(alloy, 0x4d5763, .79, hub, .942, hub, 28);
    torus(alloy, 0x909aa7, .942, hub, .978, hub - .026, 28);
    torus(alloy, 0x303948, .978, hub - .026, .978, 0., 28);
    bar(m, kart ? zinc : bronze, X * (side * w * .966), X * (side * w), r * hub * .618, 6, alloy);
    torus(alloy, black, 1., hub * .387, 1., 0., 12);
    torus(alloy, 0x303641, -.806, rim - .056, -.806, .08, 32);
    bar(m, metal, X * (-side * w * .96), X * (-side * w * .8), r * .188, 16, alloy);
    return m;
}
} // namespace touge::openwheel
