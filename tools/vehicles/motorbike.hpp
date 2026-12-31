#pragma once
#include "mesh.hpp"
#include "occlusion.hpp"
#include <filesystem>

namespace touge {
// MOTO R. The rider, forks, calipers and rear sets stay on the chassis.
// Each wheel is authored around its own axle. Positive Z is aft.
struct Motorbike {
    static constexpr double radius = .308, halfBase = .715, crown = .082;
    static constexpr Color ink = 0x091220, night = 0x132139, dusk = 0x26354c, slate = 0x43536b,
                           ceramic = 0xe7e9df, ice = 0x9edfd6, orange = 0xff4b17, hot = 0xf62816,
                           sun = 0xffb62b, flax = 0xf7cc70, brass = 0xcb9251, bronze = 0x87552c,
                           titanium = 0x81929e, nickel = 0xd5dbe1, sole = 0x10141d, rib = 0x363d4a;

    Mesh body, front, rear;

    // Cubic interpolation with zero tangent at a reversal. This keeps
    // panel bounds and cross-section maxima exactly on their stations.
    static double curve(const std::vector<double> &v, double u) {
        double t = clamp(u) * (v.size() - 1);
        size_t i = std::min(size_t(t), v.size() - 2);
        double x = t - i, a = v[i], b = v[i + 1], d = b - a;
        auto slope = [](double p, double q) { return p * q > 0 ? 2 * p * q / (p + q) : 0.; };
        double da = i ? slope(a - v[i - 1], d) : d;
        double db = i + 2 < v.size() ? slope(d, v[i + 2] - b) : d;
        return a + smooth(x) * d + x * (1 - x) * ((1 - x) * da - x * db);
    }

    static V arc(V a, V b, V c, double t) { return blend(blend(a, b, t), blend(b, c, t), t); }

    static Color tint(Color a, Color b, double f) {
        Color out = 0;
        for (int bit : {16, 8, 0})
            out |= Color(std::lround(mix((a >> bit) & 255, (b >> bit) & 255, clamp(f)))) << bit;
        return out;
    }

    // Each station has a centre and two perpendicular half-dimensions.
    // A gentle third harmonic rounds the flat faces without hard seams.
    struct Sections {
        std::vector<double> z, x, bottom, top, lateral;
        double fullness;
        struct Row {
            double nz, width, low, high, side = 0;
        };
        Sections(std::initializer_list<Row> rows, double f = .12) : fullness(f) {
            for (auto p : rows) {
                z.push_back(p.nz);
                x.push_back(p.width);
                bottom.push_back(p.low);
                top.push_back(p.high);
                lateral.push_back(p.side);
            }
        }
        V centre(double u) const {
            return {curve(lateral, u), .5 * (curve(bottom, u) + curve(top, u)), curve(z, u)};
        }
        V at(double u, double ang, double extra = 0.) const {
            double c = std::cos(ang), s = std::sin(ang);
            V p = centre(u);
            return p + X * ((curve(x, u) + extra) * c * (1 + fullness * s * s)) +
                   Y * ((curve(top, u) - p.y + extra) * s * (1 + fullness * c * c));
        }
    };

    // A continuous parametric sleeve. Work in a periodic frame for the
    // circumferential derivative so the closure does not pick up a seam.
    template <class Fn, class Centre>
    static void sleeve(Mesh &m, const char *mat, Color col, int along, int around, Fn at, Centre centre,
                       bool capped = true, double start = 0., double end = 1.) {
        auto &g = m.groups[mat];
        auto first = uint32_t(g.verts.size());
        for (int i = 0; i <= along; ++i) {
            double u = mix(start, end, double(i) / along);
            for (int j = 0; j < around; ++j) {
                double ang = 2 * pi * j / around;
                V p = at(u, ang);
                V du = at(std::min(1., u + .0001), ang) - at(std::max(0., u - .0001), ang);
                V dv = at(u, ang + .0001) - at(u, ang - .0001);
                V n = dv.unit().cross(du.unit()).unit();
                if (n.dot(p - centre(u)) < 0)
                    n = -n;
                g.verts.push_back({p, n, col, {}});
                if (i && j) {
                    auto k = uint32_t(g.verts.size() - 1);
                    g.tri(k - around - 1, k - 1, k);
                    g.tri(k - around - 1, k - around, k);
                }
            }
            if (i) {
                auto k = first + i * around;
                g.tri(k - 1, k + around - 1, k);
                g.tri(k - 1, k - around, k);
            }
        }
        if (!capped)
            return;
        for (int side : {-1, 1}) {
            double u = side < 0 ? start : end;
            V p = centre(u);
            V n = (at(u, 0) - p).cross(at(u, pi / 2) - p).unit();
            if (n.dot(centre(end) - centre(start)) * side < 0)
                n = -n;
            auto k = uint32_t(g.verts.size());
            g.verts.push_back({p, n, col, {}});
            for (int i = 0; i < around; ++i)
                g.verts.push_back({at(u, 2 * pi * i / around), n, col, {}});
            for (int i = 0; i < around; ++i)
                g.tri(k, k + 1 + i, k + 1 + (i + 1) % around);
        }
    }

    static void shell(Mesh &m, const Sections &section, const char *mat, Color col, int steps, int sides) {
        sleeve(
            m, mat, col, steps, sides, [&](double u, double a) { return section.at(u, a); },
            [&](double u) { return section.centre(u); });
    }

    // Smooth armour inserts and cushions. The two poles share the same
    // positions on every meridian, with all normals pointing along C.
    static void oval(Mesh &m, const char *mat, Color col, V p, V a, V b, V c, int n = 14, int bands = 8) {
        auto &g = m.groups[mat];
        auto first = uint32_t(g.verts.size());
        for (int j = 0; j <= bands; ++j) {
            double l = pi * (double(j) / bands - .5), r = std::cos(l);
            for (int i = 0; i < n; ++i) {
                double ang = 2 * pi * i / n;
                double x = r * std::cos(ang), y = r * std::sin(ang), z = std::sin(l);
                V v = p + a * x + b * y + c * z;
                V normal = (a * (x / a.dot(a)) + b * (y / b.dot(b)) + c * (z / c.dot(c))).unit();
                g.verts.push_back({v, normal, col, {}});
            }
            if (j) {
                for (int i = 0; i < n; ++i) {
                    auto a0 = first + j * n + i, a1 = first + j * n + (i + 1) % n;
                    g.tri(a0 - n, a1 - n, a1);
                    g.tri(a0 - n, a1, a0);
                }
            }
        }
    }

    static void shaft(Mesh &m, const char *mat, Color col, V p, V q, double r, int n = 12,
                      double scale = 1., bool caps = true) {
        V t = (q - p).unit();
        V a = t.cross(std::abs(t.y) > .95 ? Z : Y).unit() * r, b = t.cross(a);
        m.ring(mat, col, p, q, a, b, 1, scale, n);
        if (caps) {
            m.ring(mat, col, p, p, a, -b, 0, 1, n);
            m.ring(mat, col, q, q, a, b, 0, scale, n);
        }
    }

    void rod(Color col, V p, V q, double r, int n = 12) { shaft(body, trim, col, p, q, r, n); }
    void dot(Color col, V p, V axis, double r, int n = 8) { rod(col, p, p + axis.unit() * .003, r, n); }
    void pad(Color col, V p, V size, int n = 14, int bands = 8) {
        oval(body, trim, col, p, X * size.x, Y * size.y, Z * size.z, n, bands);
    }

    // Narrow curved graphics and aero lips between two traced edges.
    template <class Fn> void band(const char *mat, Color c, V n, int segs, Fn at, int across = 1) {
        body.patch(mat, c, segs, across, n, at);
    }

    // Stencilled slanted 16, mapped onto the actual panel in metres.
    // Each stroke is a quad. There is no font or texture dependency.
    template <class Fn> void number(V normal, Color col, Fn at) {
        auto stroke = [&](double y0, double y1, double left, double right, double l1, double r1) {
            int nu = std::max(2, int(std::ceil(std::max(right - left, r1 - l1) * 12)));
            int nv = std::max(2, int(std::ceil((y1 - y0) * 19)));
            body.patch(trim, col, nu, nv, normal, [&](double u, double v) {
                double x = mix(mix(left, right, u), mix(l1, r1, u), v);
                double y = mix(y0, y1, v);
                return at(x + y * .105, y);
            });
        };
        stroke(0, 1, .108, .278, .108, .278);
        stroke(.678, .794, -.025, -.024, -.025, .108);
        stroke(.794, .883, -.025, .108, -.025, .108);
        stroke(.883, 1, -.025, .108, .107, .108);
        stroke(.000, .106, .462, .786, .353, .894);
        stroke(.106, .193, .353, .894, .353, .894);
        stroke(.193, .401, .353, .520, .353, .520);
        stroke(.193, .401, .727, .894, .727, .894);
        stroke(.401, .471, .353, .894, .353, .894);
        stroke(.471, .583, .353, .894, .353, .785);
        stroke(.583, .810, .353, .520, .353, .520);
        stroke(.810, .887, .353, .894, .353, .894);
        stroke(.887, 1.00, .353, .894, .462, .894);
    }

