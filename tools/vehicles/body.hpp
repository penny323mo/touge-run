#pragma once
#include "designs.hpp"

namespace touge {
struct Coachwork {
    const Design &d;
    Mesh shell;
    explicit Coachwork(const Design &design) : d(design) {}
    // A continuous lower body with real clearances. The centre of each
    // wheel is open through to a dark recessed wheel well.
    void lower() {
        auto &m = shell;
        const double h = d.half(), a = d.arch(), hub = d.hub(), b = d.base();
        // Use identical boundary samples on deck, wings and bumpers. Cosine
        // spacing keeps enough resolution around the wrapped bumper corners.
        auto lateral = [](double u) { return -std::cos(pi * u); };
        auto deck = [&](double from, double to, int spans, bool overArch = false) {
            m.patch(paint, white, spans, 48, Y, [&](double u, double v) {
                double station = overArch ? .5 - .5 * std::cos(u * pi) : u;
                return d.top(mix(from, to, station), lateral(v));
            });
        };
        deck(-h, -hub - a, 13);
        deck(-hub - a, -hub + a, 40, true);
        deck(-hub + a, hub - a, 40);
        deck(hub - a, hub + a, 40, true);
        deck(hub + a, h, 13);
        for (int s : {-1, 1}) {
            V n = X * s;
            auto wall = [&](double z0, double z1, int rows) {
                m.patch(paint, white, rows, 16, n, [&](double u, double v) {
                    double z = mix(z0, z1, u), minY = d.sill(z);
                    return d.flank(z, mix(minY, d.crown(z, 1), v), s);
                });
            };
            wall(-h, -hub - a, 13);
            wall(-hub + a, hub - a, 40);
            wall(hub + a, h, 13);
            for (double wheelZ : {-hub, hub}) {
                // A circular lip blends into the shoulder above each tyre.
                auto arch = [&](double t, double r, double out) {
                    double z = wheelZ - r * std::cos(pi * t), y = d.tyre + r * std::sin(pi * t);
                    return d.flank(z, y, s, out);
                };
                m.patch(paint, white, 40, 11, n, [&](double u, double v) {
                    auto z = wheelZ - a * std::cos(u * pi);
                    double y = mix(d.tyre + a * std::sin(u * pi), d.crown(z, 1), v);
                    return d.flank(z, y, s);
                });
                m.patch(paint, white, 40, 3, n, [&](double u, double v) {
                    return arch(u, a + .038 * v, .004 + .012 * (1 - v * v));
                });
                m.patch(trim, seal, 40, 2, n,
                        [&](double u, double v) { return arch(u, a - .013 * v, .013 - .055 * v); });
                m.patch(trim, seal, 40, 2, -Y,
                        [&](double u, double v) { return arch(u, a, .001 - v * .382); });
                for (int k : {-1, 1}) {
                    double z = wheelZ + k * a;
                    m.patch(trim, seal, 3, 2, -Z * k, [&](double u, double v) {
                        return d.flank(z, mix(b, d.tyre, u), s, .01 - v * .373);
                    });
                    m.patch(paint, white, 3, 2, n, [&](double u, double v) {
                        return d.flank(z + k * .038 * v, mix(b, d.tyre, u), s, .016 - .012 * v);
                    });
                }
                // Close the inner face above the hub. Otherwise the road
                // on the far side of the car shows through the arch at lock.
                m.patch(trim, seal, 40, 2, n, [&](double u, double v) {
                    double z = wheelZ - a * std::cos(pi * u);
                    double y = mix(b, d.tyre + a * std::sin(pi * u), v);
                    return n * (d.centerX() - .183) + Y * y + Z * z;
                });
                // The calliper is chassis-mounted, behind the moving rim.
                auto bellHousing =
                    n * (d.centerX() + d.halfTyre * .425) + Y * (d.tyre + .021) + Z * (wheelZ + .149);
                m.box(trim, d.type == Type::Hyper ? 0xca9233 : 0xa11f18, bellHousing, X * .011, Y * .062,
                      Z * .036);
                for (int end : {-1, 1})
                    m.box(trim, d.type == Type::Hyper ? 0xe5ab39 : 0xc32e1a,
                          bellHousing + Y * (.066 * end) - Z * .007, X * .009, Y * .028,
                          Z * .027 - Y * (.01 * end));
                m.box(trim, 0xe67b52, bellHousing + n * .012, X * .001, Y * .035, Z * .005);
            }
            // Pressed shoulder / body feature line. Follow the arch line at each end.
            for (int end : {-1, 1}) {
                double z0 = double(end) * (hub + a), z1 = double(end) * h;
                m.patch(trim, graphite, 12, 1, n, [&](double u, double v) {
                    double z = mix(z0, z1, u);
                    return d.flank(z, d.sill(z) + .002 + .054 * v, s, .012);
                });
            }
            for (double z : {-hub, hub}) {
                m.line(trim, seal, .006, n, 28, [&](double t) {
                    auto a0 = t * pi;
                    return d.flank(z + a * std::cos(a0), d.tyre + a * std::sin(a0), s, .016);
                });
            }
        }
        // Front and rear panels share the deck and sill profiles.
        for (int k : {-1, 1}) {
            m.patch(paint, white, 48, 16, Z * k, [&](double u, double v) {
                auto x = lateral(u);
                return d.end(k, x, mix(b + .023, d.crown(k * h, std::abs(x)), v));
            });
        }
        m.box(trim, seal, Y * (b + .036), X * (d.width * .5 - .305), Y * .018, Z * (h - .13));
        for (int s : {-1, 1}) {
            // The shut line starts at the black sill seal, rolls over
            // the paint and only then follows the door pressing. Make a
            // continuous radius at the bottom instead of square corners.
            double rear = d.type == Type::Hyper   ? .483
                          : d.type == Type::Hatch ? .486
                                                  : (d.type == Type::Tourer ? .759 : .614);
            double shut = d.fourDoors() ? .103 : rear;
            double front = std::max(d.frontFoot + .169, -hub + a + .048);
            double rearCut = hub - a - .028;
            auto edge = [&](double z0, double zw, double lean) {
                double floor = b + .105;
                auto seam = [&](double t) {
                    double z1 = mix(zw, z0, smooth(t / .245));
                    if (t < .245) {
                        double alpha = t / .245;
                        double l = d.halfBase / (d.widthAt(zw) * .972);
                        auto p = d.top(z1, s * mix(l, 1, alpha));
                        return p + Y * (.0025 * (1 - alpha)) + X * (.0025 * s * alpha);
                    }
                    double a = (t - .245) / .755;
                    double z = z0 + lean * (.5 * a + .5 * smooth(a));
                    double y = mix(d.crown(z, 1), floor, a);
                    return d.flank(z, y, s, .0052);
                };
                m.line(trim, 0x232328, .0045, X, 36, seam);
            };
            auto toe = front + .034, back = shut - .084;
            edge(front, d.frontFoot + .207, .034);
            edge(shut, shut, -.084);
            if (d.fourDoors()) {
                rearCut -= .017;
                edge(rearCut, 1.039, -.101);
                back = rearCut - .101;
            }
            m.line(trim, 0x15171b, .004, X, 32,
                   [&](double v) { return d.flank(mix(toe, back, v), b + .105, s, .005); });
            for (int j = 0; j < (d.fourDoors() ? 2 : 1); j++) {
                double z = (j == 0 ? shut : rearCut) - .152;
                double y = d.crown(z, 1) - .067;
                V pt = d.flank(z, y, s, .004);
                V fwd = (d.flank(z + .075, y, s) - d.flank(z - .075, y, s)).unit();
                auto face = [&](double u, double v) {
                    double t = 2 * u - 1;
                    return pt + fwd * (.089 * t) +
                           Y * ((2 * v - 1) * .017 * std::sqrt(std::max(0., 1 - std::pow(t, 6)))) +
                           X * (s * .011 * (1 - t * t));
                };
                m.patch(trim, seal, 12, 3, X * s, face);
                m.patch(d.fourDoors() ? paint : trim, d.fourDoors() ? white : metal, 12, 3, X * s,
                        [&](double u, double v) {
                            return face(.064 + .872 * u, .32 + .529 * v) +
                                   X * (s * (.003 + .006 * std::sin(v * pi)));
                        });
            }
            if (d.type == Type::Coupe) {
                // Fixed gill behind the front tyre. Follow the face, not the bounding box.
                const auto start = front + .024;
                constexpr double length = .202;
                m.patch(trim, seal, 14, 3, X * s, [&](double u, double v) {
                    return d.flank(start + length * u, .548 + .036 * u + (.108 - .094 * u) * v, s, .009);
                });
                m.line(trim, metal, .008, X, 13,
                       [&](double u) { return d.flank(start + length * u, .608 - .019 * u, s, .015); });
            }
            // Mirrored shut line on the two edges of the bonnet.
            m.line(trim, seal, .0045, Y, 33, [&](double u) {
                return d.top(mix(-h + .035, d.frontFoot + .115, u), s * (.602 + .091 * u)) + Y * .004;
            });
        }
    }

