#pragma once
#include "race_workshop.hpp"

namespace touge::openwheel {
// Scaled to the same human in all three tubs. A long, reclined Formula seat
// puts most of the legs under the nose. On the kart the shoes meet the pedals.
struct Driver {
    const Layout &d;
    Mesh &m;
    V headCentre;
    Driver(Chassis &car) : d(car.d), m(car.body), headCentre{0, d.eye, d.kart() ? .139 : -.013} {}

    void helmet() {
        // Chin bar, brow and crown described by horizontal sections. A small
        // rake at the front of the chin, with a narrow flat skirt at the neck.
        const Color enamel = d.gp() ? 0xff662d : (d.kart() ? gold : 0xfcf7ee);
        const Color cap = d.gp() ? 0x452885 : (d.kart() ? 0x12243e : d.key);
        const Color hi = d.gp() ? cream : (d.kart() ? cream : orange);
        const std::array<Rail, 13> shape = {{{-.153, 0, -.012, .105, .126},
                                             {-.142, 0, -.019, .127, .15},
                                             {-.127, 0, -.022, .132, .157},
                                             {-.102, 0, -.021, .136, .159},
                                             {-.071, 0, -.014, .143, .155},
                                             {-.025, 0, -.01, .15, .151},
                                             {.026, 0, -.006, .148, .156},
                                             {.044, 0, -.004, .147, .156},
                                             {.066, 0, -.001, .14, .153},
                                             {.098, 0, .001, .121, .139},
                                             {.124, 0, .002, .092, .112},
                                             {.14, 0, .002, .058, .073},
                                             {.15, 0, .001, .013, .019}}};
        auto point = [&](double t, double y, double lift = 0.) {
            int i = 0;
            while (i < 11 && shape[i + 1].z < y)
                ++i;
            Rail a = shape[i], b = shape[i + 1];
            double u = clamp((y - a.z) / (b.z - a.z));
            XY r = profile(t, 2.19);
            return headCentre + V{(mix(a.rx, b.rx, u) + lift) * r.y, y,
                                  mix(a.y, b.y, u) - (mix(a.ry, b.ry, u) + lift) * r.x};
        };
        auto out = [](double t) { return X * std::sin(t) - Z * std::cos(t); };
        constexpr int n = 44;
        for (int i = 0; i < 12; i++) {
            auto col = i == 0 ? black : i == 1 ? cap : i == 7 ? hi : i == 8 ? cap : enamel;
            net(
                m, trim, col, n, 2,
                [&](double u, double v) { return point(2 * pi * u, mix(shape[i].z, shape[i + 1].z, v)); },
                [&](double u, double) { return out(u * 2 * pi); }, true);
        }
        for (int s : {-1, 1}) {
            Rail p = shape[s < 0 ? 0 : 12];
            disc(m, trim, s < 0 ? black : enamel, n, headCentre + Y * p.z + Z * p.y, Y * s,
                 [&](double u) { return point(u * 2 * pi, p.z); });
        }
        // Visor backing blocks the bright shell through the game glass. The
        // shadow round the seals remains visible against any chosen paint.
        auto visor = [&](const char *role, Color col, double span, double bottom, double top, double lift) {
            auto face = [&](double u, double v) {
                double t = span * (2 * u - 1), k = std::pow(std::abs(t) / span, 5.);
                return point(t, mix(bottom + .024 * k, top - .018 * k, v) + .007 * std::cos(2 * t), lift);
            };
            net(m, role, col, 36, 6, face, [&](double u, double) { return out(span * (2 * u - 1)); });
        };
        visor(trim, black, 1.48, -.070, .035, .004);
        visor(trim, d.gp() ? 0x552248 : 0x114166, 1.405, -.06, .026, .006);
        visor(glass, white, 1.395, -.059, .023, .008);
        for (int s : {-1, 1}) {
            // Pivot washers, visor lock and diagonal return on each cheek.
            V p = headCentre + V{.146 * s, -.026, -.022};
            bar(m, black, p - X * (s * .004), p + X * (s * .013), .026, 20);
            bar(m, zinc, p + X * (s * .011), p + X * (s * .015), .017, 18);
            bar(m, graphite, p + X * (s * .014), p + X * (s * .016), .008, 6);
            auto band = [&](Color c, double y0, double y1, double w) {
                net(
                    m, trim, c, 26, 3,
                    [&](double u, double v) {
                        double a = mix(.22, pi, u);
                        return point(s * a, mix(y0, y1, smooth(u)) + .014 * std::sin(3 * a) + w * v, .004);
                    },
                    [&](double u, double) { return out(s * mix(.22, pi, u)); });
            };
            band(cap, -.127, -.061, .025);
            band(hi, -.102, -.036, .009);
            // Slotted chin vent and narrow upper intake.
            for (int j = 0; j < 3; j++) {
                V vent = point(s * (.125 + j * .079), -.084, .002);
                oval(m, carbon, vent, .004, .012, .0027, 8, 5);
            }
            V inlet = point(s * .46, .094, .001);
            oval(m, carbon, inlet, .019, .009, .011, 12, 6);
        }
        // Rear exhaust lip and low rubber seal.
        net(
            m, trim, cap, 24, 3,
            [&](double u, double v) {
                return point(mix(1.91, 4.373, u), mix(.027, .049, v), .002 + .011 * v);
            },
            [&](double u, double) { return out(mix(1.91, 4.373, u)); });
        net(
            m, trim, hi, 24, 2,
            [&](double u, double v) {
                return point(mix(1.91, 4.373, u), mix(.049, .052, v), .013 * (1 - v));
            },
            [&](double, double) { return Y; });
        for (int j = -1; j <= 1; j++) {
            V a = headCentre + V{.033 * j, .148, -.007};
            oval(m, j == 0 ? cap : hi, a, .011, .0022, .027, 10, 6);
        }
    }
    // A sleeve or boot follows a centreline with its wide part near the
    // proximal joint. Ellipsoids add the rounded shoulder, elbow and knee.
    void limb(Color col, V a, V b, double r0, double r1) {
        V t = (b - a).unit(), x = basis(t), y = t.cross(x);
        auto rad = [&](double u) { return x * std::cos(2 * pi * u) + y * std::sin(2 * pi * u); };
        net(
            m, trim, col, 14, 7,
            [&](double u, double v) {
                double r = mix(r0, r1, v) * (1 + .047 * std::sin(pi * v) + .022 * std::sin(6 * pi * v));
                return blend(a, b, v) + rad(u) * r;
            },
            [&](double u, double) { return rad(u); }, true);
    }
    void wheel(V hub, V up, V shaft) {
        const bool kart = d.kart();
        Color tape = d.gp() ? ice : gold;
        bar(m, metal, hub - shaft * .20, hub, .013, 14);
        bar(m, carbon, hub - shaft * .067, hub + shaft * .019, .035, 16);
        if (kart) {
            m.line(
                trim, black, .015, shaft, 48,
                [&](double u) {
                    return hub + X * (.153 * std::sin(u * 2 * pi)) + up * (.148 * std::cos(u * 2 * pi));
                },
                10);
            for (double a : {-1.47, 1.47, pi}) {
                V v = X * std::sin(a) + up * std::cos(a);
                m.box(trim, graphite, hub + v * .075, v * .073, shaft.cross(v) * .018, shaft * .006);
            }
            bar(m, tape, hub + up * .148 - X * .012, hub + up * .148 + X * .012, .016, 10);
        } else {
            m.box(trim, carbon, hub, X * .139, up * .074, shaft * .022);
            for (int s : {-1, 1}) {
                V o = hub + X * (s * .137);
                bar(m, black, o - up * .084, o + up * .084, .023, 12);
                m.box(trim, metal, o - shaft * .04, up * .063, X * .014, shaft * .005);
            }
        }
        V center = hub + shaft * .027 + up * (kart ? .029 : .01);
        m.box(trim, black, center, X * .063, up * .038, shaft * .009);
        m.box(trim, 0x12373e, center + shaft * .009, X * .047, up * .026, shaft * .002);
        for (int i = 0; i < 9; i++) {
            V light = center + shaft * .009 + X * (.012 * (i - 4)) + up * .031;
            bar(m, i < 6 ? ice : orange, light, light + shaft * .003, .0034, 6, i == 4 ? head : trim);
        }
        for (int i = 0; i < 5; i++)
            m.box(trim, i < 3 ? ice : 0x286069, center + shaft * .0116 + X * ((i - 2) * .014) + up * .009,
                  X * .005, up * .003, shaft * .0007);
    }
    void build() {
        const bool kart = d.kart();
        V hip = kart ? V{0, .178, .086} : V{0, .361, -.183};
        V shoulder = kart ? V{0, .563, .192} : headCentre + V{0, -.207, .059};
        V hub = kart ? V{0, .454, -.246} : V{0, d.eye - .285, -.415};
        V up = (Y - Z * (kart ? .59 : .19)).unit(), shaft = X.cross(up);
        V trunk = shoulder - hip;
        V back = X.cross(trunk.unit());
        pod(m, d.suit, blend(hip, shoulder, .535), X * .194, back * .128, trunk * .653, 24, 16, trim, 2.58);
        pod(m, d.key, shoulder - X * .001, X * .219, back * .114, trunk.unit() * .084, 22, 10, trim, 2.6);
        bar(m, carbon, shoulder, headCentre - Y * .109, .096, 20);
        bar(m, cream, headCentre - Y * .179, headCentre - Y * .158, .105, 22);
        if (kart) {
            // Follow the same superellipsoid as the suit, keeping the seams
            // and diagonal yoke in contact even on the reclined back.
            auto textile = [&](double t, double a, double lift) {
                XY f = profile(t, 2.58), q = profile(a, 2.58);
                return blend(hip, shoulder, .535) +
                       (X * ((.194 + lift) * f.x) + back * ((.128 + lift) * f.y)) * q.x +
                       trunk * (.653 * q.y);
            };
            for (int s : {-1, 1}) {
                auto band = [&](Color col, double y, double w) {
                    m.patch(trim, col, 22, 3, back * s, [&](double u, double v) {
                        return textile(s * mix(.473, 2.67, u), y + w * v + .15 * std::abs(2 * u - 1),
                                       .0022);
                    });
                };
                band(cream, .39, .046);
                band(d.stripe, .435, .127);
                m.line(
                    trim, 0x4d5e72, .003, X, 22,
                    [&](double u) { return textile(-pi * .5, mix(-.99, .782, u), .0015); }, 6);
            }
        }
        for (int s : {-1, 1}) {
            V joint = shoulder + X * (s * .175),
              elbow = kart ? V{.244 * s, .391, .012} : V{.186 * s, d.eye - .382, -.151};
            V hand = hub + X * (kart ? .149 : .137) * s + up * .013;
            oval(m, d.suit, joint, .076, .076, .084, 16, 9);
            limb(d.suit, joint, elbow, .074, .058);
            oval(m, d.suit, elbow, .061, .06, .063);
            limb(d.suit, elbow, hand, .061, .046);
            V band = (elbow - joint).unit();
            for (int j : {0, 1}) {
                V a = blend(joint, elbow, .23 + j * .18);
                bar(m, j ? cream : d.stripe, a, a + band * (j ? .009 : .036), .075 - j * .002, 16);
            }
            V wrist = blend(elbow, hand, .746);
            bar(m, d.stripe, wrist, blend(elbow, hand, .84), .054, 14);
            bar(m, cream, blend(elbow, hand, .84), blend(elbow, hand, .88), .053, 16);
            Color glove = kart ? gold : (d.gp() ? cream : orange);
            pod(m, glove, hand, X * .039, up * .055, shaft * .046, 14, 8, trim, 2.6);
            for (int j = 0; j < 4; j++) {
                V finger = hand + up * ((j - 1.5) * .019) - shaft * .031;
                pod(m, glove, finger, X * .032, up * .0107, shaft * .018, 8, 5);
            }
            pod(m, black, hand - X * (s * .029) + shaft * .018, X * .018, up * .027, shaft * .020, 10, 6);
            // Epaulettes and broad woven harness run over the chest and
            // disappear inside the lower seat shell.
            m.line(
                trim, d.stripe, .008, X, 14,
                [&](double u) {
                    return bez(joint + X * (s * .039) + back * .055, joint + Y * .098,
                               joint + Y * .086 - back * .085, joint - Y * .091 - back * .077, u);
                },
                6);
            if (!kart) {
                auto strap = [&](double u, double v) {
                    return quad(shoulder + back * .053 + Y * .007, shoulder - back * .17 + Y * .15,
                                hip - back * .129 + Y * .071, u) +
                           X * (s * (mix(.126, .069, u) + .021 * (2 * v - 1)));
                };
                m.patch(trim, 0x2c3242, 14, 2, -back, strap);
            }
            if (kart) {
                V thigh = hip + X * (s * .105), knee{.157 * s, .327, -.198}, ankle{.211 * s, .151, -.541};
                oval(m, d.suit, thigh, .088, .096, .088);
                limb(d.suit, thigh, knee, .087, .073);
                oval(m, d.suit, knee, .079, .075, .084);
                limb(d.suit, knee, ankle, .071, .047);
                auto seam = [&](double u) { return blend(knee, ankle, u) + X * (s * mix(.073, .043, u)); };
                m.line(trim, d.stripe, .006, Y, 6, seam);
                V shoe = ankle + V{0, .033, -.055};
                pod(m, black, shoe, X * .055, (Y + Z * .48) * .047, (Y * .52 - Z) * .107, 14, 10, trim,
                    2.6);
                pod(m, d.stripe, shoe + V{0, .036, -.046}, X * .054, (Y + Z * .48) * .039,
                    (Y * .52 - Z) * .049, 12, 7);
                bar(m, cream, ankle, blend(ankle, knee, .079), .049, 12);
            }
        }
        wheel(hub, up, shaft);
        helmet();
    }
};
} // namespace touge::openwheel