    // Both tyres share the same 82 mm crown through the entire lean
    // envelope. Their sidewall profiles, rims, brakes and hubs differ.
    static Mesh racingWheel(bool forward) {
        Mesh m;
        const double lip = forward ? .050 : .078;
        auto &g = m.groups[rubber];
        constexpr int n = 72;
        auto row = [&](double x, double r, double nx, double nr, Color col, bool join) {
            auto k = uint32_t(g.verts.size());
            for (int i = 0; i < n; ++i) {
                double t = 2 * pi * i / n;
                V radial = Y * std::cos(t) + Z * std::sin(t);
                g.verts.push_back({X * x + radial * r, (X * nx + radial * nr).unit(), col, {}});
            }
            if (!join)
                return;
            for (int i = 0; i < n; ++i) {
                auto a = k + i, b = k + (i + 1) % n;
                g.tri(a - n, a, b);
                g.tri(a - n, b - n, b);
            }
        };
        for (int i = -8; i <= 8; ++i) {
            double a = 1.0 * i / 8;
            double v = std::abs(a);
            Color c = tint(0x292c32, 0x181b21, v * v);
            row(crown * std::sin(a), radius - crown + crown * std::cos(a), std::sin(a), std::cos(a), c,
                i != -8);
        }
        for (int s : {-1, 1}) {
            row(s * crown * std::sin(1.), radius - crown + crown * std::cos(1.), s * std::sin(1.),
                std::cos(1.), 0x181b21, false);
            if (forward) {
                row(s * .070, .254, s, 0, 0x1c1e23, true);
                row(s * .067, .237, s, -.25, 0x16191e, true);
            } else {
                row(s * .083, .249, s * .84, .54, 0x22252b, true);
                row(s * .092, .233, s * .95, .32, 0x171a20, true);
                row(s * .092, .224, s, -.45, 0x17191e, true);
            }
            row(s * lip, .213, s, -.7, 0x14171c, true);

            // Rolled flanges, pinstripe and anodised rim grooves.
            auto circle = [&](Color col, double x0, double r0, double x1, double r1) {
                m.ring(alloy, col, X * (s * x0), X * (s * x1), Y, Z * s, r0, r1, n);
            };
            circle(dusk, lip + .002, .218, lip + .002, .195);
            circle(brass, lip + .0028, .214, lip + .0028, .2085);
            circle(0xedd093, lip + .0029, .216, lip + .0029, .214);
            circle(0x414953, lip + .002, .195, lip - .013, .188);
            circle(0x273445, lip - .013, .188, 0., .188);

            // Forked, swept spokes with a bright arris at the edge.
            for (int k = 0; k < 5; ++k) {
                double theta = pi * 2 * k / 5;
                auto ray = [&](double a) { return Y * std::cos(theta + a) + Z * std::sin(theta + a); };
                for (int arm : {-1, 1}) {
                    auto one = [&](double u, double v, double back) {
                        double offset = mix(.035, .25, smooth(u)) * arm + .14 * u;
                        double r = mix(.028, .196, u);
                        return X * (s * (mix(.025, lip - .014, u) - .012 * back)) +
                               ray(offset + (v - .5) * mix(.024, .017, u) / r) * r;
                    };
                    m.patch(alloy, 0xb48a50, 6, 2, X * s,
                            [&](double u, double v) { return one(u, v, 0.); });
                    for (int e : {0, 1})
                        m.patch(alloy, e == 0 ? 0x634528 : 0x87633b, 6, 1, ray(1.57) * (e ? 1 : -1),
                                [&](double u, double v) { return one(u, e, v); });
                }
            }
            // Floating steel discs. A smaller brake lives on the right
            // of the rear hub, with the driven sprocket on the left.
            bool drive = !forward && s < 0;
            double rr = forward ? .156 : (drive ? .103 : .111);
            double d = forward ? .062 : (drive ? .106 : .083);
            Color edge = drive ? bronze : 0xabb3bc;
            circle(edge, d, rr, d, rr - .030);
            circle(0x68707a, d, rr, d - .007, rr);
            circle(0x626976, d, rr - .030, d - .007, rr - .030);
            circle(titanium, d - .007, rr, d - .007, rr - .030);
            circle(drive ? brass : slate, d - .001, rr - .030, d - .001, rr - .038);
            for (int i = 0; i < 8; ++i) {
                double a = i * pi / 4;
                auto radial = [&](double t) { return Y * std::cos(t) + Z * std::sin(t); };
                V p = X * (s * d);
                m.patch(alloy, drive ? bronze : dusk, 3, 1, X * s, [&](double u, double v) {
                    return p + radial(a + .19 * u + (v - .5) * mix(.57, .24, u)) * mix(.024, rr - .034, u);
                });
                V bolt = p + radial(a + .18) * (rr - .031);
                m.ring(alloy, drive ? flax : brass, bolt + X * (s * .0015), bolt + X * (s * .0015), Y,
                       Z * s, 0, .0052, 8);
                for (int j = 0; j < 3; ++j) {
                    double h = a + j * pi / 12;
                    V centre = p + X * (s * .0009) + radial(h) * (rr - (j % 2 ? .010 : .019));
                    m.ring(alloy, ink, centre, centre, Y, Z * s, 0., drive ? .0048 : .0033, 6);
                }
            }
            shaft(m, alloy, graphite, {}, X * (s * d), .029, 20);
            shaft(m, alloy, titanium, X * (s * d), X * (s * (d + .007)), .024, 16);
            shaft(m, alloy, ink, X * (s * (d + .007)), X * (s * (d + .009)), .016, 12);
        }
        return m;
    }

    // Continuous muzzle. t sweeps from the central mouth around to the
    // rider's hands. h travels up from the lower return to the cockpit.
    static V nose(int side, double t, double h, double offset = 0.) {
        static const std::vector<double> w{0, .082, .159, .213, .246, .251, .202};
        static const std::vector<double> bottom{.709, .687, .674, .636, .582, .539, .620};
        static const std::vector<double> upper{.849, .862, .874, .894, .880, .844, .770};
        static const std::vector<double> foot{-.953, -.918, -.834, -.695, -.584, -.481, -.330};
        static const std::vector<double> lip{-.896, -.863, -.782, -.665, -.553, -.449, -.294};
        double flare = std::sin(pi * h);
        double x = curve(w, t) * (.924 + .064 * flare + .076 * h);
        double z = mix(curve(foot, t), curve(lip, t), h) - (.1134 - .1054 * smooth(t * 1.44)) * flare;
        double y = mix(curve(bottom, t), curve(upper, t), h);
        double f = 1.43 * smooth(t * 1.43);
        return V{side * x, y, z} + V{side * std::sin(f), .12, -std::cos(f)} * offset;
    }

    static V screen(double x, double t) {
        double across = x * x;
        double w = mix(.143, .193, t) + .015 * std::sin(t * pi);
        V base{.143 * x, .858 - .009 * across, -.900 + .130 * across};
        V lip{.193 * x, 1.037 - .138 * across, -.575 + .133 * across};
        return {w * x, mix(base.y, lip.y, t) + .032 * std::sin(pi * t) * (1 - .55 * across),
                mix(base.z, lip.z, t) - .027 * std::sin(pi * t)};
    }