    // Side window and windscreen patches use the same four curves at
    // their edges. The windscreen and rear glass have their own rake.
    V roof(double u, double t) const {
        double z = mix(d.frontBrow, d.rearBrow, u);
        double w = d.halfRoof * (1 - .044 * sq(2 * u - 1));
        double bow = d.type == Type::Hatch ? .036 + .026 * u : (d.fourDoors() ? .058 : .043);
        if (d.type == Type::Tourer)
            bow = .026 + .042 * u;
        return {t * w, d.roofHeight - bow * sq(2 * u - 1) - .034 * t * t - .017 * std::pow(t, 10),
                z + (.065 - .121 * u) * t * t};
    }
    V foot(int k, double t) const {
        double z = (k < 0 ? d.frontFoot : d.rearFoot) - k * .158 * t * t;
        double x = t * d.halfBase;
        auto p = d.top(z, x / (d.widthAt(z) * .972));
        p.y -= .003;
        return p;
    }
    V screen(int k, double t, double v) const {
        auto lo = foot(k, t), hi = roof(k < 0 ? 0 : 1, t);
        auto p = blend(lo, hi, v);
        double bow = d.type == Type::Hatch && k == 1 ? .018 : (d.type == Type::Muscle ? .028 : .047);
        p.y += bow * std::sin(pi * v) * (.65 + .45 * v);
        p.z += k * (d.type == Type::Muscle ? .016 : .031) * std::sin(pi * v);
        return p;
    }
    V window(int s, double u, double v) const {
        auto f = screen(-1, s, v), r = screen(1, s, v);
        V p = blend(f, r, u);
        auto top = roof(u, s);
        auto chord = blend(roof(0, s), roof(1, s), u);
        p = p + (top - chord) * v;
        double z = mix(d.frontFoot + .158, d.rearFoot - .158, u);
        V sill = d.top(z, s * d.halfBase / (d.widthAt(z) * .972));
        V line = blend(foot(-1, s), foot(1, s), u);
        p = p + (sill - Y * .003 - line) * (1 - v);
        p.x += s * .027 * std::sin(pi * u) * std::sin(pi * v);
        return p;
    }
    // Visible through the windscreen from outside, never used as a
    // first-person cockpit. The dark parcel shelf covers the closed deck.
    // Everything is baked into the existing trim surface.
    void cockpit() {
        auto &m = shell;
        auto shelf = [&](double u, double v) {
            double t = (u * 2 - 1) * .991;
            double z = mix(d.frontFoot + .158 * t * t + .014, d.rearFoot - .158 * t * t - .014, v);
            return d.top(z, t * d.halfBase / (d.widthAt(z) * .972)) + Y * .013;
        };
        m.patch(trim, 0x11141b, 24, 24, Y, shelf);
        const double seat = d.fourDoors() ? .396 : .597;
        const double back = mix(d.frontBrow, d.rearBrow, seat);
        const double centre = d.halfBase * .467;
        const double deck = d.deck(back);
        const double high = d.roofHeight - .127;
        const bool sport = d.type == Type::Hyper || d.type == Type::Coupe || d.type == Type::Hatch;
        auto backrest = [&](double u, double v, double s) {
            double t = 2 * u - 1;
            double w = .188 + .019 * std::sin(v * pi) - .029 * v;
            return V{centre * s + w * t, mix(deck - .062, high - .059 - .04 * t * t, v),
                     back + .077 * v - .103 * t * t};
        };
        for (int s : {-1, 1}) {
            m.patch(trim, 0x282d34, 12, 7, -Z, [&](double u, double v) { return backrest(u, v, s); });
            m.patch(trim, 0x14181c, 12, 7, Z, [&](double u, double v) {
                return backrest(u, v, s) + Z * (.054 + .065 * sq(2 * u - 1));
            });
            for (int side : {-1, 1}) {
                m.patch(trim, sport ? 0x563331 : 0x242931, 5, 9, X * side, [&](double u, double v) {
                    auto p = backrest(side == 1 ? 1. : 0., v, s);
                    return p + X * (side * .027 * std::sin(pi * u)) + Z * (.119 * u);
                });
                m.line(trim, 0x71787d, .004, Z, 7,
                       [&](double t) { return backrest(.5 + side * .356, t, s) - Z * .004; });
            }
            auto p = backrest(.5, 1, s) + Y * .037 + Z * .011;
            m.patch(trim, 0x30343a, 18, 10, Y, [&](double u, double v) {
                double a = u * 2 * pi, b = mix(.02, pi - .02, v);
                return p + X * (.105 * std::sin(b) * std::cos(a)) + Y * (.065 * std::cos(b)) +
                       Z * (.06 * std::sin(b) * std::sin(a));
            });
            m.patch(trim, 0x343942, 12, 2, Y, [&](double u, double v) {
                return backrest(u, 1, s) + Z * ((.054 + .065 * sq(2 * u - 1)) * v);
            });
        }
        m.patch(trim, 0x23282d, 22, 8, Y, [&](double u, double v) {
            double t = 2 * u - 1;
            auto p = shelf(.5 + .448 * t, .044 + .127 * v);
            return p + Y * (.057 * std::sin(pi * v) + .01);
        });
        auto p = shelf(.733, .237) + Y * .035;
        Points wheel;
        for (int i = 0; i <= 28; i++) {
            double a = i * pi / 14;
            wheel.push_back(p + X * (.164 * std::cos(a)) + (Y + Z * .32) * (.153 * std::sin(a)));
        }
        m.tube(trim, 0x191c22, wheel, .016, Z, 7);
        m.box(trim, 0x33373e, p, X * .096, Y * .031, Z * .02);
        auto rearview = screen(-1, 0, .84) + Z * .098;
        m.box(trim, 0x101217, rearview, X * .104, Y * .026, Z * .023);
        m.box(trim, 0x1a1b1f, rearview + Y * .031, X * .01, Y * .038, Z * .012);
    }
    void cabin() {
        cockpit();
        auto &m = shell;
        bool carbon = d.type == Type::Coupe || d.type == Type::Hyper || d.type == Type::Hatch ||
                      d.type == Type::Tourer;
        m.patch(carbon ? trim : paint, carbon ? 0x151a22 : white, 20, 24, Y,
                [&](double u, double v) { return roof(u, 2 * v - 1); });
        for (int k : {-1, 1}) {
            auto normal = Y + Z * k;
            const double pillar = k < 0                    ? .921
                                  : d.type == Type::Hatch  ? .865
                                  : d.type == Type::Tourer ? .898
                                                           : .817;
            auto pane = [&](double l, double r, const char *role, Color tint, int n) {
                m.patch(role, tint, n, 14, normal,
                        [&](double u, double v) { return screen(k, mix(l, r, u), v); });
            };
            pane(-pillar, pillar, glass, white, 24);
            for (int s : {-1, 1}) {
                pane(pillar * s, s, paint, white, 4);
                m.line(trim, seal, .011, normal, 16, [&](double v) { return screen(k, pillar * s, v); });
                m.line(trim, seal, .0065, normal, 16, [&](double v) { return screen(k, s, v); });
            }
            for (double v : {.047, .984}) {
                m.line(trim, seal, .011, normal, 30,
                       [&](double u) { return screen(k, pillar * (2 * u - 1), v); });
            }
            if (k == 1) {
                // The high brake lamp is independently legible at chase distance.
                double position = d.type == Type::Hatch ? .874 : .114;
                auto p = screen(1, 0, position);
                auto tangent = (screen(1, 0, position + .086) - p).unit();
                m.box(trim, seal, p + normal * .006, X * .241, tangent * .028, normal * .007);
                m.box(stop, white, p + normal * .014, X * .196, tangent * .011, normal * .005);
            }
        }
        for (int s : {-1, 1}) {
            V n = X * s;
            // Vary the daylight opening in two dimensions. The canted
            // quarter pane meets the rear pillar with a curved, rising
            // bottom return. A fixed-width B post lines up with the door.
            const bool hatch = d.type == Type::Hatch, saloon = d.type == Type::Sedan;
            const bool longGT = d.type == Type::Tourer;
            auto frontPost = [](double v) {
                return .037 + .022 * std::pow(v, 6) + .014 * std::pow(1 - v, 7);
            };
            auto rearPost = [&](double v) {
                // An uninterrupted, tapering daylight opening under the
                // extended roof. Sweep the bottom of the return forwards.
                if (longGT)
                    return .904 - .111 * v - .064 * std::pow(v, 7) - .134 * std::pow(1 - v, 6);
                // Stop the small quarter pane over the axle. The return at
                // its foot leaves a painted haunch rather than a third pane.
                if (hatch)
                    return .824 - .100 * v - .086 * std::pow(v, 5) - .165 * std::pow(1 - v, 8);
                double q = saloon ? .898 : (d.type == Type::Muscle ? .828 : .854);
                double back = saloon ? .072 : d.type == Type::Muscle ? .122 : .158;
                return q - back * v * v - .048 * std::pow(v, 11) - .038 * std::pow(1 - v, 10);
            };
            auto glassLine = [&](double u, double v) {
                return window(s, mix(frontPost(v), rearPost(v), u), v);
            };
            m.patch(paint, white, 4, 18, n,
                    [&](double u, double v) { return window(s, frontPost(v) * u, v); });
            m.patch(glass, white, 32, 18, n, glassLine);
            m.patch(longGT ? trim : paint, longGT ? 0x151b22 : white, 11, 18, n,
                    [&](double u, double v) { return window(s, mix(rearPost(v), 1., u), v); });
            if (longGT) {
                // Satin surround continues over the dark sail. The accent
                // returns into the sill in a single arc behind the seats.
                m.line(trim, silver, .0085, n, 28, [&](double v) { return glassLine(1., v) + n * .016; });
                m.line(trim, silver, .0065, n, 36, [&](double u) { return glassLine(u, .968) + n * .016; });
                m.patch(paint, white, 5, 18, n, [&](double u, double v) {
                    return window(s, 1. - u * (.175 * std::pow(1. - v, 3) + .038), v) + n * .003;
                });
            }
            for (double u : {0., 1.})
                m.line(trim, seal, .01, n, 18, [&](double v) { return glassLine(u, v) + n * .003; });
            if (d.fourDoors() || d.type == Type::Coupe || hatch) {
                double mid = hatch ? .486 : d.fourDoors() ? .103 : .614;
                auto post = [&](double v, double u) {
                    double z = mid + (hatch ? -.078 : d.fourDoors() ? .053 : -.017) * v;
                    auto l = screen(-1, s, v), r = screen(1, s, v);
                    double t = (z - l.z + u * (hatch ? .031 : d.fourDoors() ? .044 : .014)) / (r.z - l.z);
                    t = std::min(t, rearPost(v));
                    return window(s, t, v) + n * .006;
                };
                m.patch(trim, 0x111419, 3, 16, n, [&](double u, double v) { return post(v, 2 * u - 1); });
                m.line(trim, seal, .004, X, 16, [&](double v) { return post(v, -.95); });
            }
            for (double v : {.03, .972})
                m.line(trim, seal, .012, n, 32, [&](double u) { return glassLine(u, v) + n * .007; });
            m.line(trim, (saloon || d.type == Type::Tourer) ? silver : graphite, .005, n, 32,
                   [&](double u) { return glassLine(u, .036) + n * .016; });
            m.line(trim, graphite, .005, Y, 23, [&](double u) { return roof(u, s * .963) + Y * .004; });
            // Stalk, painted mirror cap and recessed reflective rear surface.
            V start = window(s, .091, .097), c = start + Y * .063 - Z * .041;
            c.x = s * (d.width * .5 + .005);
            m.tube(trim, graphite, {start - n * .031, start + n * .036 + Y * .006, c - n * .041}, .024, Z,
                   8);
            m.patch((d.type == Type::Hyper || d.type == Type::Hatch || d.type == Type::Muscle) ? trim
                                                                                               : paint,
                    d.type == Type::Hatch    ? 0x242931
                    : d.type == Type::Hyper  ? 0xd38e3c
                    : d.type == Type::Muscle ? 0x1a1d20
                                             : white,
                    14, 8, -Z, [&](double u, double v) {
                        double ang = mix(.028, pi - .028, v);
                        return c + X * (.107 * std::cos(pi * u) * std::sin(ang)) +
                               Y * (.057 * std::cos(ang)) - Z * (.093 * std::sin(pi * u) * std::sin(ang));
                    });
            m.ring(trim, seal, c, c, X * .105, Y * .056, 1, 0, 18);
            m.ring(trim, 0x53677e, c + Z * .004, c + Z * .004, X * .097, Y * .046, 1, 0, 18);
            m.line(trim, 0x292d32, .007, Y, 14, [&](double u) {
                return c - X * (.107 * std::cos(pi * u)) - Y * .015 - Z * (.092 * std::sin(pi * u));
            });
        }
    }
};
} // namespace touge