    void fairing() {
        for (int s : {-1, 1}) {
            V out = (X * s - Z).unit();
            // A formed cheek wraps from the chin under the screen.
            band(paint, white, out, 30, [&](double u, double v) { return nose(s, u, v); }, 12);
            band(
                trim, night, -Y, 24,
                [&](double u, double v) {
                    auto p = nose(s, u, 0);
                    // Clear the fork and the top of the fender even at full bank.
                    V q = blend(p, V{0, p.y - .011, p.z + .024}, v);
                    double arch = radius + std::sqrt(std::max(0., sq(.360) - sq(q.z + halfBase)));
                    q.y = mix(q.y, std::max(q.y, arch), smooth(2 * v));
                    return q;
                },
                2);
            band(
                trim, dusk, Y, 24,
                [&](double u, double v) {
                    auto p = nose(s, u, 1);
                    return blend(p, V{0, p.y - .026, p.z + .012}, v);
                },
                2);
            // Recessed centre ram-air mouth, splitter and three vanes.
            auto grille = [&](double u, double v, double off) {
                return nose(s, u * mix(.103, .14, v), mix(.105 + .046 * u, .596 - .086 * u, v), off);
            };
            band(trim, night, -Z, 6, [&](double u, double v) { return grille(u, v, .003); }, 4);
            band(
                trim, 0x050a11, -Z, 6,
                [&](double u, double v) { return grille(u * .875, .105 + .77 * v, .0044); }, 4);
            for (int i = 0; i < 3; ++i)
                band(trim, slate, -Z, 4,
                     [&](double u, double v) { return grille(u * .845, .22 + i * .22 + v * .035, .0056); });
            band(
                trim, hot, out, 18,
                [&](double u, double v) {
                    return nose(s, .67 * u, (.005 + .07 * sq(u)) + (1. - .72 * u) * .086 * v, .004);
                },
                2);
            // Each recessed lamp includes a white eyebrow and a smaller
            // projector. Both are driven by the existing lamp material.
            auto lensP = [&](double u, double v, double d) {
                double upper = .61 + .249 * smooth(u);
                double lower = .291 + .44 * std::pow(u, 1.38);
                return nose(s, .126 + .505 * u, mix(lower, upper, v), d);
            };
            band(trim, ink, out, 18, [&](double u, double v) { return lensP(u, v, .0036); }, 5);
            band(
                trim, slate, out, 16,
                [&](double u, double v) { return lensP(.043 + .91 * u, .11 + .37 * v, .0053); }, 2);
            band(
                head, white, out, 18,
                [&](double u, double v) { return lensP(.045 + u * .90, .55 + v * (.29 - .12 * u), .007); },
                3);
            band(
                head, white, out, 9,
                [&](double u, double v) { return lensP(.11 + u * .28, .17 + v * .226, .007); }, 2);
            band(trim, orange, out, 18, [&](double u, double v) {
                return nose(s, .156 + .745 * u, .704 + .203 * std::sin(u * pi * .833) + .048 * v, .003);
            });
            // Shallow panel joint and two flush service fasteners.
            body.line(trim, dusk, .0019, X, 12,
                      [&](double u) { return nose(s, .63 + .234 * u, .126 + .449 * u, .003); });
            for (double t : {.752, .848})
                dot(silver, nose(s, t, .603, .0019), out, .0045);
            // Small double-plane winglets, with the outer end folded
            // down into a strake and a hot orange line on the leading lip.
            for (int layer = 0; layer < 2; ++layer) {
                auto foil = [&](double u, double v, double y) {
                    double q = layer ? .81 : 1.;
                    return V{s * (.173 + q * (.114 * u) + .031 * v),
                             .716 - .052 * layer + .019 * v - .029 * sq(u) + .009 * std::sin(v * pi) + y,
                             -.838 + .194 * v + .077 * u};
                };
                band(trim, dusk, Y, 5, [&](double u, double v) { return foil(u, v, 0.); }, 6);
                band(trim, night, -Y, 5, [&](double u, double v) { return foil(u, v, -.010); }, 6);
                band(trim, layer ? slate : orange, -Z, 8,
                     [&](double u, double v) { return foil(u, 0, -.010 * v); });
                band(trim, night, X * s, 6, [&](double u, double v) { return foil(1, u, -.026 * v); });
            }
            // The cockpit is open behind the bubble, exposing the dash.
            body.line(trim, ink, .007, X, 16, [&](double t) { return screen(s, t); }, 7);
            body.line(
                paint, white, .010, X, 12,
                [&](double t) { return screen(s, t) + X * (.008 * s) - Y * .006; }, 7);
            for (int k = 0; k < 3; ++k)
                dot(nickel, screen(s, .18 + .31 * k) + X * (s * .016), X * s, .005, 8);
        }
        band(glass, white, Y - Z, 24, [&](double u, double v) { return screen(2 * u - 1, v); }, 14);
        body.line(trim, slate, .0038, Z, 32, [&](double u) { return screen(2 * u - 1, 1.); });
        body.line(trim, ink, .009, Y, 26, [&](double u) { return screen(2 * u - 1, .0); }, 6);
        // Fairing spine from the centre intake to the dash cover.
        for (int s : {-1, 1})
            band(
                trim, night, -Z, 6,
                [&](double u, double v) { return nose(s, u * mix(.024, .113, v), .63 + .37 * v, .005); },
                6);
    }

    // Lower engine fairing. Ribbed from the wheel cut-out to the seat,
    // tucked in at the keel for lean clearance. No box under the engine.
    static V flank(int side, double u, double v, double off = 0.) {
        static const std::vector<double> lo{-.299, -.346, -.364, -.379, -.41, -.487, -.656, -.724};
        static const std::vector<double> hi{.289, .319, .233, .120, .021, -.037, -.095, -.24};
        static const std::vector<double> w{.095, .158, .198, .222, .236, .242, .235, .204};
        double y = .166 + .608 * v + .034 * sq(u) * smooth(1. - v * 4);
        double z = mix(curve(lo, v), curve(hi, v), u);
        double f = .85 + .14 * std::sin(pi * (.1 + .83 * u)) - .13 * sq(u) * v;
        return {(curve(w, v) * f + off) * side, y, z};
    }

    void belly() {
        for (int s : {-1, 1}) {
            V out = X * s;
            band(paint, white, out, 16, [&](double u, double v) { return flank(s, u, v); }, 28);
            for (int end : {0, 1}) {
                band(
                    trim, end ? night : graphite, end ? Z : -Z, 24,
                    [&](double u, double v) {
                        V p = flank(s, end, u);
                        return blend(p, p - X * (s * .052) + Z * ((end ? -.037 : .032)), v);
                    },
                    2);
            }
            band(
                trim, graphite, -Y, 12,
                [&](double u, double v) {
                    V p = flank(s, u, 0);
                    return blend(p, V{0, p.y, p.z}, v);
                },
                2);
            // Graphite keel and enamel streak travel along the rising hem.
            band(
                trim, night, out, 18,
                [&](double u, double v) {
                    return flank(s, u, v * (.098 + .235 * std::pow(u, 1.65)), .002);
                },
                5);
            band(
                trim, hot, out, 18,
                [&](double u, double v) {
                    return flank(s, u, .098 + .235 * std::pow(u, 1.65) + (.066 + .067 * u) * v, .0025);
                },
                3);
            band(
                trim, orange, out, 18,
                [&](double u, double v) {
                    return flank(s, u, .166 + .065 * u + .235 * std::pow(u, 1.65) + .026 * v, .003);
                },
                2);
            band(
                trim, dusk, out, 16,
                [&](double u, double v) { return flank(s, u, (.59 + .265 * u) + .132 * v, .0029); }, 3);
            // Arrowhead cooling recess and shingled vanes.
            auto duct = [&](double u, double v, double d) {
                double upper = .903 - .031 * u, lower = .574 + .065 * u;
                double x = mix(.12 + .33 * (1. - v), .861 - .07 * v, u);
                return flank(s, x, mix(lower, upper, v), d);
            };
            band(trim, ink, out, 12, [&](double u, double v) { return duct(u, v, .004); }, 8);
            band(
                trim, 0x030714, out, 10,
                [&](double u, double v) { return duct(.08 + .85 * u, .12 + .80 * v, .005); }, 6);
            for (int i = 0; i < 3; ++i) {
                auto vane = [&](double u, double v) {
                    return duct(.18 + i * .225 + u * .074 + .04 * v, .08 + .82 * v, .007 + .009 * u);
                };
                band(trim, slate, out, 2, vane, 6);
                band(
                    trim, titanium, out, 1,
                    [&](double u, double v) { return vane(.94 + u * .06, v) + out * .001; }, 6);
                band(
                    trim, night, Z, 1, [&](double u, double v) { return vane(1., v) - out * (.013 * u); },
                    6);
            }
            band(trim, orange, out, 12, [&](double u, double v) { return duct(u, .956 + v * .047, .007); });
            // A permanent race number on both sides, readable on every paint.
            auto bib = [&](double u, double v, double d) {
                return flank(s, .072 + u * .333 + .09 * (1. - v), .218 + v * .338, d);
            };
            band(trim, night, out, 9, [&](double u, double v) { return bib(u, v, .0034); }, 9);
            number(out, ceramic, [&](double u, double v) {
                return bib(.10 + .76 * (s < 0 ? u : 1. - u), .117 + v * .766, .0055);
            });
            for (V uv : {V{.065, .073}, V{.913, .09}, V{.895, .494}, V{.079, .553}})
                dot(silver, flank(s, uv.x, uv.y, .0039), out, .0055);
        }
        // Oil cooler and radiator grille visible under the nose.
        auto radiator = [](double u, double v) {
            return V{(u * 2 - 1) * mix(.089, .156, v), .214 + .455 * v, -.307 - .104 * v - .023 * sq(v)};
        };
        band(trim, ink, -Z, 8, radiator, 7);
        for (int i = 0; i < 14; ++i)
            band(trim, rib, -Z, 4,
                 [&](double u, double v) { return radiator(u, (.4 + i + .31 * v) / 14) - Z * .002; });
        // Rounded fuel tank, knee recess and rubbered seat lip.
        Sections tank{{-.488, .053, .679, .806}, {-.417, .138, .622, .876}, {-.301, .184, .555, .919},
                      {-.187, .187, .585, .922}, {-.066, .154, .652, .881}, {.037, .130, .698, .813},
                      {.104, .086, .72, .778}};
        shell(body, tank, paint, white, 25, 28);
        for (int s : {-1, 1}) {
            auto tankP = [&](double t, double a, double d) {
                V p = tank.at(t, a, d);
                p.x *= s;
                return p;
            };
            band(
                trim, night, X * s, 14,
                [&](double u, double v) { return tankP(.324 + .605 * u, .02 + .21 * u + v * .248, .0028); },
                3);
            band(
                trim, orange, X * s, 14,
                [&](double u, double v) { return tankP(.317 + .59 * u, .29 + .21 * u + v * .091, .003); },
                2);
        }
    }

    void rearAssembly() {
        // A shallow rider pocket, leading into an upswept, cantilevered
        // tail. The tail's undercut leaves daylight over the rear tyre.
        Sections saddle{{-.027, .083, .671, .786}, {.083, .125, .673, .771}, {.215, .144, .67, .770},
                        {.338, .144, .692, .785},  {.410, .136, .710, .822}, {.526, .124, .757, .866},
                        {.560, .089, .782, .851}};
        shell(body, saddle, trim, sole, 22, 22);
        Sections tail({{.265, .084, .664, .725},
                       {.414, .133, .687, .790},
                       {.537, .145, .742, .898},
                       {.674, .156, .793, .936},
                       {.827, .137, .849, .961},
                       {.960, .114, .885, .965},
                       {1.020, .088, .905, .956},
                       {1.045, .045, .925, .944}},
                      .225);
        shell(body, tail, paint, white, 28, 28);
        for (int s : {-1, 1}) {
            auto at = [&](double u, double a, double d) {
                auto p = tail.at(u, a, d);
                p.x *= s;
                return p;
            };
            band(
                trim, night, X * s - Y, 18,
                [&](double u, double v) {
                    return at(.125 + .80 * u, -1.565 + v * (1.025 + .24 * u), .003);
                },
                6);
            band(
                trim, hot, X * s, 18,
                [&](double u, double v) {
                    return at(.205 + .635 * u, -.49 + .213 * u + (.22 + .167 * u) * v, .0035);
                },
                3);
            band(
                trim, orange, X * s, 16,
                [&](double u, double v) { return at(.31 + .55 * u, -.193 + .329 * u + .134 * v, .003); },
                2);
            band(
                trim, night, Y, 16,
                [&](double u, double v) {
                    return at(.342 + u * .626, pi * .5 - (.40 - .248 * u) * v, .0035);
                },
                4);
            band(
                trim, ice, Y, 16,
                [&](double u, double v) { return at(.361 + .594 * u, 1.117 + .255 * u - .073 * v, .004); },
                1);
            body.line(trim, rib, .004, X, 20, [&](double u) {
                auto p = saddle.at(.025 + .91 * u, .43, .001);
                p.x *= s;
                return p;
            });
        }
        for (int i = 0; i < 3; ++i) {
            double t = .724 + .041 * i;
            body.line(trim, rib, .0029, Z, 14,
                      [&](double u) { return saddle.at(t, mix(.502, pi - .502, u), .0018); });
        }
        // A deep V under the lip with two high-intensity red blades.
        // The small lower return also emits, so the lamp works at lean.
        auto yoke = [](int s, double t, double h, double d) {
            double x = s * (.002 + .110 * t);
            return V{x, .836 + .046 * t + .072 * h - .021 * t * h,
                     1.011 - .080 * std::pow(t, 2.6) + .022 * h + d};
        };
        for (int s : {-1, 1}) {
            band(trim, ink, Z, 12, [&](double u, double v) { return yoke(s, u, v, .0); }, 5);
            band(
                trim, 0x6c1014, Z, 12,
                [&](double u, double v) { return yoke(s, .033 + .931 * u, .110 + .761 * v, .002); }, 3);
            band(
                stop, white, Z, 12,
                [&](double u, double v) {
                    return yoke(s, .063 + .87 * u, .288 + .058 * u + v * (.46 - .086 * u), .0045);
                },
                3);
            band(stop, white, Z, 8,
                 [&](double u, double v) { return yoke(s, .174 + .645 * u, .109 + .087 * v, .0045); });
            band(
                trim, night, -Y, 12,
                [&](double u, double v) { return yoke(s, u, 0, -.125 * v) - Y * .008 * v; }, 2);
            band(
                trim, dusk, X * s, 4,
                [&](double u, double v) { return yoke(s, 1., u, -.091 * v) - X * (s * .013 * v); }, 2);
            band(trim, slate, Z, 12, [&](double u, double v) { return yoke(s, u, .886 + .057 * v, .003); });
        }
        // Lightweight plate carrier underneath, with a low-profile fender.
        rod(graphite, {0, .829, .746}, {0, .769, .877}, .019);
        rod(graphite, {0, .769, .877}, {0, .729, .918}, .012);
        const V centre{0, .726, .924};
        const V vertical = (Y + Z * .32).unit();
        const V normal = (Z - Y * .32).unit();
        body.box(trim, seal, centre, X * .105, vertical * .03, normal * .005);
        body.patch(
            trim, white, 1, 1, normal,
            [&](double u, double v) {
                return centre + X * mix(-.099, .099, u) + vertical * mix(-.02475, .02475, v) +
                       normal * .0057;
            },
            true);
        for (int s : {-1, 1})
            dot(nickel, centre + normal * .005 + X * (.093 * s) + vertical * .019, normal, .003);

        // Rear suspension coil, undertray, frame and linkages.
        V a{0, .378, .296}, b{0, .715, .438};
        V t = (b - a).unit(), axis = t.cross(X);
        rod(titanium, a, b, .024);
        body.line(
            trim, hot, .009, X, 80,
            [&](double u) {
                return blend(a, b, .17 + .64 * u) +
                       (X * std::cos(14 * pi * u) + axis * std::sin(14 * pi * u)) * .043;
            },
            6);
        for (double u : {.113, .833})
            rod(brass, blend(a, b, u), blend(a, b, u + .056), .05);
        for (int s : {-1, 1}) {
            V p{.121 * s, .308, halfBase}, q{.132 * s, .43, .144};
            V top{.132 * s, .503, .36};
            rod(dusk, p, q, .044);
            rod(slate, p, top, .027);
            rod(dusk, top, q, .029);
            V out = X * s;
            band(trim, titanium, out, 8, [&](double u, double v) {
                return blend(q, p, u) + out * .041 + Y * (mix(-.012, .012, v) - .002 * u);
            });
            for (V pt : {p, q}) {
                rod(graphite, pt, pt + out * .05, .037, 16);
                rod(titanium, pt + out * .05, pt + out * .057, .025, 12);
                rod(ink, pt + out * .057, pt + out * .061, .016, 6);
            }
            V sub{.094 * s, .811, .666};
            V pivot{.108 * s, .521, .184};
            rod(graphite, pivot, sub, .022);
            rod(dusk, sub, {.114 * s, .688, .175}, .024);
            rod(metal, {.096 * s, .46, .279}, {.105 * s, .74, .421}, .012);
            // Heel plates and pegs support the boots at the ball of the foot.
            V peg{.149 * s, .359, .214};
            rod(titanium, pivot, peg, .017);
            rod(slate, peg, {.137 * s, .47, .302}, .012);
            rod(nickel, peg, peg + out * .083, .012);
            dot(ink, peg + out * .083, out, .011);
            // Cast engine side cases with a ring of bright fasteners.
            V ctr{.136 * s, .456, .037};
            rod(sole, ctr - out * .131, ctr + out * .019, .123, 26);
            rod(rib, ctr + out * .019, ctr + out * .031, .091, 22);
            rod(graphite, ctr + out * .031, ctr + out * .034, .069, 20);
            for (int k = 0; k < 6; ++k) {
                double h = k * pi / 3;
                dot(nickel, ctr + out * .030 + (Y * std::cos(h) + Z * std::sin(h)) * .082, out, .005, 6);
            }
            rod(slate, {.11 * s, .729, -.29}, {.132 * s, .497, .17}, .035);
            rod(night, {.115 * s, .513, .157}, {.099 * s, .718, .415}, .026);
        }
        pad(sole, {0, .477, -.088}, {.166, .211, .288}, 20, 12);
        pad(graphite, {0, .292, -.075}, {.121, .098, .209}, 16, 8);
        // O-ring chain, in line with the rear sprocket. Separate upper
        // and lower runs keep the gap between them open from the side.
        for (int y : {-1, 1}) {
            V p{-.105, .413 + y * .058, .116}, q{-.105, .308 + y * .102, halfBase};
            body.box(trim, ink, blend(p, q, .5), X * .008, Y * .009, (q - p) * .5);
            for (int j = 0; j < 26; ++j)
                body.box(trim, slate, blend(p, q, (j + .5) / 26.) - X * .008, X * .0017, Y * .005,
                         (q - p) * .012);
        }
        fender(false);
        for (int s : {-1, 1})
            pipe(s);
    }

    void fender(bool forward) {
        V hub{0, radius, forward ? -halfBase : halfBase};
        auto skin = [&](double u, double v, double add) {
            double angle = forward ? mix(-.817, 1.277, u) : mix(-1.264, .227, u);
            double width = (forward ? .087 : .109) * (.75 + .25 * std::sin(pi * u));
            double x = (2 * v - 1);
            V radial = Y * std::cos(angle) + Z * std::sin(angle);
            return hub + X * (width * x) + radial * (.341 - .029 * x * x + add);
        };
        auto mat = forward ? paint : trim;
        band(
            mat, forward ? white : graphite, Y, 22, [&](double u, double v) { return skin(u, v, 0.); }, 10);
        band(trim, ink, -Y, 22, [&](double u, double v) { return skin(u, v, -.008); }, 8);
        for (int side : {0, 1}) {
            auto n = X * (side ? 1 : -1);
            band(trim, forward ? hot : night, n, 22,
                 [&](double u, double v) { return skin(u, side, -.012 * v); });
            if (forward) {
                band(trim, orange, Y, 16, [&](double u, double v) {
                    return skin(u, .5 + (side ? 1 : -1) * (.238 + .112 * u + .05 * v), .0018);
                });
                V p = skin(.587, side, -.007);
                V q{side ? .115 : -.115, .478, -.645};
                rod(slate, p, q, .014);
            }
        }
        for (int end : {0, 1})
            band(trim, night, end ? Z : -Z, 10,
                 [&](double u, double v) { return skin(end, u, -.008 * v); });
    }

    void pipe(int side) {
        V o = X * side;
        V a{.166 * side, .358, .362}, b{.211 * side, .566, .795};
        V t = (b - a).unit(), v = t.cross(X).unit(), h = v.cross(t);
        body.tube(trim, bronze,
                  {{.070 * side, .218, -.18}, {.092 * side, .209, .098}, {.130 * side, .247, .264}, a},
                  .026, X, 12);
        for (int i = 0; i < 3; ++i) {
            V p{.13 * side, .247, .264};
            rod(i == 1 ? brass : metal, blend(p, a, .18 + .154 * i), blend(p, a, .245 + .154 * i), .0278,
                12);
        }
        auto part = [&](Color c, double from, double to, double r0, double r1) {
            body.ring(trim, c, blend(a, b, from), blend(a, b, to), h, v * 1.19, r0, r1, 16);
        };
        part(0x936645, 0, .087, .027, .033);
        part(brass, .087, .157, .034, .061);
        part(titanium, .157, .872, .061, .052);
        part(slate, .872, .924, .052, .054);
        part(0x6a7197, .924, .964, .054, .049);
        part(0x377999, .964, 1, .049, .044);
        part(nickel, 1, 1, .044, .036);
        // Recessed black centres and a rolled, blue-edged inner lip.
        part(ink, 1, .845, .036, .032);
        part(0x020304, .845, .845, .032, 0.);
        part(silver, .994, 1.001, .036, .035);
        for (double u : {.188, .801})
            part(graphite, u, u + .043, .064 - .011 * u, .064 - .011 * u);
        V stud = blend(a, b, .468) + Y * .035 - o * .013;
        V mount{.107 * side, .745, .563};
        rod(dusk, stud, mount, .015);
        rod(graphite, stud, {.116 * side, .658, .386}, .011);
        dot(nickel, stud + o * .014, o, .008);
        // Separate perforated heat shield mounted on two studs.
        auto shield = [&](double u, double w) {
            double d = mix(.224, .766, u), ang = mix(-.64, .772, w);
            return blend(a, b, d) +
                   (h * (side * std::cos(ang)) + v * (1.19 * std::sin(ang))) * (.064 - .01 * d);
        };
        band(trim, night, o, 8, shield, 6);
        for (int i = 0; i < 3; ++i)
            band(
                trim, slate, o, 2,
                [&](double u, double w) {
                    return shield(.166 + .201 * i + .084 * u + .158 * w, .212 + .583 * w) + o * .0013;
                },
                3);
        for (double u : {.075, .925})
            dot(nickel, shield(u, .5), o, .0045);
    }

    static V grip(int s, double x) {
        return {x * s, .908 - .030 * (x - .16) / .19, -.442 + .087 * (x - .16) / .19};
    }

    void cockpit() {
        fender(true);
        for (int s : {-1, 1}) {
            V low{.115 * s, .308, -halfBase}, high{.118 * s, .914, -.420};
            V t = (high - low).unit(), out = X * s;
            auto p = [&](double u) { return blend(low, high, u); };
            rod(nickel, low, high, .018, 14);
            rod(slate, p(-.031), p(.105), .027);
            rod(brass, p(.303), p(.966), .026, 16);
            rod(flax, p(.312), p(.814), .022, 16);
            for (double u : {.289, .367, .807, .929})
                rod(graphite, p(u), p(u + .028), .03, 14);
            rod(titanium, p(.961), p(1.), .031);
            rod(brass, high, high + t * .011, .022);
            rod(ink, high + t * .012, high + t * .016, .013, 6);
            rod(slate, low - out * .117, low + out * .024, .023, 14);
            rod(titanium, low + out * .024, low + out * .036, .021, 12);
            dot(ink, low + out * .036, out, .012, 6);

            // Fixed four-pot calipers, braided line, and steering crown.
            V cal{.090 * s, .381, -.594};
            V longAxis = (Y - Z * .59).unit(), wideAxis = (Z + Y * .59).unit();
            oval(body, trim, bronze, cal, out * .025, longAxis * .069, wideAxis * .036);
            for (int j : {-1, 1}) {
                V pot = cal + longAxis * (j * .027) + out * .014;
                rod(brass, pot, pot + out * .015, .018, 10);
                dot(nickel, pot + out * .015, out, .008);
            }
            rod(metal, cal, low + Y * .03, .011);
            body.line(trim, ink, .005, X, 16, [&](double u) {
                return arc(cal + out * .016, V{.143 * s, .56, -.546}, p(.85) + out * .007, u);
            });
            rod(graphite, p(.804), p(.804) - out * .119, .022);
            rod(rib, p(.94), p(.94) - out * .119, .021);
            rod(slate, p(.938), grip(s, .193), .018);
            rod(ink, grip(s, .176), grip(s, .353), .014, 14);
            rod(titanium, grip(s, .35), grip(s, .366), .017);
            rod(sole, grip(s, .206), grip(s, .237), .026);
            rod(slate, grip(s, .243), grip(s, .253), .022);
            dot(hot, grip(s, .215) + Y * .024, Y, .006, 6);
            V hinge{.207 * s, .891, -.46}, tip{.355 * s, .874, -.424};
            rod(graphite, hinge, grip(s, .212), .011);
            body.line(
                trim, nickel, .006, Y, 10,
                [&](double u) { return arc(hinge, V{.284 * s, .894, -.468}, tip, u); }, 7);
            pad(titanium, tip, {.009, .009, .009}, 8, 5);
            // Sculpted lever guard. The outboard ends set the catalogue width.
            V guard{.37156 * s, .878, -.422};
            body.tube(trim, night, {grip(s, .35), {.369 * s, .873, -.357}, guard, {.329 * s, .891, -.461}},
                      .009, Y, 8);
            rod(orange, guard, {.354 * s, .884, -.442}, .009, 8);
            dot(nickel, grip(s, .363) + out * .004, out, .009, 8);
            body.line(trim, seal, .004, X, 9, [&](double u) {
                return arc(grip(s, .21), V{.114 * s, .968, -.548}, V{0, .812, -.524}, u);
            });
        }

        // Instrument pod angled toward the rider. Separate bezel, inset
        // instrument glass and non-emissive segmented shift-light strip.
        V p{0, .922, -.581}, up = (Y - Z * .49).unit(), normal = (Z + Y * .49).unit();
        body.box(trim, ink, p, X * .105, up * .050, normal * .016);
        body.box(trim, slate, p + normal * .016, X * .096, up * .044, normal * .002);
        body.box(trim, 0x091927, p + normal * .020, X * .091, up * .039, normal * .002);
        for (int i = 0; i < 13; ++i) {
            Color c = i < 8 ? ice : (i < 11 ? sun : orange);
            V pt = p + normal * .023 + X * (.012 * (i - 6)) + up * (.021 + .006 * std::sin(i * pi / 12));
            body.box(trim, c, pt, X * .0047, up * .0034, normal * .0015);
        }
        for (int i = 0; i < 3; ++i) {
            V pt = p + normal * .023 + X * (-.045 + .041 * i) - up * .011;
            body.box(trim, i ? slate : ice, pt, X * .015, up * .010, normal * .0014);
        }
        rod(titanium, {0, .876, -.445}, {0, .908, -.429}, .021, 14);
        dot(ink, {0, .909, -.429}, Y, .013, 6);
    }

    // Variable-section leathers follow each long bone in a local frame.
    // The lateral vector always points to the outside of the rider.
    struct Limb {
        V start, end, outer, back;
        std::vector<double> width, depth;
        Limb(V p, V q, int s, V hint, std::vector<double> w, std::vector<double> d)
            : start(p), end(q), width(std::move(w)), depth(std::move(d)) {
            V axis = (end - start).unit();
            outer = (X - axis * axis.x).unit() * s;
            back = axis.cross(outer);
            if (back.dot(hint) < 0)
                back = -back;
        }
        V centre(double t) const { return blend(start, end, t); }
        V at(double t, double a, double d = 0.) const {
            return centre(t) + outer * ((curve(width, t) + d) * std::cos(a)) +
                   back * ((curve(depth, t) + d) * std::sin(a));
        }
    };

    void wrap(const Limb &limb, Color col, double from = 0., double to = 1., double depth = 0.,
              int along = 14, int around = 18, bool caps = true) {
        sleeve(
            body, trim, col, along, around, [&](double t, double a) { return limb.at(t, a, depth); },
            [&](double t) { return limb.centre(t); }, caps, from, to);
    }

    void stripe(const Limb &l, Color c, double start, double end, double a0, double a1, double shift,
                double depth = .002, int along = 9, int around = 5) {
        band(
            trim, c, l.outer * std::cos((a0 + a1) / 2) + l.back * std::sin((a0 + a1) / 2), along,
            [&](double u, double v) { return l.at(mix(start, end, u), mix(a0, a1, v) + u * shift, depth); },
            around);
    }

    // The pelvis rests on the rider pocket. Chest and shoulders run
    // forward over the tank, and the raised back protector trails the helmet.
    void suit() {
        Sections torso({{-.258, .086, 1.011, 1.121},
                        {-.212, .167, .943, 1.158},
                        {-.152, .203, .908, 1.177},
                        {-.054, .193, .865, 1.166},
                        {.036, .169, .807, 1.138},
                        {.129, .149, .778, 1.097},
                        {.208, .152, .757, 1.047},
                        {.285, .164, .756, 1.014},
                        {.353, .164, .77, .986},
                        {.403, .132, .806, .957},
                        {.428, .071, .834, .921},
                        {.433, .026, .857, .906}},
                       .145);
        shell(body, torso, trim, night, 38, 32);
        for (int s : {-1, 1}) {
            auto at = [&](double t, double a, double d) {
                auto p = torso.at(t, a, d);
                p.x *= s;
                return p;
            };
            auto lateral = X * s;
            // Flowing shoulder yoke, diagonal waist inserts and piping.
            band(
                trim, hot, lateral + Y, 20,
                [&](double u, double v) {
                    double end = .576 - .108 * v;
                    return at(mix(.069, end, u), mix(-.589 + .976 * sq(u), 1.047 + .307 * u, v), .0026);
                },
                9);
            band(
                trim, orange, lateral + Y, 20,
                [&](double u, double v) {
                    return at(mix(.082, .496, u), .479 + .391 * u + .417 * v, .0036);
                },
                4);
            band(
                trim, ceramic, lateral + Y, 16,
                [&](double u, double v) { return at(.102 + .38 * u, .75 + .578 * u + .39 * v, .0048); }, 4);
            band(
                trim, dusk, lateral, 16,
                [&](double u, double v) {
                    return at(.227 + .443 * u, -.814 + .843 * u + (.531 - .12 * u) * v, .0035);
                },
                5);
            band(
                trim, ice, lateral, 14,
                [&](double u, double v) { return at(.235 + .435 * u, -.297 + .748 * u + .067 * v, .0045); },
                2);
            // Narrow lower-back expansion pleats. These intersect the
            // saddle only below the visible surface of the seat.
            for (int k = 0; k < 5; ++k)
                band(
                    trim, k % 2 ? rib : slate, lateral + Y, 2,
                    [&](double u, double v) {
                        return at(.539 + .016 * k + .008 * u - .050 * v, .018 + v * 1.478, .004);
                    },
                    8);
            band(
                trim, hot, lateral + Y, 18,
                [&](double u, double v) { return at(.629 + .296 * u, .104 + .442 * u + .313 * v, .0034); },
                5);
            band(
                trim, ceramic, lateral + Z, 16,
                [&](double u, double v) { return at(.655 + .252 * u, .427 + .464 * u + .081 * v, .0037); },
                2);
        }
        band(
            trim, rib, Y + Z, 18,
            [&](double u, double v) { return torso.at(.719 + .012 * v, mix(.502, pi - .502, u), .0027); },
            2);
        band(trim, slate, Y + Z, 18,
             [&](double u, double v) { return torso.at(.742 + .008 * v, mix(.696, pi - .696, u), .0027); });
        // Raised, shaped back hump. Use the same 16 as the side bib on a
        // high-contrast inset, following the curved surface of the armour.
        Sections hump({{-.194, .051, 1.094, 1.159},
                       {-.13, .092, 1.062, 1.209},
                       {-.051, .103, 1.045, 1.230},
                       {.04, .112, 1.012, 1.205},
                       {.118, .118, .990, 1.171},
                       {.196, .111, .968, 1.114},
                       {.263, .092, .957, 1.046},
                       {.306, .066, .943, 1.008}},
                      .19);
        shell(body, hump, trim, ink, 28, 28);
        for (int s : {-1, 1}) {
            auto at = [&](double t, double a, double d) {
                auto p = hump.at(t, a, d);
                p.x *= s;
                return p;
            };
            band(
                trim, orange, X * s + Y, 18,
                [&](double u, double v) {
                    return at(.066 + .845 * u, .347 + .257 * sq(u) + .216 * v, .0026);
                },
                4);
            band(
                trim, hot, X * s + Y, 18,
                [&](double u, double v) {
                    return at(.069 + .855 * u, .18 + .238 * sq(u) + .227 * v, .0025);
                },
                3);
            band(
                trim, ceramic, Y, 16,
                [&](double u, double v) {
                    return at(.052 + .856 * u, .63 + .233 * sq(u) + .082 * v, .0031);
                },
                2);
            band(
                trim, dusk, Y, 16,
                [&](double u, double v) { return at(.142 + .591 * u, .957 + .616 * v, .0022); }, 7);
        }
        number(Y + Z, ceramic, [&](double u, double v) {
            return hump.at(.798 - .413 * v, pi / 2 + .568 - 1.158 * u, .0056);
        });
        for (int i = 0; i < 3; ++i)
            band(trim, i == 2 ? orange : slate, Y, 6, [&](double u, double v) {
                return hump.at(.203 + i * .034 + v * .014, pi / 2 + mix(-.30, .30, u), .0041);
            });
        // A fabric neck gaiter runs into the lower rim of the helmet.
        rod(sole, {0, 1.043, -.164}, {0, 1.123, -.316}, .091, 20);
        rod(rib, {0, 1.058, -.202}, {0, 1.079, -.235}, .098, 22);
        for (int s : {-1, 1}) {
            arm(s);
            leg(s);
        }
        helmet();
    }

    void arm(int s) {
        V out = X * s;
        V shoulder{.172 * s, 1.06, -.153}, elbow{.278 * s, .841, .046}, wrist{.296 * s, .885, -.292};
        V axis = (elbow - shoulder).unit();
        Limb upper(shoulder - axis * .084, elbow + axis * .054, s, Y,
                   {.029, .082, .090, .078, .071, .066, .067, .028},
                   {.044, .093, .095, .079, .068, .064, .066, .032});
        wrap(upper, hot, 0, 1., 0, 20, 20);
        // The shoulder cap is curved around the deltoid, leaving the
        // underarm and inside of the elbow in stretch fabric.
        stripe(upper, night, .05, .96, -3.30, -.664, .28, .0026, 20, 10);
        stripe(upper, orange, .147, .814, -.349, .577, .156, .0022, 14, 6);
        stripe(upper, ceramic, .089, .452, -.72, 1.79, .16, .0036, 11, 10);
        stripe(upper, dusk, .129, .393, -.361, 1.46, .14, .0048, 9, 9);
        stripe(upper, slate, .151, .329, -.04, 1.01, .12, .0062, 7, 6);
        stripe(upper, ice, .428, .471, -.509, 1.57, .01, .0058, 2, 9);
        stripe(upper, night, .608, .906, -.320, 1.121, .412, .0035, 8, 7);
        stripe(upper, ceramic, .653, .745, -.18, .956, .12, .0044, 3, 6);
        auto elbowBone = (wrist - elbow).unit();
        Limb fore(elbow - elbowBone * .042, wrist + elbowBone * .03, s, Y,
                  {.039, .064, .068, .063, .055, .048, .044, .038},
                  {.043, .067, .073, .065, .057, .046, .042, .037});
        wrap(fore, night, 0, 1, 0, 19, 20);
        stripe(fore, hot, .15, .821, -.574, .571, .667, .0024, 14, 6);
        stripe(fore, orange, .226, .76, .018, .363, .596, .0031, 10, 3);
        stripe(fore, ceramic, .31, .773, .46, 1.029, .531, .0034, 10, 4);
        // Elbow slider with a pale replaceable pad and a raised seam.
        pad(ink, elbow + out * .039, {.043, .061, .088}, 14, 9);
        pad(dusk, elbow + out * .066, {.024, .048, .072}, 14, 8);
        pad(titanium, elbow + out * .082, {.012, .027, .051}, 14, 7);
        pad(ink, elbow + out * .090 + Z * .013, {.007, .026, .043}, 12, 7);
        wrap(fore, sole, .695, .972, .0045, 6, 18, false);
        wrap(fore, ceramic, .701, .749, .0066, 2, 18, false);
        wrap(fore, orange, .756, .782, .0067, 2, 18, false);
        stripe(fore, rib, .798, .907, -.016, 1.517, 0., .0066, 4, 7);
        glove(s, wrist);
    }

    void glove(int s, V wrist) {
        V knuckle = grip(s, .297) + Y * .027 + Z * .002;
        Limb hand(wrist + Z * .022, knuckle - Z * .033, s, Y, {.034, .043, .052, .050, .031},
                  {.033, .040, .036, .028, .014});
        wrap(hand, sole, 0, 1., 0, 10, 16);
        stripe(hand, ceramic, .136, .731, .314, 2.672, -.173, .0027, 7, 9);
        stripe(hand, hot, .255, .677, .515, 2.249, .0, .0038, 6, 8);
        for (int i = 0; i < 4; ++i) {
            // Four separate fingers curl from the knuckle down and
            // underneath the grip. The thumb closes from the tank side.
            double x = .262 + i * .023;
            V p = grip(s, x);
            auto P = [&](double h, double z) { return p + Y * h + Z * z; };
            body.tube(trim, sole,
                      {P(.024, .029), P(.030, .003), P(.018, -.025), P(-.004, -.030), P(-.024, -.012),
                       P(-.018, .011)},
                      .0115, X, 8);
            pad(i == 0 ? orange : dusk, P(.031, .002), {.0118, .010, .017}, 8, 5);
            rod(i < 2 ? ceramic : slate, P(.025, -.012), P(.014, -.027), .0118, 7);
        }
        V p = grip(s, .264);
        body.tube(trim, ink,
                  {wrist - X * (.026 * s), p + Z * .036, p + Y * (-.021) + Z * .022,
                   p - Y * .022 - X * (.012 * s)},
                  .016, X, 8);
    }

    void leg(int s) {
        V out = X * s;
        V hip{.106 * s, .863, .287}, knee{.213 * s, .579, -.041}, ankle{.185 * s, .410, .325};
        V thighAxis = (knee - hip).unit(), calfAxis = (ankle - knee).unit();
        Limb thigh(hip - thighAxis * .10, knee + thighAxis * .056, s, Y,
                   {.038, .088, .093, .088, .079, .072, .066, .035},
                   {.061, .119, .122, .112, .105, .088, .075, .045});
        wrap(thigh, night, 0, 1, 0, 21, 20);
        stripe(thigh, hot, .059, .842, -.368, .743, .232, .0027, 18, 6);
        stripe(thigh, orange, .078, .727, .136, .588, .27, .0035, 17, 4);
        stripe(thigh, ceramic, .139, .829, -.277, -.040, .264, .0043, 15, 3);
        stripe(thigh, dusk, .36, .789, .612, 1.157, .311, .0037, 11, 4);
        for (int i = 0; i < 4; ++i)
            stripe(thigh, rib, .704 + .031 * i, .724 + .031 * i, .766, 1.996, .12, .004, 2, 5);

        Limb calf(knee - calfAxis * .025, ankle + calfAxis * .013, s, Y,
                  {.048, .066, .069, .065, .059, .050, .047, .042},
                  {.044, .068, .078, .076, .060, .050, .045, .038});
        wrap(calf, sole, 0, 1, 0, 18, 20);
        stripe(calf, hot, .082, .454, -.674, .594, -.43, .0026, 10, 6);
        stripe(calf, orange, .092, .437, -.215, .081, -.26, .0033, 8, 3);

        // Patella armour and a protruding, replaceable knee slider.
        pad(ink, knee + out * .027, {.071, .098, .093}, 18, 10);
        pad(hot, knee + out * .051 - Z * .012, {.054, .090, .077}, 16, 10);
        V up = (Y + Z * .25).unit(), longEdge = (Z - Y * .25).unit();
        V patella = knee + out * .078 - Z * .018;
        oval(body, trim, dusk, patella, out * .033, up * .077, longEdge * .059, 16, 9);
        oval(body, trim, slate, patella + out * .021 - Y * .006, out * .019, up * .063, longEdge * .034, 16,
             8);
        oval(body, trim, nickel, patella + out * .034 - Y * .010 + Z * .006, out * .010, up * .044,
             longEdge * .020, 12, 7);
        for (int i = 0; i < 3; ++i) {
            V c = patella + out * .043 - Y * .009 + Z * .006 + up * (.013 * (i - 1));
            rod(rib, c - longEdge * .011, c + longEdge * .011, .0026, 6);
        }

        // Boot upper, shin guard, ankle hinge and fluted heel cup.
        wrap(calf, rib, .408, .998, .004, 11, 20, false);
        wrap(calf, ceramic, .411, .473, .0065, 2, 20, false);
        wrap(calf, hot, .484, .552, .0068, 2, 20, false);
        stripe(calf, ink, .573, .951, -1.157, .939, .154, .0064, 10, 9);
        stripe(calf, titanium, .622, .854, -.902, -.189, .21, .0081, 7, 4);
        stripe(calf, ceramic, .543, .887, .569, 1.418, -.24, .0074, 9, 6);
        stripe(calf, orange, .616, .900, 1.426, 1.567, -.24, .0076, 9, 2);
        for (int k = 0; k < 4; ++k)
            stripe(calf, rib, .644 + .049 * k, .667 + .049 * k, -.19, .798, .095, .009, 2, 4);
        rod(ink, ankle + out * .039, ankle + out * .057, .035, 14);
        rod(titanium, ankle + out * .057, ankle + out * .060, .022, 12);
        dot(ink, ankle + out * .061, out, .011);
        Sections boot({{.119, .017, .354, .379, s * .179},
                       {.133, .042, .343, .394, s * .182},
                       {.176, .054, .342, .415, s * .184},
                       {.230, .052, .351, .453, s * .187},
                       {.301, .047, .365, .466, s * .185},
                       {.368, .049, .376, .443, s * .182},
                       {.401, .035, .389, .427, s * .182}},
                      .13);
        shell(body, boot, trim, sole, 15, 16);
        auto shoe = [&](double t, double a, double d) {
            V p = boot.at(t, a, d);
            if (s < 0)
                p.x = 2 * boot.centre(t).x - p.x;
            return p;
        };
        band(
            trim, graphite, -Y, 12,
            [&](double u, double v) { return shoe(.029 + .937 * u, -.297 - 2.51 * v, .003); }, 7);
        band(
            trim, ceramic, out, 10,
            [&](double u, double v) { return shoe(.132 + .764 * u, -.286 + .589 * v, .0035); }, 4);
        band(
            trim, hot, out, 8,
            [&](double u, double v) { return shoe(.39 + .51 * u, .329 + .297 * v, .0037); }, 2);
        pad(titanium, {.218 * s, .371, .153}, {.021, .013, .033}, 12, 6);
    }

    // Helmet sections run up from the chin bar to the crown. The rim
    // rises behind the ears so the rider can look ahead in a low tuck.
    static V headCentre(double t) {
        static const std::vector<double> h{1.003, 1.021, 1.065, 1.112, 1.162,
                                           1.216, 1.258, 1.299, 1.324, 1.331};
        static const std::vector<double> z{-.372, -.364, -.355, -.345, -.336,
                                           -.334, -.332, -.331, -.328, -.326};
        return {0, curve(h, t), curve(z, t)};
    }

    static V lid(double t, double a, double d = 0.) {
        static const std::vector<double> x{.089, .111, .128, .136, .141, .141, .131, .095, .049, .009};
        static const std::vector<double> z{.131, .156, .174, .177, .176, .171, .155, .109, .057, .012};
        double c = std::cos(a), s = std::sin(a);
        double bevel = (1. - smooth(t / .361)) * (1. - c) * .039;
        V n{s, .9 * smooth((t - .553) / .432), -c};
        return headCentre(t) + V{curve(x, t) * s, bevel, -curve(z, t) * c} + n.unit() * d;
    }

    void helmet() {
        sleeve(body, trim, ceramic, 32, 40, [](double t, double a) { return lid(t, a); }, headCentre);
        sleeve(
            body, trim, hot, 4, 28, [](double t, double a) { return lid(t, a, .0029); }, headCentre, true,
            .864, 1.);
        // Injection-moulded neck roll with bright cheek tabs.
        sleeve(
            body, trim, ink, 3, 32, [](double t, double a) { return lid(t, a, .003); }, headCentre, false,
            0, .073);
        for (int s : {-1, 1}) {
            V out = X * s;
            auto q = [&](double u, double v, double d) {
                double a = s * mix(0, 1.495, u);
                double h1 = .595 - .035 * u * u, h0 = .316 + .043 * std::pow(u, 1.8);
                return lid(mix(h0, h1, v), a, d);
            };
            // A continuous dark gasket under a slightly convex, smoked
            // shield, with vertex tint under the real glass coat.
            band(trim, ink, out - Z, 18, [&](double u, double v) { return q(u, v, .0033); }, 9);
            auto vis = [&](double u, double v, double d) {
                return q(.932 * u, .084 + .812 * v, d + .005 * std::sin(pi * v) * std::cos(u * 1.32));
            };
            auto &vg = body.groups[trim];
            auto first = vg.verts.size();
            band(trim, night, out - Z, 18, [&](double u, double v) { return vis(u, v, .0049); }, 9);
            for (size_t i = first; i < vg.verts.size(); ++i) {
                auto &vertex = vg.verts[i];
                double h = clamp((vertex.p.y - 1.105) / .13);
                double f = std::abs(vertex.p.x) / .145;
                vertex.c = tint(0x0c1431, 0x418c9d, .15 + .80 * bell((h - .62 + .13 * f) / .185));
                vertex.c = tint(vertex.c, 0xdec071, .47 * bell((h - .49 + .08 * f) / .056));
            }
            band(glass, white, out - Z, 18, [&](double u, double v) { return vis(u, v, .0061); }, 9);
            band(
                trim, orange, out - Z, 16,
                [&](double u, double v) { return lid(.624 - .054 * u + .038 * v, s * u * 1.376, .003); },
                2);
            V hinge = lid(.463, s * 1.495, .001);
            rod(ink, hinge - out * .003, hinge + out * .011, .029, 16);
            dot(slate, hinge + out * .011, out, .022, 14);
            dot(nickel, hinge + out * .014, out, .012, 8);
            dot(ink, hinge + out * .017, out, .006, 6);

            // Chin spoiler, front breathing duct and tapered side vent.
            band(
                trim, hot, out - Z, 14,
                [&](double u, double v) { return lid(.064 + .121 * u + .061 * v, s * u * 1.818, .0034); },
                3);
            band(
                trim, night, out - Z, 10,
                [&](double u, double v) {
                    return lid(.119 + .067 * u + .093 * v, s * mix(.019, .365, u), .0048);
                },
                3);
            for (int i = 0; i < 2; ++i)
                band(trim, slate, out - Z, 5, [&](double u, double v) {
                    return lid(.139 + .057 * u + .031 * i + .012 * v, s * (.044 + .235 * u), .0058);
                });
            band(
                trim, night, out, 10,
                [&](double u, double v) {
                    return lid(.212 + .019 * u + .065 * v, s * mix(.523, 1.556, u), .003);
                },
                2);
            // Long enamel darts carry the palette around to the back of
            // the helmet. A dark base makes the helmet read at chase size.
            band(
                trim, night, out + Z, 20,
                [&](double u, double v) {
                    return lid(mix(.067 + .028 * u, .544 + .192 * u, v), s * mix(1.503 + .27 * v, pi, u),
                               .0024);
                },
                11);
            band(
                trim, hot, out + Z, 18,
                [&](double u, double v) {
                    return lid(.175 + .314 * u + .113 * v, s * mix(1.63, pi, u), .0039);
                },
                4);
            band(
                trim, orange, out + Z, 16,
                [&](double u, double v) {
                    return lid(.296 + .313 * u + .056 * v, s * mix(1.742, pi, u), .0046);
                },
                2);
            band(
                trim, ice, out + Z, 16,
                [&](double u, double v) {
                    return lid(.12 + .273 * u + .035 * v, s * mix(1.66, pi, u), .0046);
                },
                2);
            band(
                trim, orange, out + Y, 22,
                [&](double u, double v) {
                    double a = mix(.0, pi, u);
                    return lid(.675 + .064 * u + .117 * v + .045 * std::sin(pi * u), s * a, .0035);
                },
                4);
            band(
                trim, hot, out + Y, 22,
                [&](double u, double v) {
                    return lid(.782 + .047 * u + .104 * v + .037 * std::sin(pi * u), s * pi * u, .0039);
                },
                4);
            band(
                trim, ink, Y - Z, 8,
                [&](double u, double v) {
                    return lid(.659 + .119 * u, s * (.302 + .137 * u + .161 * v), .0055);
                },
                3);
            band(
                trim, slate, Y - Z, 6,
                [&](double u, double v) { return lid(.664 + .026 * u, s * (.311 + .155 * v), .0063); }, 3);
            // Small rear spoiler and two black extractor mouths.
            band(
                trim, night, Z, 10,
                [&](double u, double v) {
                    return lid(.652 + .052 * u + .066 * v, s * mix(2.23, pi, u), .006 + .011 * v);
                },
                3);
            band(
                trim, hot, Y + Z, 10,
                [&](double u, double v) {
                    return lid(.715 + .052 * u + .029 * v, s * mix(2.23, pi, u), .017 - .013 * v);
                },
                2);
        }
    }

    // A small coarse caster follows the engine, screen, rider and
    // tail. The visible wheels use their own contact shadow at runtime.
    static Mesh caster() {
        Mesh m;
        auto shape = [&](V p, V size, int n = 10, int bands = 6) {
            oval(m, trim, white, p, X * size.x, Y * size.y, Z * size.z, n, bands);
        };
        shape({0, .505, -.098}, {.185, .303, .328});
        shape({0, .722, -.616}, {.203, .138, .348});
        shape({0, .791, -.147}, {.154, .104, .269});
        shape({0, .889, .254}, {.145, .118, .194});
        shape({0, 1.037, -.066}, {.17, .122, .218});
        shape({0, 1.165, -.331}, {.121, .140, .154});
        shape({0, .871, .789}, {.121, .054, .207});
        shape({0, .777, .535}, {.112, .058, .194});
        for (int s : {-1, 1}) {
            for (auto p : std::vector<std::pair<V, V>>{{{.097 * s, .332, .685}, {.102 * s, .435, .206}},
                                                       {{.101 * s, .308, -.715}, {.104 * s, .851, -.439}},
                                                       {{.159 * s, .831, .241}, {.213 * s, .58, -.04}},
                                                       {{.213 * s, .58, -.04}, {.186 * s, .395, .327}},
                                                       {{.170 * s, 1.052, -.147}, {.275 * s, .845, .046}},
                                                       {{.275 * s, .845, .046}, {.298 * s, .879, -.352}}})
                shaft(m, trim, white, p.first, p.second, .047, 7);
        }
        return m;
    }

    void build() {
        front = racingWheel(true);
        rear = racingWheel(false);
        fairing();
        belly();
        rearAssembly();
        cockpit();
        suit();
    }

    // Guard the two real contact patches and both outside clearances.
    // Rotation about (0, crown, 0) leaves the centre of the footprint
    // on the road at full lock. The runtime limits steering to 0.08 rad.
    static void checkTyre(const Mesh &wheel) {
        demand(wheel.groups.count(rubber) && wheel.groups.count(alloy), "MOTO R wheel materials");
        double low = 1., top = 0.;
        for (const auto &v : wheel.groups.at(rubber).verts) {
            low = std::min(low, v.p.y);
            top = std::max(top, v.p.y);
            demand(std::hypot(v.p.y, v.p.z) <= radius + 1e-6, "MOTO R wheel eccentricity");
        }
        demand(std::abs(low + radius) < 1e-6 && std::abs(top - radius) < 1e-6, "MOTO R tyre radius");
        for (int i = -16; i <= 16; ++i) {
            double roll = .948 * i / 16, ground = 1.;
            for (const auto &v : wheel.groups.at(rubber).verts)
                ground = std::min(ground, (v.p.y + radius - crown) * std::cos(roll) +
                                              v.p.x * std::sin(roll) + crown);
            demand(std::abs(ground) < .0005, "MOTO R crown contact");
        }
    }

    void write(const std::filesystem::path &folder) {
        auto shadow = caster();
        int total = body.count() + front.count() + rear.count();
        demand(total < 90000 && shadow.count() < 2000, "MOTO R mobile budget");
        demand(body.groups.size() == 5 && front.groups.size() == 2 && rear.groups.size() == 2,
               "MOTO R materials");
        for (auto role : {paint, glass, trim, head, stop})
            demand(body.groups.count(role), "missing MOTO R material");
        checkTyre(front);
        checkTyre(rear);
        for (const auto &pair : body.groups) {
            for (const auto &v : pair.second.verts) {
                demand(std::abs(v.p.x) <= .38 && std::abs(v.p.z) <= 1.045001, "MOTO R body envelope");
                demand(v.p.y * std::cos(.948) - std::abs(v.p.x) * std::sin(.948) > .010,
                       "MOTO R lean clearance");
            }
        }
        Visibility(body).bake(body);
        Visibility(front).bake(front, true);
        Visibility(rear).bake(rear, true);
        std::ofstream file(folder / "moto.meshbin", std::ios::binary);
        demand(file.good(), "MOTO R output missing");
        word(file, 0x43524732);
        label(file, "moto");
        real(file, radius);
        body.emit(file, "Body", {});
        front.emit(file, "FL", {0, radius, -halfBase});
        rear.emit(file, "RL", {0, radius, halfBase});
        shadow.emit(file, "Caster", {});
        file.flush();
        demand(file.good(), "MOTO R write failed");
        std::cout << "moto " << total << " tris, " << body.count() << " body, " << front.count()
                  << " front, " << rear.count() << " rear, " << shadow.count() << " caster\n";
    }
};
} // namespace touge
