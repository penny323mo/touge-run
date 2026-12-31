#pragma once
#include "wheels.hpp"

namespace touge {
// A second family of four-wheel bodies. These are generated in physical
// metres. The same rim centres drive the front struts, arches and shadow.
enum class RoadKind { Sprint, Roadster, Apex, Vector };

struct RoadDesign {
    const char *id;
    RoadKind kind;
    int number;
    double length, width, wheelbase, tyre, halfTyre;
    int spokes;
    bool split;
    WheelStyle style;
    double floor, flare, waist, corner, tip;
    // The four greenhouse stations are the outer corners of each screen.
    double front, brow, back, rear, roof, headWidth, footWidth;
    std::array<double, 5> centre, shoulder;
    RunningGear gear() const {
        return {width * .5 - halfTyre - .016, wheelbase * .5, tyre, halfTyre, spokes, split, style};
    }
};
// clang-format off
constexpr std::array<RoadDesign, 4> roadDesigns{{
    {"sprint", RoadKind::Sprint, 9, 3.86, 1.76, 2.46, .310, .113, 6, true, WheelStyle::Bronze,
     .125, .011, .026, .151, .047,
     -.902, -.213, 1.180, 1.722, 1.425, .629, .753,
     {.741, .845, .898, .963, .914}, {.675, .818, .844, .915, .843}},
    {"roadster", RoadKind::Roadster, 10, 3.94, 1.79, 2.32, .315, .111, 8, false, WheelStyle::Satin,
     .105, .010, .056, .183, .054,
     -.642, -.125, .495, .877, 1.165, .647, .724,
     {.588, .734, .771, .794, .732}, {.556, .739, .680, .779, .674}},
    {"apex", RoadKind::Apex, 11, 4.72, 1.98, 2.76, .340, .150, 5, true, WheelStyle::Race,
     .090, .015, .063, .202, .071,
     -.672, .048, .686, 1.675, 1.216, .625, .784,
     {.566, .748, .839, .855, .824}, {.535, .810, .770, .886, .763}},
    {"vector", RoadKind::Vector, 12, 4.36, 1.96, 2.57, .338, .146, 9, false, WheelStyle::Forged,
     .091, .013, .086, .194, .081,
     -1.212, -.383, .233, .794, 1.143, .603, .751,
     {.494, .666, .805, .778, .827}, {.511, .780, .719, .851, .794}},
}};
// clang-format on

struct RoadShell {
    const RoadDesign &d;
    const RunningGear gear;
    const bool hatch, open, longGT, mid;
    const double h, w, hub, r, a, floor;
    Mesh body, film;
    std::array<double, 2> excess{};
    explicit RoadShell(const RoadDesign &spec)
        : d(spec), gear(d.gear()), hatch(d.kind == RoadKind::Sprint), open(d.kind == RoadKind::Roadster),
          longGT(d.kind == RoadKind::Apex), mid(d.kind == RoadKind::Vector), h(.5 * d.length),
          w(.5 * d.width), hub(gear.hub), r(d.tyre), a(r + (hatch ? .036 : .029)), floor(d.floor) {}

    // Asymmetric Hermite sections. The mirrored fender shoulders use the
    // same longitudinal knots as the bonnet but independent tangents.
    double section(double z, const std::array<double, 5> &v) const {
        const std::array<double, 5> knots{-h, -hub, 0, hub, h};
        int k = z < -hub ? 0 : z < 0 ? 1 : z < hub ? 2 : 3;
        auto slope = [&](int i) { return (v[i + 1] - v[i]) / (knots[i + 1] - knots[i]); };
        auto tangent = [&](int i) {
            if (i == 0 || i == 4)
                return (i ? 1.16 : 1.39) * slope(i ? 3 : 0);
            auto p = slope(i - 1), q = slope(i);
            return p * q > 0. ? 2 * p * q / (p + q) : 0.;
        };
        double dz = knots[k + 1] - knots[k], t = clamp((z - knots[k]) / dz);
        return mix(v[k], v[k + 1], smooth(t)) + dz * t * (1 - t) * mix(tangent(k), -tangent(k + 1), t);
    }
    static double band(double t, double a0, double a1, double b0, double b1) {
        return smooth((t - a0) / (a1 - a0)) * (1 - smooth((t - b0) / (b1 - b0)));
    }
    double width(double z) const {
        return section(z, {w - d.tip, w - d.flare * .76, w - d.waist, w - d.flare * .67,
                           w - d.tip * (open ? .89 : .66)});
    }
    double sill(double z) const { return floor + (.036 + (z > 0 ? .021 : 0.)) * std::pow(z / h, 12); }
    double ridge(double z) const { return section(z, d.shoulder) - .014 * std::pow(z / h, 34); }
    double crown(double z, double t) const {
        double u = std::abs(t), deck = section(z, d.centre) - .032 * std::pow(z / h, 32);
        double hood = band(z, -h + .08, -h + .39, d.front - .34, d.front - .06);
        double roll = open ? .068 : (hatch ? .046 : .063);
        double f = smooth((u - (mid ? .29 : .35)) / (mid ? .53 : .49));
        double feature = .013 * bell((u - .592) / .037) - .012 * bell((u - .523) / .068);
        if (longGT)
            feature += .034 * (1 - smooth((u - .24) / .13)) - .036 * bell((u - .405) / .077);
        if (mid)
            feature -= .041 * (1 - smooth((u - .29) / .24));
        // The shoulder breaks from a shallow ridge into the tight radius
        // above the wheel, leaving a distinct moving reflection on the door.
        return mix(deck - .027 * u * u, ridge(z) + roll, f) - roll * std::pow(u, open ? 10. : 15.) +
               hood * feature * (1 - smooth((u - .75) / .16));
    }
    double corner(double z, double t) const {
        double u = std::abs(t), f = smooth((std::abs(z) - hub - a) / (h - hub - a));
        double curve = (1 - std::sqrt(std::max(.012, 1 - .988 * u * u))) / (1 - std::sqrt(.012));
        return (z > 0 ? 1 : -1) * f * d.corner * (z > 0 ? .87 : 1.) * curve;
    }
    double sideX(double z, double y) const {
        double v = clamp((y - sill(z)) / (ridge(z) - sill(z)));
        double door = band(z, -hub, -hub + .57, hub - .68, hub);
        double sweep = clamp((z + hub - a) / (2 * (hub - a)));
        double recess = open ? .038 : hatch ? .030 : (mid ? .105 : .081);
        double shape = bell((v - .39 - sweep * .22) / .23) * band(v, 0., .24, .74, .991);
        double fluting = .009 * (1 - smooth((v - .697) / .12)) * smooth(v / .6) * (1 - v);
        return width(z) - .030 * std::pow(v, 12.) - .050 * std::pow(1 - v, 5.) -
               recess * shape * (.28 + .72 * sweep) * door - fluting;
    }
    V side(int sign, double z, double y, double gap = 0) const {
        return {sign * (sideX(z, y) + gap), y, z - corner(z, 1)};
    }
    V top(double z, double t, double lift = 0) const {
        return {t * (width(z) - .030), crown(z, t) + lift, z - corner(z, t)};
    }
    V end(int k, double t, double y, double lift = 0) const {
        double z = k * h, u = std::abs(t), low = sill(z);
        double v = clamp((y - low) / (crown(z, t) - low));
        double fade = 1 - smooth((u - .79) / .21);
        double relief =
            .018 * std::sin(pi * v) - .032 * std::pow(1 - v, 4.) + .017 * band(v, .12, .26, .405, .68);
        if (k > 0)
            relief -= .038 * band(v, .26, .42, .61, .78) * (1 - smooth((u - .238) / .19));
        if (k < 0)
            relief -= .031 * band(v, .19, .31, .58, .70) * (1 - smooth((u - .51) / .16));
        double x = mix(width(z) - .030, sideX(z, mix(low, ridge(z), v)), u);
        return {t * x, y, z - corner(z, t) + k * (relief * fade + lift)};
    }
    // Screen feet, shoulder strip and tub edge agree at this curve.
    double glassWidth(double z) const {
        double t = clamp((z - d.front) / (d.rear - d.front));
        return d.footWidth + .012 * std::sin(t * pi) - (mid ? .099 : .037) * t * t;
    }
    double rail(double z) const { return glassWidth(z) / (width(z) - .030); }
    double foot(int k, double t) const {
        return (k < 0 ? d.front : d.rear) + k * (k < 0 ? .136 : open ? .048 : .100) * (1 - t * t);
    }
    V rim(int k, double t) const {
        auto z = foot(k, t);
        return top(z, t * rail(z));
    }

    void skin() {
        auto &m = body;
        // Leave a live opening for the tub, including the scuttle and
        // boot walls. Split the sides and bumpers exactly at hub height.
        // This keeps all the shared vertical samples identical, even at
        // the transition from the rocker to the opening above a tyre.
        constexpr int skirtRows = 6, shoulderRows = 13;
        for (int k : {-1, 1}) {
            m.patch(paint, white, 36, 22, Y, [&](double u, double v) {
                double t = 2 * u - 1, z = mix(foot(k, t), k * h, v);
                return top(z, t * rail(z));
            });
            m.patch(paint, white, 52, skirtRows, Z * k,
                    [&](double u, double v) { return end(k, -std::cos(pi * u), mix(sill(k * h), r, v)); });
            m.patch(paint, white, 52, shoulderRows, Z * k, [&](double u, double v) {
                double t = -std::cos(pi * u);
                return end(k, t, mix(r, crown(k * h, t), v));
            });
            m.patch(trim, seal, 28, 2, -Y, [&](double u, double v) {
                double t = 2 * u - 1;
                V p = end(k, t, sill(k * h));
                return blend(p, {p.x * .78, floor + .017, k * (hub + a - .01)}, v);
            });
            m.patch(trim, 0x10161e, 24, 3, -Z * k, [&](double u, double v) {
                V p = rim(k, u * 2 - 1);
                return blend(p, {p.x * .88, floor + .035, p.z - k * .052}, v);
            });
        }
        for (int s : {-1, 1}) {
            auto n = X * s;
            auto skinSpan = [&](double z0, double z1, int spans, int axle) {
                auto station = [&](double u) { return mix(z0, z1, axle ? .5 - .5 * std::cos(pi * u) : u); };
                m.patch(paint, white, spans, 9, Y, [&](double u, double v) {
                    auto z = station(u);
                    return top(z, s * mix(rail(z), 1., v));
                });
                if (!axle)
                    m.patch(paint, white, spans, skirtRows, n, [&](double u, double v) {
                        auto z = station(u);
                        return side(s, z, mix(sill(z), r, v));
                    });
                m.patch(paint, white, spans, shoulderRows, n, [&](double u, double v) {
                    auto z = station(u), y = axle ? r + a * std::sin(pi * u) : r;
                    return side(s, z, mix(y, ridge(z), v));
                });
            };
            skinSpan(-h, -hub - a, 10, 0);
            skinSpan(-hub - a, -hub + a, 26, -1);
            skinSpan(-hub + a, hub - a, 23, 0);
            skinSpan(hub - a, hub + a, 26, 1);
            skinSpan(hub + a, h, 10, 0);
            m.patch(trim, 0x151a21, 24, 4, -n, [&](double u, double v) {
                double z = mix(d.front, d.rear, u);
                V p = top(z, s * rail(z));
                return blend(p, {p.x * .86, floor + .023, z}, v);
            });
            for (int axle : {-1, 1}) {
                double c = axle * hub;
                auto lip = [&](double t, double radius, double gap) {
                    double z = c - radius * std::cos(pi * t), y = r + radius * std::sin(pi * t);
                    return side(s, z, y, std::min(gap, w - sideX(z, y)));
                };
                const double outer = .023 + (longGT ? .011 : .002);
                // A folded painted return over a recessed dark wheel well.
                m.patch(paint, white, 26, 4, n, [&](double u, double v) {
                    return lip(u, a + outer * v, d.flare * (1 - v * v) - .001 * v);
                });
                m.patch(trim, seal, 26, 2, -Y, [&](double u, double v) {
                    return lip(u, a, d.flare - v * (gear.halfTyre * 2 + .124));
                });
                m.patch(trim, seal, 26, 2, n, [&](double u, double v) {
                    double z = c - a * std::cos(pi * u), y = mix(sill(z), r + a * std::sin(pi * u), v);
                    return n * (gear.centerX - gear.halfTyre - .072) + Y * y + Z * z;
                });
                for (int k : {-1, 1}) {
                    double edge = c + k * a;
                    m.patch(trim, seal, 4, 2, -Z * k, [&](double u, double v) {
                        return side(s, edge, mix(sill(edge), r, u),
                                    d.flare - v * (gear.halfTyre * 2 + .124));
                    });
                    m.patch(paint, white, 4, 3, n, [&](double u, double v) {
                        return side(s, edge + outer * k * v, mix(sill(edge), r, u),
                                    d.flare * (1 - v * v) - .001 * v);
                    });
                }
                V caliper = n * (gear.centerX + gear.halfTyre * .413) + Y * (r + .015) + Z * (c + r * .404);
                m.box(trim, mid ? 0xffae20 : 0xb7251e, caliper, n * .011, Y * .068, Z * .031);
                for (int k : {-1, 1})
                    m.box(trim, mid ? 0xdda020 : 0xa41914, caliper + Y * (.061 * k) - Z * .008, n * .010,
                          Y * .027, Z * .022 - Y * (.009 * k));
                m.box(trim, silver, caliper + n * .012, n * .001, Y * .028, Z * .003);
            }
            // Close the long sill and form a swept, two-piece rocker.
            for (int i : {-1, 0, 1}) {
                double za = i < 0 ? -h : i > 0 ? hub + a : -hub + a;
                double zb = i < 0 ? -hub - a : i > 0 ? h : hub - a;
                m.patch(trim, 0x10161d, 12, 3, -Y, [&](double u, double v) {
                    double z = mix(za, zb, u);
                    V lip = side(s, z, sill(z));
                    return blend(lip, n * (w - .338) + Z * (lip.z - i * .024) + Y * (sill(z) + .008), v);
                });
                m.patch(trim, graphite, 12, 3, n, [&](double u, double v) {
                    double z = mix(za, zb, u);
                    double height = (i ? .040 : .064 + .071 * std::pow(u, 5));
                    return side(s, z, sill(z) + v * height,
                                .015 + (1 - v) * (i ? .014 : (longGT || mid ? .034 : .019)));
                });
            }
        }
        m.box(trim, seal, Y * (floor + .019), X * (w - .294), Y * .011, Z * (h - .222));
    }
    V roof(double u, double t) const {
        double span = d.headWidth + .023 * std::sin(u * pi) - (mid ? .050 : .024) * smooth(u);
        double rise = .030 * std::sin(pi * u) - (longGT ? .044 : .019) * u;
        double sweep = mix(-.087, .056, u) * (1 - t * t);
        return {t * span, d.roof - .019 + rise - .042 * t * t - .027 * std::pow(t, 8),
                mix(d.brow, d.back, u) + sweep};
    }
    V screen(int k, double t, double v) const {
        auto p = blend(rim(k, t), roof(k < 0 ? 0. : 1., t), v);
        double bow = std::sin(pi * v);
        return p + V{.015 * t, .013 + .028 * (1 - t * t), k * .021 * (1 - t * t)} * bow;
    }
    V window(int s, double u, double v) const {
        double z = mix(d.front, d.rear, u);
        V lower = top(z, s * rail(z));
        V p = blend(lower, roof(u, s), v);
        return p + V{.015 * s, .013, 0} * std::sin(pi * v);
    }

    void canopy() {
        auto &m = body;
        if (!open) {
            m.patch(hatch ? trim : paint, hatch ? 0x242930 : white, 15, 22, Y,
                    [&](double u, double v) { return roof(u, v * 2 - 1); });
            for (int s : {-1, 1}) {
                auto n = X * s;
                // Front and rear quarter pillars meet the same four curves
                // as the windows. The rear pillar broadens toward its sill.
                auto frontEdge = [&](double v) {
                    return .037 + (mid ? .050 : .031) * v + .048 * std::pow(v, 7.);
                };
                auto backEdge = [&](double v) {
                    return .835 + (longGT ? .043 : .072) * v - .048 * std::pow(v, 6.);
                };
                auto sideGlass = [&](double u, double v) {
                    return window(s, mix(frontEdge(v), backEdge(v), u), v);
                };
                m.patch(paint, white, 4, 14, n,
                        [&](double u, double v) { return window(s, u * frontEdge(v), v); });
                m.patch(paint, white, 8, 14, n,
                        [&](double u, double v) { return window(s, mix(backEdge(v), 1, u), v); });
                m.patch(glass, white, 20, 14, n, sideGlass);
                for (int edge : {0, 1}) {
                    m.line(trim, seal, .011, n, 18, [&](double u) { return sideGlass(u, edge); });
                    m.line(trim, seal, .011, n, 14, [&](double v) { return sideGlass(edge, v); });
                    m.line(trim, 0x2b333d, .007, n, 15, [&](double v) { return window(s, edge, v); });
                }
                if (hatch)
                    m.patch(trim, seal, 2, 12, n, [&](double u, double v) {
                        return sideGlass(.677 + u * .060 + .11 * v, v) + n * .004;
                    });
                m.line(trim, seal, .004, Y, 18, [&](double t) { return roof(t, .967 * s); });
            }
        }
        for (int k : {-1, 1}) {
            if (k > 0 && open)
                break;
            V face = (Y + Z * k).unit();
            m.patch(glass, white, 26, 12, face,
                    [&](double u, double v) { return screen(k, 2 * u - 1, v); });
            if (open) {
                // Seen from the cockpit in chase view. The standard fleet
                // glass culls backfaces, so the inner skin needs its own
                // inward normal and winding. Both use the same draw.
                m.patch(glass, white, 26, 12, -face,
                        [&](double u, double v) { return screen(k, u * 2 - 1, v) - face * .003; });
                V anchor = screen(-1, 0, .962);
                V mirror = anchor + Z * .043 - Y * .057;
                m.tube(trim, seal, {anchor, mirror}, .009, X);
                pod(mirror, {.108, .036, .020}, 0x171c24, 12, 4);
                m.ring(trim, 0x8899a8, mirror + Z * .016, mirror + Z * .016, X * .097, Y * .026, 1., 0.,
                       16);
            }
            for (int edge : {0, 1}) {
                m.line(trim, seal, .013, Z, 24, [&](double u) { return screen(k, 2 * u - 1, edge); });
                if (edge && open)
                    m.line(
                        trim, 0x363c45, .024, Z, 24, [&](double u) { return screen(k, 2 * u - 1, 1); }, 8);
            }
            for (int s : {-1, 1}) {
                m.line(trim, seal, open ? .026 : .012, X, 10, [&](double u) { return screen(k, s, u); }, 8);
                if (open)
                    m.line(trim, 0x9fa9b4, .005, X, 10, [&](double u) {
                        return screen(k, s, u) + (Y * .31 + X * (.81 * s) - Z * .49) * .024;
                    });
            }
            if (k < 0) {
                for (int s : {-1, 1}) {
                    auto blade = [&](double u) {
                        return screen(-1, -.413 + .772 * u + s * .414, .052 + .079 * u) + face * .011;
                    };
                    m.line(trim, seal, .009, Y, 7, blade);
                    m.tube(trim, graphite, {screen(-1, s * .45 - .29, .009), blade(.435)}, .011, Y);
                }
            }
        }
    }

    // Smooth moulded component. The signed normal selects the inside or
    // outside hemisphere even at the sharp return of the cut line.
    void pod(V at, V radii, Color col, int n = 14, int ny = 6, const char *role = trim) {
        for (int sign : {-1, 1})
            body.patch(role, col, n, ny, Y * sign, [&](double u, double v) {
                double az = u * 2 * pi, el = v * pi * .5;
                return at + V{radii.x * std::cos(az) * std::cos(el), sign * radii.y * std::sin(el),
                              radii.z * std::sin(az) * std::cos(el)};
            });
    }
    void interior() {
        auto &m = body;
        double dash = d.front + .094, bench = open ? .328 : mid ? .011 : longGT ? .451 : .269;
        double dashY = hatch ? .834 : mid ? .687 : open ? .690 : .742;
        double topY = hatch ? 1.241 : mid ? .988 : open ? .986 : 1.04;
        // The dashboard is a dark rolled cowl set below the windshield.
        pod(V{0, dashY - .039, dash}, {.70, .101, .147}, 0x1c222a, 20, 4);
        m.box(trim, 0x12181f, {0, .326, (d.front + d.rear) * .47}, X * .113, Y * .166,
              Z * ((d.rear - d.front) * .42));
        if (open) {
            m.box(trim, 0x2c3742, {0, .493, -.067}, X * .090, Y * .006, Z * .233);
            m.ring(trim, metal, {0, .495, -.111}, {0, .609, -.134}, X, -Z, .021, .014, 10);
            pod({0, .609, -.134}, {.039, .037, .036}, 0xbfb7a7, 10, 3);
            pod({.330, dashY + .019, dash + .052}, {.179, .091, .128}, graphite);
            m.box(trim, 0x0b141c, {0, .683, dash + .142}, X * .113, Y * .064, Z * .008);
            m.box(trim, 0x567386, {0, .685, dash + .151}, X * .103, Y * .054, Z * .002);
            // Anti-roll hoops have an uninterrupted opening above the seats.
            for (int s : {-1, 1}) {
                m.line(trim, 0x171d22, .016, X, 19, [&](double t) {
                    double z = mix(d.front, d.rear, t);
                    return top(z, s * rail(z), .002);
                });
                auto arch = [&](double u) {
                    return V{.349 * s + .213 * std::cos(pi * u), .873 + .255 * std::sin(pi * u),
                             .677 + .041 * std::sin(pi * u)};
                };
                for (int j : {0, 1}) {
                    V p = arch(j);
                    m.tube(trim, 0x48545b, {p - Y * .184, p}, .034, Z, 9);
                }
                m.line(trim, 0x536069, .034, Z, 18, arch, 9);
                // Rounded seat-back fairing fades into the boot.
                m.patch(paint, white, 12, 13, Y, [&](double u, double v) {
                    double z = mix(.851, 1.559, u);
                    double half = .226 * (1 - .553 * u);
                    double t = (s * .349 + half * (2 * v - 1)) / (width(z) - .030);
                    double bulge = std::pow(std::sin(pi * v), .93) * sq(1 - u);
                    return top(z, t, .142 * bulge - .003);
                });
                m.patch(trim, 0x171f28, 13, 2, -Z, [&](double u, double v) {
                    double t = (.349 * s + .226 * (2 * u - 1)) / (width(.851) - .030);
                    V p = top(.851, t, .142 * std::pow(std::sin(pi * u), .93) - .003);
                    return blend(p, {p.x, .614, .851}, v);
                });
            }
        }
        for (int s : {-1, 1}) {
            double x = .349 * s;
            pod({x, .354, bench - .138}, {.235, .079, .253}, 0x242a30, 12, 4);
            // Two bolstered buckets with a contrasting insert.
            m.patch(trim, 0x181d23, 14, 6, -Z, [&](double u, double v) {
                double q = 2 * u - 1;
                return V{x + q * (.238 - .047 * std::pow(v, 4.)), mix(.352, topY - .155, v),
                         bench + .158 * v - .139 * std::pow(q, 4.)};
            });
            for (int j : {-1, 1})
                pod({x + j * .176, .629, bench + .053}, {.055, .204, .080}, 0x30363d, 9, 4);
            pod({x, topY - .100, bench + .163}, {.142, .126, .068}, 0x272d36);
            if (open) {
                m.patch(trim, 0x7c3d28, 8, 5, -Z, [&](double u, double v) {
                    double q = (2 * u - 1) * .52;
                    return V{x + q * .206, mix(.434, .795, v),
                             bench + .021 + .086 * v - .117 * std::pow(q, 4.)};
                });
                for (int j : {-1, 1})
                    m.tube(trim, 0xc77953,
                           {{x + j * .077, .449, bench + .015}, {x + j * .077, .796, bench + .101}}, .004,
                           X);
            }
        }
        V wheelCentre{.349, dashY - .020, dash + .223};
        m.line(
            trim, 0x1a222a, .018, Z, 24,
            [&](double u) {
                return wheelCentre + X * (.152 * std::cos(u * 2 * pi)) +
                       (Y - Z * .334) * (.138 * std::sin(u * 2 * pi));
            },
            6);
        m.box(trim, graphite, wheelCentre, X * .146, Y * .017, Z * .012);
        m.ring(trim, seal, wheelCentre - Z * .125, wheelCentre + Z * .038, X, Y, .042, .052, 14);
        for (int k : {-1, 1}) {
            m.box(trim, 0x353d45, {k * .350, .521, bench + .189}, X * .132, Y * .137, Z * .043);
        }
        if (open)
            pilot(wheelCentre);
    }
    void pilot(V wheelCentre) {
        // A compact, seated driver is visible only in the open car. The
        // visor, seat, shoulder belts and hands use the existing trim pass.
        V p{.349, .951, .241};
        pod({.349, .653, .210}, {.198, .249, .129}, 0x2b343c);
        pod(p, {.137, .157, .160}, 0xe6e2d4, 20, 9);
        // Overlapping moulded chin guard, visor seal and side pivots.
        auto guard = [&](double u, double v) {
            double a = mix(-1.99, 1.99, u);
            double lower = .026 * sq(u * 2 - 1);
            return p + V{(.121 + .014 * v) * std::sin(a), -.126 + .093 * v + lower,
                         -(.172 + .009 * v) * std::cos(a) - .010};
        };
        body.patch(trim, 0xe2dfd0, 18, 5, -Z, guard);
        body.patch(trim, 0x1b2530, 18, 2, -Z,
                   [&](double u, double v) { return guard(u, .077 * v) - Z * .003; });
        body.patch(trim, 0x252b36, 6, 2, -Z,
                   [&](double u, double v) { return guard(.411 + .178 * u, .28 + .26 * v) - Z * .002; });
        for (int k : {-1, 1}) {
            V hinge = p + V{k * .137, .013, -.016};
            body.ring(trim, graphite, hinge, hinge + X * (k * .007), Y, Z * k, .022, .019, 12);
            body.ring(trim, silver, hinge + X * (k * .008), hinge + X * (k * .008), Y, Z * k, .011, 0., 12);
        }
        auto helmet = [&](double u, double v, double delta) {
            double az = mix(-1.45, 1.45, u), el = mix(-.218, .376, v);
            return p + V{(.137 + delta) * std::sin(az) * std::cos(el), .157 * std::sin(el),
                         -(.160 + delta) * std::cos(az) * std::cos(el)};
        };
        body.patch(trim, 0x0b121e, 18, 5, -Z, [&](double u, double v) { return helmet(u, v, .006); });
        body.patch(trim, 0x466a7d, 18, 2, -Z,
                   [&](double u, double v) { return helmet(u, .72 + .084 * v, .008); });
        for (int k : {-1, 1}) {
            body.patch(trim, 0xc0311d, 14, 3, Y, [&](double u, double v) {
                double x = k * (.024 + .019 * v), f = std::sqrt(1 - sq(x / .137));
                double angle = mix(-1.655, 1.113, u);
                return p + V{x, .159 * f * std::cos(angle), -.162 * f * std::sin(angle)};
            });
            V shoulder{.349 + .138 * k, .755, .211}, elbow{.349 + .209 * k, .600, .031};
            V hand = wheelCentre + X * (.152 * k) + Y * .020;
            body.tube(trim, 0x292f37, {shoulder, elbow, hand}, .061, X, 8);
            body.tube(trim, 0xb43923, {{.349 + .101 * k, .790, .125}, {.349 + .060 * k, .494, .088}}, .024,
                      X, 5);
            pod(hand, {.046, .054, .041}, 0x181e23, 9, 4);
        }
    }
    // Sample a moulded horizontal insert following the bumper, not a
    // flat card. fn(u) returns {transverse station, height, half-depth}.
    template <class Fn>
    void strip(int k, const char *role, Color col, Fn fn, double gap, int nx = 22, int ny = 4) {
        body.patch(role, col, nx, ny, Z * k, [&](double u, double v) {
            V p = fn(u);
            return end(k, p.x, p.y + (v * 2 - 1) * p.z, gap);
        });
    }
    // Fresnel rim, dark cup and emitter share one curved local lens.
    void jewel(int k, double t, double y, double rx, double ry, bool rear, double height = .018) {
        auto circle = [&](const char *role, Color col, double inner, double outer, double g1, double g2) {
            body.patch(role, col, 22, 1, Z * k, [&](double u, double v) {
                double r0 = mix(inner, outer, v), angle = u * 2 * pi;
                return end(k, t + rx * r0 * std::cos(angle), y + ry * r0 * std::sin(angle),
                           height + mix(g1, g2, v));
            });
        };
        circle(trim, graphite, .91, 1., .010, .001);
        circle(trim, rear ? 0x99252a : silver, .82, .91, .009, .010);
        circle(rear ? stop : head, white, .60, .82, .008, .009);
        circle(trim, rear ? 0x78101a : metal, .45, .60, .004, .008);
        circle(trim, rear ? 0x2f1118 : 0x3b454e, .001, .45, .001, .004);
        if (!rear)
            circle(head, white, .001, .277, .009, .007);
    }
    void lights() {
        auto &m = body;
        for (int s : {-1, 1}) {
            for (int k : {-1, 1}) {
                bool rear = k > 0;
                auto line = [&](double u) -> V {
                    double x, y, dy;
                    if (open) {
                        x = rear ? mix(.371, .943, u) : mix(.403, .948, u);
                        y = (rear ? .560 : .445) + (rear ? .040 : .033) * smooth(u);
                        dy = (rear ? .097 : .094) * std::sqrt(std::max(.0003, 1 - sq(u * 2 - 1)));
                    } else if (hatch) {
                        x = rear ? mix(.356, .987, u) : mix(.389, .970, u);
                        y = (rear ? .691 : .527) + (rear ? .044 : .060) * smooth(u);
                        dy = (rear ? .075 : .071) * (.57 + .48 * smooth(u / .36) - .40 * std::pow(u, 7));
                    } else if (longGT) {
                        x = rear ? mix(.025, .979, u) : mix(.541, .976, u);
                        y = rear ? .661 + .031 * smooth(u) + .010 * std::sin(u * 2 * pi)
                                 : .387 + .078 * smooth(u);
                        dy = (rear ? .053 : .058) * (.66 + .36 * smooth(u / .37) - .43 * std::pow(u, 5));
                    } else {
                        x = rear ? mix(.254, .971, u) : mix(.508, .958, u);
                        y = rear ? .619 + .098 * u : .334 + .097 * u;
                        dy = (rear ? .088 : .057) * (.61 + .48 * smooth(u / .38) - .63 * std::pow(u, 3));
                    }
                    return {s * x, y, dy};
                };
                strip(k, trim, 0x10141a, line, .009, 26, 4);
                for (int direction : {-1, 1}) {
                    // Return the upper and lower lens edges to the shell
                    // around the wrap, where a flat light would float.
                    m.patch(trim, 0x222933, 26, 2, Y * direction + Z * k, [&](double u, double v) {
                        auto p = line(u);
                        return end(k, p.x, p.y + direction * p.z * (1 + .077 * v), .009 - .010 * v);
                    });
                }
                strip(
                    k, trim, rear ? 0x55101b : 0x343c44,
                    [&](double u) {
                        V p = line(.022 + .951 * u);
                        return V{p.x, p.y, p.z * .77};
                    },
                    .014, 22, 3);
                if (open) {
                    if (rear) {
                        jewel(k, .555 * s, .574, .100, .067, true);
                        jewel(k, .777 * s, .592, .091, .064, true);
                    } else {
                        jewel(k, s * .618, .457, .102, .071, false);
                        jewel(k, s * .800, .476, .064, .044, false);
                    }
                } else if (rear && mid) {
                    // Three folded blades per lamp bank, inset into the
                    // smoked trapezoid. The break remains visible at speed.
                    for (int i = 0; i < 3; i++) {
                        double start = .072 + .28 * i;
                        strip(
                            k, stop, white,
                            [&](double u) {
                                V p = line(start + .17 * u);
                                return V{p.x, p.y + p.z * (1.19 * u - .602), .017 - .003 * u};
                            },
                            .023, 7, 1);
                    }
                } else {
                    auto led = [&](double from, double to, double vertical, double thickness) {
                        strip(
                            k, rear ? stop : head, white,
                            [&](double u) {
                                V p = line(mix(from, to, u));
                                return V{p.x, p.y + p.z * vertical,
                                         thickness * (1. - .48 * std::pow(u, 7))};
                            },
                            .023, 20, 1);
                    };
                    led(.040, .945, .46, rear ? .012 : .009);
                    if (rear && longGT)
                        led(.392, .898, -.27, .008);
                    if (!rear) {
                        for (int j = 0; j < (mid ? 4 : 2); j++) {
                            V p = line(.362 + j * .174);
                            if (mid) {
                                strip(
                                    -1, head, white,
                                    [&](double u) {
                                        V ledPoint = line(.189 + j * .151 + .081 * u);
                                        return V{ledPoint.x, ledPoint.y - .021 + .013 * u, .009};
                                    },
                                    .023, 4, 1);
                            } else
                                jewel(k, p.x, p.y - .022, .047, .025, false, .017);
                        }
                        V p = line(.781);
                        m.line(trim, 0xd77a18, .009, Y, 5,
                               [&](double t) { return end(k, p.x + s * .071 * t, p.y - .016, .021); });
                    }
                }
                if (hatch && rear) {
                    auto pendant = [&](double u) {
                        double q = .822 + .089 * u;
                        return V{s * q, .616 + .020 * u, .121 - .017 * u};
                    };
                    strip(k, trim, 0x201620, pendant, .015, 6, 5);
                    strip(
                        k, stop, white, [&](double u) { return V{s * (.865 + .027 * u), .622, .102}; },
                        .026, 3, 5);
                    strip(
                        k, stop, white,
                        [&](double u) {
                            V p = line(.177 + .675 * u);
                            return V{p.x, p.y - .025, .010};
                        },
                        .024, 12, 1);
                }
            }
        }
        // Present an unwarped TR number on a bevelled pocket with a small
        // lamp bar. The UV window is reserved by concept_trim.gd.
        double py = hatch ? .481 : open ? .366 : longGT ? .443 : .419;
        V p = end(1, 0, py, .021);
        m.box(trim, 0x0c1116, p, X * .228, Y * .068, Z * .014);
        m.box(trim, 0x414750, p + Y * .066 + Z * .007, X * .208, Y * .009, Z * .016);
        m.patch(
            trim, white, 1, 1, Z,
            [&](double u, double v) {
                return p + X * ((u - .5) * .414) + Y * ((v - .5) * .105) + Z * .015;
            },
            true);
        // Polished crest with an open centre; original mechanical insignia.
        for (int k : {-1, 1}) {
            double y = k > 0 ? (hatch    ? .743
                                : open   ? .616
                                : longGT ? .584
                                         : .653)
                             : (hatch    ? .592
                                : open   ? .510
                                : longGT ? .457
                                         : .399);
            for (int s : {-1, 1})
                m.patch(trim, silver, 4, 1, Z * k, [&](double u, double v) {
                    return end(k, s * (.012 + .068 * u), y + .017 * u + .012 * v, .013);
                });
        }
    }

    // Perimeter, recessed core and louvres on a ruled intake. End points
    // follow the bumper's return so the air dam has depth in profile.
    void duct(int k, V ll, V lr, V ul, V ur, int blades) {
        auto plan = [&](double u, double v) {
            auto p = blend(blend(ll, lr, u), blend(ul, ur, u), v);
            return end(k, p.x, p.y, p.z);
        };
        body.patch(trim, 0x080d13, 14, 7, Z * k,
                   [&](double u, double v) { return plan(u, v) + Z * (.008 * k); });
        for (int i : {0, 1}) {
            body.patch(trim, 0x1a222b, 14, 2, Z * k + Y * (i ? -1 : 1), [&](double u, double v) {
                return plan(u, i ? 1 - .085 * v : .085 * v) + Z * ((.031 - v * .021) * k);
            });
            body.patch(trim, 0x252c35, 8, 2, Z * k + X * (i ? -1 : 1), [&](double u, double v) {
                return plan(i ? 1 - .043 * v : .043 * v, u) + Z * ((.031 - v * .021) * k);
            });
            body.patch(trim, 0x111821, 14, 1, Y * (i ? 1 : -1),
                       [&](double u, double v) { return plan(u, i) + Z * (v * .031 * k); });
            body.patch(trim, graphite, 8, 1, X * (i ? 1 : -1),
                       [&](double u, double v) { return plan(i, u) + Z * (v * .031 * k); });
        }
        if (k < 0 && ll.x * lr.x < 0 && (mid || longGT)) {
            // Separate diamond cooling weave inside the main GT intake.
            const int cols = longGT ? 14 : 11, rows = longGT ? 4 : 3;
            for (int x = 0; x < cols; x++)
                for (int y = 0; y < rows; y++)
                    for (int sign : {-1, 1})
                        body.patch(trim, sign < 0 ? 0x28343c : 0x202933, 2, 1, -Z, [&](double u, double v) {
                            double a = .059 + .882 * (x + u) / cols;
                            double b = .111 + .758 * (y + (sign > 0 ? u : 1 - u) + .111 * v) / rows;
                            return plan(a, b) - Z * (.012 + .001 * sign);
                        });
        }
        for (int j = 1; j <= blades; j++) {
            double t = double(j) / (blades + 1);
            body.patch(trim, 0x2c353f, 10, 1, Z * k, [&](double u, double v) {
                return plan(.061 + .878 * u, t + .025 * v) + Z * ((.015 + .005 * v) * k);
            });
        }
    }
    void cooling() {
        auto &m = body;
        double bottom = sill(-h) + (longGT ? .019 : .039);
        double upper = hatch ? .485 : open ? .375 : longGT ? .409 : .306;
        double lo = hatch ? .633 : open ? .425 : longGT ? .469 : .463;
        double hi = hatch ? .492 : open ? .533 : longGT ? .549 : .291;
        duct(-1, {-lo, bottom, 0}, {lo, bottom, 0}, {-hi, upper, 0}, {hi, upper, 0}, hatch ? 5 : 4);
        if (hatch) {
            double y = .548;
            strip(
                -1, trim, seal, [&](double u) { return V{(u - .5) * .86, y, .027 - .009 * sq(u * 2 - 1)}; },
                .010);
        }
        for (int s : {-1, 1}) {
            double out = hatch ? .915 : .943, in = hatch ? .690 : open ? .629 : longGT ? .586 : .485;
            double y = hatch ? .447 : open ? .351 : longGT ? .326 : .290;
            duct(-1, {s * in, bottom + .004, 0}, {s * out, bottom + .012, 0},
                 {s * (in - .079), y - .015, 0}, {s * (out - .028), y + .028, 0}, 3);
            if (longGT || mid) {
                for (int j : {0, 1}) {
                    m.patch(trim, graphite, 10, 3, Y, [&](double u, double v) {
                        auto point = end(-1, s * (.753 + .232 * u), .218 + .056 * j + .052 * u, .006);
                        return point + V{.038 * v * s, .012 * v, -.040 * v * (1 - u)};
                    });
                }
            }
            if (!open) {
                double low = hatch ? .304 : .314, high = hatch ? .454 : mid ? .552 : .577;
                duct(1, {s * .454, low, 0}, {s * .866, low + .011, 0},
                     {s * (longGT ? .367 : .442), high, 0}, {s * .925, high - .010, 0}, hatch ? 2 : 4);
            }
        }
        // Splitter, moulded lower valance and a channelled diffuser.
        for (int k : {-1, 1}) {
            auto lip = [&](double u, double v) {
                double t = 2 * u - 1;
                double low = sill(k * h);
                V p = end(k, t, low + .003);
                double rise = k > 0 ? .036 * std::pow(t, 4.) : .009 * t * t;
                V nose = p + V{t * .017, -.021 + rise + v * .046,
                               k * (.064 + .008 * std::sin(v * pi) - .034 * v)};
                V skirt = side(t < 0 ? -1 : 1, k * h, low + v * .040, .015 + .014 * (1. - v));
                return blend(nose, skirt, smooth((std::abs(t) - .859) / .141));
            };
            m.patch(trim, 0x1e252d, 40, 4, Z * k, lip);
            for (int edge : {0, 1}) {
                m.patch(trim, edge ? 0x171d25 : 0x0b0f15, 40, 2, Y * (edge ? 1 : -1),
                        [&](double u, double v) {
                            auto p = lip(u, edge);
                            double taper = 1 - smooth((std::abs(2 * u - 1) - .853) / .147);
                            return p - Z * (k * v * .135 * taper) + Y * (edge ? .009 * v : .001 * v);
                        });
            }
        }
        double topY = hatch ? .289 : open ? .296 : .307;
        strip(
            1, trim, 0x11171d,
            [&](double u) {
                double t = u * 2 - 1;
                double depth = (topY - sill(h)) * .5 * (1 - .68 * smooth((std::abs(t) - .78) / .22));
                return V{t * .972, sill(h) + depth, depth};
            },
            .021, 40, 5);
        for (int j = -3; j <= 3; j++) {
            double x = j * (open ? .113 : .139);
            V at = end(1, x / (width(h) - .03), .204, .028);
            m.box(trim, 0x242a32, at - Z * .080, X * .008, Y * (hatch ? .049 : .061), Z * .117 + Y * .016);
        }
        for (int s : {-1, 1}) {
            double tx = open ? .706 : mid ? .661 : hatch ? .736 : .752;
            for (int j = 0; j < (longGT ? 2 : 1); j++) {
                V p = end(1, s * (tx - .149 * j), hatch ? .248 : open ? .237 : .233, .037);
                double rx = longGT ? .056 : mid ? .106 : .075, ry = longGT ? .052 : .054;
                auto tip = [&](Color col, double a0, double a1, double z0, double z1) {
                    m.ring(trim, col, p + Z * z0, p + Z * z1, X * rx, Y * ry, a0, a1, 22);
                };
                tip(0x080b10, 1.24, 1.04, -.035, .007);
                tip(0x626873, 1.02, .991, -.009, .020);
                tip(0xc0bbb1, .991, .812, .020, .020);
                tip(0x43484e, .812, .746, .019, .003);
                tip(0x090b0e, .746, 0, .005, .005);
            }
        }
    }
    void personalisation() {
        // Aligned vinyl stripes remain one optional, shadowless surface.
        auto ribbon = [&](int k, double x, double half, Color col) {
            film.patch(trim, col, 5, 27, Y, [&](double u, double v) {
                double t = x + (2 * u - 1) * half;
                double z = mix(k * (h - .024), foot(k, t) + k * .057, v);
                return top(z, t * rail(z), .0045);
            });
        };
        if (open) {
            for (int k : {-1, 1}) {
                ribbon(k, -.095, .081, 0xf1dec5);
                ribbon(k, .095, .081, 0xf1dec5);
            }
        } else if (longGT) {
            for (int k : {-1, 1}) {
                ribbon(k, -.141, .131, 0xe5e4dc);
                ribbon(k, -.311, .019, 0xeaaa33);
                ribbon(k, .033, .017, 0x162635);
            }
        } else if (hatch) {
            ribbon(-1, -.198, .139, 0x202532);
            ribbon(-1, -.019, .023, 0xf6f3df);
        } else {
            for (int s : {-1, 1})
                film.patch(trim, 0x59f0d4, 4, 21, Y, [&](double u, double v) {
                    double z = mix(-h + .191, d.front - .193, v);
                    return top(z, s * (.131 + .499 * v + .038 * u), .005);
                });
        }
    }

    void doors() {
        auto &m = body;
        for (int s : {-1, 1}) {
            V n = X * s;
            const double leading = hatch ? -.754 : open ? -.568 : longGT ? -.604 : -.835;
            const double trailing = hatch ? .615 : open ? .633 : longGT ? .790 : .335;
            const double lower1 = hatch ? -.741 : open ? -.528 : longGT ? -.478 : -.782;
            const double lower2 = hatch ? .518 : open ? .502 : longGT ? .531 : .025;
            auto edgeY = [&](double z) {
                return floor + .105 +
                       (longGT || mid ? .115 : .042) * sq(clamp((z - lower1) / (lower2 - lower1)));
            };
            for (int k : {-1, 1}) {
                double start = k < 0 ? leading : trailing, toe = k < 0 ? lower1 : lower2;
                auto path = [&](double t) {
                    if (t < .2) {
                        V p = top(start, s * mix(rail(start), 1., t / .2));
                        return p + Y * (.0027 * (1. - t / .2)) + n * (.0027 * t / .2);
                    }
                    double u = (t - .2) / .8;
                    double z = mix(start, toe, smooth(u)) - .064 * k * std::pow(u, 8);
                    return side(s, z, mix(ridge(z), edgeY(z), std::sin(u * pi * .5)), .003);
                };
                m.line(trim, 0x191c22, .0038, Z, 35, path);
            }
            m.line(trim, 0x15191e, .0041, n, 24, [&](double u) {
                auto z = mix(lower1 + .064, lower2 - .064, u);
                return side(s, z, edgeY(z), .004);
            });
            // Body-colour flush handle over a shallow black thumb well.
            double zHandle = trailing - .154;
            double yHandle = ridge(zHandle) - .093;
            auto grip = [&](double u, double v, double shift) {
                auto z = zHandle + .156 * (u - .5);
                auto y = yHandle + .019 * (u - .5) + v * .018 * std::sqrt(std::max(0., 1. - sq(u * 2 - 1)));
                return side(s, z, y, shift);
            };
            m.patch(trim, 0x191f26, 11, 3, n, [&](double u, double v) { return grip(u, 2 * v - 1, .006); });
            m.patch(trim, open ? 0xadb1b1 : 0x6a7176, 10, 3, n,
                    [&](double u, double v) { return grip(.076 + .852 * u, v * .83, .013); });
            // Recessed fuel door on the offside. The GTs use a quicker
            // visible competition filler in the upper fender.
            if (s < 0 && (open || hatch)) {
                auto fill = [&](double t) {
                    auto z = hub + .259 + .067 * std::cos(2 * pi * t);
                    auto y = ridge(hub + .259) - .113 + .067 * std::sin(2 * pi * t);
                    return side(s, z, y, .001);
                };
                m.line(trim, 0x1d242a, .0039, n, 20, fill);
            }
            if (s < 0 && !open && !hatch) {
                auto p = top(hub + .285, -.807, .009);
                auto normal = (Y + Z * .082 - n * .047).unit();
                for (auto [r0, r1, dz, col] :
                     std::array<std::array<double, 4>, 3>{{{.083, .069, .003, 0x1e262d},
                                                           {.070, .056, .004, 0x8c9596},
                                                           {.057, 0., .004, 0x303943}}}) {
                    auto at = p + normal * dz;
                    m.ring(trim, Color(col), at, at, X, Z * -1, r0, r1, 22);
                }
                m.box(trim, silver, p + Y * .006, X * .032, Y * .004, Z * .006);
            }
            double mirrorZ = leading + .038;
            double mirrorY = ridge(mirrorZ) + (hatch ? .104 : open ? .089 : .092);
            V base = top(mirrorZ, s * mix(rail(mirrorZ), 1., .359));
            V centre = n * (w + .027) + Z * (mirrorZ - .020) + Y * mirrorY;
            m.tube(trim, 0x1b242b,
                   {base - Y * .012, base + Y * .021 + n * .049, centre - n * .057 - Y * .014}, .022, Z, 7);
            pod(base + Y * .004, {.048, .020, .085}, 0x1c222a, 10, 4);
            // Teardrop pod with an inset, elliptic rear-facing mirror.
            auto cap = [&](double u, double v) {
                auto t = 2 * pi * u;
                double f = .024 + .976 * std::sin(v * pi * .58);
                return centre + V{.093 * std::cos(t) * f, .054 * std::sin(t) * f,
                                  mix(-.105, .041, v) + .017 * std::cos(t) * s};
            };
            m.patch((open || hatch) ? paint : trim, (open || hatch) ? white : 0x2b3238, 18, 7, -Z, cap);
            m.patch(trim, 0x121820, 18, 2, Z,
                    [&](double u, double v) { return blend(cap(u, 1.), centre + Z * .042, .197 * v); });
            m.patch(trim, 0x879cac, 18, 3, Z, [&](double u, double v) {
                return blend(cap(u, 1.), centre + Z * .057, .192 + .808 * v);
            });
            // Rolled rocker with a finished rear kick, separate from the
            // door pressing. The two GTs have an exposed carbon edge.
            auto skirt = [&](double u, double v) {
                double z = mix(-hub + a + .014, hub - a - .014, u);
                double y = sill(z) + .041 + .019 * v + std::pow(u, 5) * .064;
                return side(s, z, y, (mid || longGT ? .042 : .026) + .006 * std::sin(pi * v));
            };
            m.patch(trim, open ? 0x72757a : 0x3d444d, 21, 2, n, skirt);
            if (longGT || mid) {
                m.patch(trim, 0x1d252e, 21, 3, Y, [&](double u, double v) {
                    auto p = skirt(u, 0.);
                    return p + n * (v * .056) - Y * (v * .031);
                });
            }
        }
    }

    void bonnet() {
        auto &m = body;
        for (int s : {-1, 1}) {
            // A real opening line wraps across both corners of the hood.
            auto seam = [&](double u) {
                double z = mix(-h + .055, d.front - .091, u);
                double t = (mid ? .505 : open ? .595 : .621) + u * .093;
                return top(z, s * t, .002);
            };
            m.line(trim, 0x1b2026, .0036, X, 32, seam);
            if (open || hatch) {
                auto boot = [&](double u) {
                    return top(mix(d.rear + .048, h - .043, u), s * mix(.719, .638, u), .002);
                };
                m.line(trim, 0x17212b, .004, Z, 16, boot);
            }
            // Raked extractor vents on either side of the GT's power bulge.
            if (longGT) {
                auto vent = [&](double u, double v) {
                    double z = mix(-1.877, -1.099, u);
                    double t = .224 + .112 * u + v * (.216 - .060 * u);
                    return top(z, s * t, .007);
                };
                m.patch(trim, seal, 17, 7, Y, vent);
                for (int i = 0; i < 6; i++) {
                    double b = .065 + i * .148;
                    m.patch(trim, 0x3f4853, 3, 7, Y, [&](double u, double v) {
                        return vent(b + .085 * u, .041 + .915 * v) + Y * (.004 + .022 * u);
                    });
                    m.patch(trim, 0x141b22, 1, 6, Z, [&](double u, double v) {
                        return vent(b + .085, .041 + .915 * v) + Y * (.026 * u);
                    });
                }
                // Three narrow slots follow the shoulder over each wheel.
                for (int j = 0; j < 3; j++) {
                    m.patch(trim, 0x151c24, 4, 6, Y, [&](double u, double v) {
                        return top(-hub + .119 * j + .060 * u + .034 * v, s * (.748 + .148 * v), .006);
                    });
                }
            }
            if (mid) {
                // Daylight blades climb each fender, replacing the frontal
                // twin-eye motif of the longer, front-engine GT.
                auto blade = [&](double u, double v) {
                    auto z = mix(-h + .021, -h + .442, u);
                    auto t = .618 + .143 * u + (.243 - .185 * u) * v;
                    return top(z, t * s, .008);
                };
                m.patch(trim, 0x141923, 16, 8, Y, blade);
                for (int j = 0; j < 2; j++)
                    m.patch(head, white, 14, 2, Y, [&](double u, double v) {
                        return blade(.083 + .829 * u, .15 + .485 * j + .125 * v) + Y * .005;
                    });
            }
        }
        m.line(trim, 0x181d22, .0036, Z, 28, [&](double u) {
            return top(-h + .055, (2 * u - 1) * (mid ? .505 : open ? .595 : .621), .002);
        });
        if (open || hatch)
            m.line(trim, 0x1b2228, .004, Z, 25,
                   [&](double u) { return top(h - .043, (2 * u - 1) * .638, .002); });
    }
    void hatchback() {
        auto &m = body;
        // A short, cantilevered roof extension over a vertical tailgate.
        auto foil = [&](double u, double v) {
            double t = 2 * u - 1;
            V p = roof(.916, t);
            double ext = .358 - .055 * t * t;
            return p + V{t * (.018 + .048 * v), .008 - .016 * v + .029 * sq(v), v * ext};
        };
        m.patch(trim, 0x222b34, 20, 7, Y, foil);
        m.patch(trim, 0x101820, 20, 7, -Y, [&](double u, double v) { return foil(u, v) - Y * .034; });
        m.patch(trim, 0x293039, 20, 2, Z, [&](double u, double v) { return foil(u, 1) - Y * (.034 * v); });
        m.patch(stop, white, 12, 1, Z, [&](double u, double v) {
            return foil(.292 + .416 * u, 1) - Y * (.009 + .015 * v) + Z * .002;
        });
        for (int s : {-1, 1}) {
            m.patch(trim, 0x161e28, 7, 2, X * s, [&](double u, double v) {
                return foil(s > 0 ? 1. : 0., u) - Y * (v * (.066 + .109 * u));
            });
            m.patch(trim, 0x232931, 7, 2, X * s, [&](double u, double v) {
                return foil(s > 0 ? .987 : .013, u) - Y * (v * (.065 + .105 * u));
            });
            m.line(trim, 0x111820, .005, X, 26,
                   [&](double t) { return end(1, s * (.591 + .078 * t), mix(.579, .886, t), .003); });
        }
        m.line(trim, seal, .005, Y, 25, [&](double u) { return end(1, (2 * u - 1) * .591, .579, .004); });
        m.line(trim, 0x11171f, .012, Y, 10,
               [&](double t) { return screen(1, -.085 + .628 * t, .192 + .016 * t) + Z * .013; });
        m.tube(trim, 0x303841, {screen(1, 0, .069) + Z * .014, screen(1, .273, .194) + Z * .020}, .014, Y);
        m.box(trim, 0x1b2126, end(1, 0, .629, .010), X * .092, Y * .015, Z * .015);
    }
    void airfoil() {
        auto &m = body;
        // An asymmetric section. The rounded nose, lower camber, Gurney
        // lip and upright end plates read at both follow and orbit angles.
        auto wing = [&](double u, double v, int face) {
            double t = 2 * u - 1;
            double y = 1.183 + .025 * t * t + .076 * v * v - .009 * v;
            double z = 1.883 + .052 * t * t + .317 * v;
            double thickness = .005 + .019 * std::sqrt(std::max(0., v * (1 - v))) * (2.1 - v);
            return V{t * .951, y + face * thickness, z};
        };
        for (int s : {-1, 1}) {
            m.patch(trim, s > 0 ? 0x293039 : 0x141b23, 25, 10, Y * s,
                    [&](double u, double v) { return wing(u, v, s); });
            m.patch(trim, graphite, 25, 1, Z * s, [&](double u, double v) {
                return blend(wing(u, s > 0 ? 1. : 0., -1), wing(u, s > 0 ? 1. : 0., 1), v);
            });
        }
        m.line(trim, graphite, .009, Y, 23, [&](double u) { return wing(u, 1, 1) + Y * .006; });
        for (int s : {-1, 1}) {
            auto n = X * s;
            // Swan-neck mount bolts to the top skin. There is clear air
            // under the long section from the boot lip to the trailing edge.
            auto neck = [&](double u, double v, double dx) {
                std::array<V, 5> points{V{s * .423, .814, 1.954}, V{s * .434, 1.043, 1.842},
                                        V{s * .438, 1.195, 1.804}, V{s * .438, 1.247, 1.892},
                                        V{s * .438, 1.205, 2.037}};
                std::array<V, 5> edge{V{0, 0, .118}, V{0, .001, .092}, V{0, -.016, .057}, V{0, -.029, .001},
                                      V{0, -.029, -.040}};
                int i = std::min(3, int(4 * u));
                double t = 4 * u - i;
                return blend(points[i], points[i + 1], t) + blend(edge[i], edge[i + 1], t) * v + n * dx;
            };
            for (int k : {-1, 1}) {
                m.patch(trim, 0x343a43, 4, 2, n * k,
                        [&](double u, double v) { return neck(u, v, .014 * k); });
                m.patch(trim, 0x1e242e, 4, 1, Z * k,
                        [&](double u, double v) { return neck(u, (1. + k) * .5, .014 * (2 * v - 1)); });
            }
            V mount = top(1.998, s * .424 / (width(1.998) - .030));
            m.box(trim, 0x202933, mount + Y * .008, X * .047, Y * .014, Z * .116 - Y * .005);
            for (int j : {-1, 1}) {
                V stud = mount + Y * .024 + (Z * .086 - Y * .004) * j;
                m.ring(trim, metal, stud, stud, X, -Z, .009, 0., 8);
            }
            m.box(trim, 0x1a222a, {s * .438, 1.218, 1.993}, X * .038, Y * .008, Z * .071);
            auto cap = [&](double u, double v, double dx) {
                return V{s * (.951 + dx), 1.098 + .081 * u + .190 * v - .055 * std::pow(1 - u, 5),
                         1.893 + .451 * u - .055 * v};
            };
            for (int k : {-1, 1}) {
                m.patch(trim, 0x20262e, 9, 3, n * k,
                        [&](double u, double v) { return cap(u, v, .008 * k); });
                m.patch(trim, graphite, 9, 1, Y * k,
                        [&](double u, double v) { return cap(u, (k + 1) * .5, .008 * (2 * v - 1)); });
                m.patch(trim, 0x414955, 3, 1, Z * k,
                        [&](double u, double v) { return cap((k + 1) * .5, u, .008 * (2 * v - 1)); });
            }
            m.patch(trim, 0xb33a2d, 6, 1, n,
                    [&](double u, double v) { return cap(.205 + .766 * u, .823 + .049 * v, .009); });
            m.patch(trim, 0x939ea1, 6, 1, n,
                    [&](double u, double v) { return cap(.284 + .678 * u, .722 + .042 * v, .009); });
        }
    }
    void engineCover() {
        auto &m = body;
        auto bay = [&](double u, double v) {
            double z = mix(.923, 1.854, u);
            double t = (2 * v - 1) * (.505 + .082 * u);
            return top(z, t, .008);
        };
        m.patch(trim, 0x0e151c, 19, 17, Y, bay);
        for (int i = 0; i < 7; i++) {
            double t = .045 + i * .132;
            m.patch(trim, 0x303942, 4, 14, Y, [&](double u, double v) {
                return bay(t + .079 * u, .041 + .918 * v) + Y * (.006 + .032 * u);
            });
            m.patch(trim, 0x131a24, 1, 14, Z,
                    [&](double u, double v) { return bay(t + .079, .041 + .918 * v) + Y * (.036 * u); });
        }
        for (int s : {-1, 1}) {
            // Large open arches leave light visible between the roof,
            // engine grille and quarter panels. The end lands in the haunch.
            auto arch = [&](double u, double v) {
                auto start = roof(.863, .922 * s);
                auto finish = top(1.967, .781 * s);
                double angle = 2 * pi * v, bulge = std::sin(pi * u);
                double join = .086 * smooth((u - .69) / .31) + .048 * (1 - smooth(u / .105));
                V centre = blend(start, finish, u) + V{.027 * s * bulge, .050 * bulge - .024 - join, 0};
                return centre + V{s * (.086 + .024 * u) * std::cos(angle),
                                  (.049 + .043 * u) * std::sin(angle) + .016 * std::cos(angle),
                                  .024 * std::cos(angle)};
            };
            m.patch(paint, white, 22, 8, Y, [&](double u, double v) { return arch(u, v * .5); });
            m.patch(trim, 0x202832, 22, 8, -Y, [&](double u, double v) { return arch(u, .5 + v * .5); });
            m.line(trim, 0x101923, .008, Y, 19,
                   [&](double u) { return bay(u, s > 0 ? 1. : 0.) + Y * .003; });
        }
        auto blade = [&](double u, double v) {
            auto t = (2 * u - 1) * .893;
            auto p = top(1.987 + .160 * v, t);
            return p + Y * (.004 + .059 * sq(v) + .023 * t * t * v);
        };
        m.patch(trim, 0x252d36, 28, 5, Y, blade);
        m.patch(trim, 0x161f28, 28, 2, Z,
                [&](double u, double v) { return blend(blade(u, 1.), top(2.156, (2 * u - 1) * .893), v); });
        m.line(stop, white, .008, Y, 14,
               [&](double u) { return blade(.343 + .314 * u, 1.) + Z * .003 - Y * .017; });
    }
    void aero() {
        if (hatch) {
            hatchback();
            return;
        }
        if (open) {
            body.line(stop, white, .008, Y, 12,
                      [&](double u) { return end(1, (u - .5) * .457, .666, .007); });
            return;
        }
        if (longGT)
            airfoil();
        else
            engineCover();
        for (int s : {-1, 1}) {
            auto n = X * s;
            // Door scallop, exposed vanes and a raised intake surround.
            // The flush surface at the mouth meets the side at both ends.
            auto inlet = [&](double u, double v) {
                double a0 = mid ? mix(.048, .377, v) : mix(-.948, -.962, v);
                double b0 = mid ? mix(.712, .853, v) : mix(-.587, -.731, v);
                double z = mix(a0, b0, u);
                double bottom = mid ? .272 + .061 * u : .274 + .053 * u;
                double upper = mid ? .578 + .145 * u : .682 - .108 * u;
                return side(s, z, mix(bottom, upper, v), .009);
            };
            body.patch(trim, 0x0c141b, 15, 9, n, inlet);
            auto frame = [&](double u, double v) {
                double t = mid ? 1. - .192 * u : .182 * u;
                auto p = inlet(t, v);
                double f = std::sin(pi * v);
                return p + n * ((mid ? .087 : .057) * f * (1. - u * u) + .002);
            };
            body.patch(paint, white, 6, 12, n, frame);
            body.patch(trim, graphite, 2, 12, Z * (mid ? -1 : 1),
                       [&](double u, double v) { return blend(inlet(mid ? 1. : 0., v), frame(0., v), u); });
            for (int j = 1; j <= 3; ++j) {
                double t = .213 * j;
                body.patch(trim, 0x39434d, 12, 2, n, [&](double u, double v) {
                    return inlet(.080 + .831 * u, t + .019 * v) + n * (.009 + .004 * v);
                });
            }
            body.line(trim, 0x2e3742, .007, n, 12, [&](double u) { return inlet(u, .997); });
        }
    }
    // Real splitters, lenses and pipes project beyond the unstamped
    // panel. Reserve their space by remapping only the last portion of
    // each overhang. Wheel arches, hubs and suspension anchors stay put.
    // The inverse transpose keeps the highlight aligned with the skin.
    void fitBumpers(Mesh &m) const {
        double fixed = hub + a + .045;
        for (auto &pair : m.groups)
            for (auto &v : pair.second.verts) {
                double dz = excess[v.p.z > 0];
                if (std::abs(v.p.z) <= fixed || dz <= 0.)
                    continue;
                double span = h + dz - fixed, t = clamp((std::abs(v.p.z) - fixed) / span);
                double slope = 1. - dz * 6 * t * (1. - t) / span;
                demand(slope > .60, "bumper compression too high");
                v.p.z -= std::copysign(dz * smooth(t), v.p.z);
                v.n.z /= slope;
                v.n = v.n.unit();
            }
    }
    void finishEnvelope() {
        for (const auto &pair : body.groups)
            for (const auto &v : pair.second.verts) {
                auto &dz = excess[v.p.z > 0];
                dz = std::max(dz, std::abs(v.p.z) - h);
                demand(std::abs(v.p.x) <= w + .125, "mirror exceeds design envelope");
                demand(v.p.y >= .052, "body below road clearance");
            }
        fitBumpers(body);
        fitBumpers(film);
        for (const auto &pair : body.groups)
            for (const auto &v : pair.second.verts)
                demand(std::abs(v.p.z) < h + 1e-7, "body beyond declared length");
        demand(body.groups.size() == 5 && film.groups.size() == 1, "unexpected road materials");
    }
    // Side numbers are geometric, pre-bent to each door and legible on
    // both sides. Side, roof and bonnet share one switchable trim draw.
    void raceNumber(int s) {
        double centre = mid ? -.300 : longGT ? .043 : hatch ? -.121 : .005;
        double height = hatch ? .565 : open ? .462 : longGT ? .528 : .514;
        double scale = hatch ? .237 : open ? .202 : longGT ? .239 : .197;
        Color ivory = 0xf2ebd9, dark = 0x142032, ink = mid ? 0x192338 : 0x101922;
        Color paper = mid ? 0x65e4d3 : ivory;
        auto place = [&](double x, double y, double gap) {
            double z = centre - s * scale * (x + .115 * y);
            return side(s, z, height + scale * y, gap);
        };
        auto quad = [&](V a, V b, V c, V d0, Color col, double lift, int n) {
            film.patch(trim, col, n, n, X * s, [&](double u, double v) {
                V p = blend(blend(a, b, u), blend(d0, c, u), v);
                return place(p.x, p.y, lift);
            });
        };
        auto tile = [&](double a, double b, double c, double e, Color col, double lift, int n = 3) {
            quad({a, b, 0}, {c, b, 0}, {c, e, 0}, {a, e, 0}, col, lift, n);
        };
        if (open) {
            auto disc = [&](double inner, double outer, Color col, double depth) {
                film.patch(trim, col, 32, 6, X * s, [&](double u, double v) {
                    double theta = u * 2 * pi, r0 = mix(inner, outer, v);
                    return place(r0 * (std::cos(theta) - .115 * std::sin(theta)), r0 * std::sin(theta),
                                 depth);
                });
            };
            disc(.779, .831, dark, .005);
            disc(.001, .786, ivory, .006);
        } else {
            tile(-.833, -.592, .833, .636, dark, .005, 10);
            tile(-.788, -.548, .788, .489, paper, .008, 10);
            tile(-.774, .524, -.085, .577, hatch ? 0xf88032 : mid ? 0x66eedb : 0xe4a33e, .009, 5);
            for (int j = 0; j < 3; j++) {
                double q = .494 + j * .088;
                tile(q, .525, q + .047, .576, ivory, .009, 2);
            }
        }
        auto digit = [&](int n, double x) {
            auto ring = [&](double y, double rx, double ry) {
                film.patch(trim, ink, 28, 3, X * s, [&](double u, double v) {
                    double a = 2 * pi * u;
                    auto flat = [](double t) { return std::copysign(std::pow(std::abs(t), .626), t); };
                    return place(x + flat(std::cos(a)) * (rx - v * .138),
                                 y + flat(std::sin(a)) * (ry - v * .136), .011);
                });
            };
            if (n == 0) {
                ring(-.023, .255, .401);
            } else if (n == 1) {
                tile(x - .058, -.414, x + .103, .373, ink, .011, 5);
                quad({x - .221, .131, 0}, {x - .040, .205, 0}, {x - .040, .374, 0}, {x - .221, .272, 0},
                     ink, .011, 3);
                tile(x - .201, -.414, x + .202, -.281, ink, .011);
            } else if (n == 9) {
                ring(.119, .254, .257);
                quad({x - .164, -.414, 0}, {x + .021, -.414, 0}, {x + .248, .060, 0}, {x + .068, .036, 0},
                     ink, .011, 4);
            } else if (n == 2) {
                tile(x - .226, .232, x + .185, .373, ink, .011);
                tile(x + .091, .009, x + .239, .314, ink, .011);
                quad({x - .232, -.309, 0}, {x - .053, -.309, 0}, {x + .239, .014, 0}, {x + .108, .119, 0},
                     ink, .011, 4);
                tile(x - .233, -.415, x + .243, -.275, ink, .011);
            }
        };
        digit(d.number / 10, -.306);
        digit(d.number % 10, .294);
    }
    void racingFilm() {
        for (int s : {-1, 1}) {
            raceNumber(s);
            auto stripe = [&](double start, double endZ, double offset, double thick, Color col) {
                film.patch(trim, col, 24, 3, X * s, [&](double u, double v) {
                    double z = mix(start, endZ, u);
                    double y = floor + offset + v * thick + (longGT ? .105 : mid ? .039 : .033) * u * u;
                    return side(s, z, y, .005);
                });
            };
            if (hatch) {
                stripe(-.819, .813, .125, .082, 0x253141);
                stripe(-.819, .813, .212, .015, 0xf2eee1);
                for (int j = 0; j < 3; j++)
                    film.patch(trim, j == 0 ? 0xf3efdf : 0x242e3a, 6, 8, X * s, [&](double u, double v) {
                        double z = .251 + j * .116 + .075 * u + .196 * v;
                        return side(s, z, .374 + .294 * v, .005);
                    });
            } else if (open) {
                stripe(-.680, .678, .124, .017, 0xdccbb3);
            } else if (longGT) {
                stripe(-.467, .941, .086, .046, 0xe7e3d8);
                stripe(-.467, .941, .139, .016, 0xf3b33a);
            } else {
                stripe(-.814, .170, .095, .052, 0x60ecd7);
                film.patch(trim, 0x58dcca, 18, 3, Y, [&](double u, double v) {
                    double z = mix(.940, 1.870, u);
                    return top(z, s * (.899 + .035 * v), .007);
                });
            }
        }
        if (longGT) {
            for (auto stroke : std::array<V, 3>{V{-.126, .125, 0}, V{-.298, .018, 1}, V{.037, .015, 2}}) {
                Color col = stroke.z == 0 ? 0xe5e4dc : stroke.z == 1 ? 0xeaaa33 : 0x162635;
                film.patch(trim, col, 13, 5, Y, [&](double u, double v) {
                    return roof(.030 + .94 * u, stroke.x + stroke.y * (2 * v - 1)) + Y * .004;
                });
            }
        }
    }
    Mesh caster() const {
        Mesh m;
        m.patch(trim, white, 28, 12, Y, [&](double u, double v) { return top(mix(-h, h, u), 2 * v - 1); });
        if (!open)
            m.patch(trim, white, 6, 8, Y, [&](double u, double v) { return roof(u, 2 * v - 1); });
        for (int s : {-1, 1}) {
            m.patch(trim, white, 10, 4, Z * s, [&](double u, double v) {
                double t = 2 * u - 1;
                return end(s, t, mix(sill(h * s), crown(h * s, t), v));
            });
            m.patch(trim, white, 24, 3, X * s, [&](double u, double v) {
                double z = mix(-h, h, u);
                return side(s, z, mix(sill(z), ridge(z), v));
            });
            if (!open || s < 0)
                m.patch(trim, white, 8, 4, Z * s,
                        [&](double u, double v) { return screen(s, 2 * u - 1, v); });
            if (!open)
                m.patch(trim, white, 8, 4, X * s, [&](double u, double v) { return window(s, u, v); });
        }
        if (longGT) {
            m.box(trim, white, {0, 1.212, 2.053}, X * .946, Y * .013, Z * .146 + Y * .028);
            for (int s : {-1, 1}) {
                m.box(trim, white, {.432 * s, 1.031, 1.931}, X * .016, Y * .185 - Z * .044, Z * .035);
                m.box(trim, white, {.951 * s, 1.226, 2.090}, X * .007, Y * .100, Z * .205 + Y * .036);
            }
        } else if (open) {
            for (int s : {-1, 1}) {
                m.box(trim, white, {.349 * s, .875, .478}, X * .119, Y * .118, Z * .057);
                m.line(
                    trim, white, .034, Z, 9,
                    [&](double u) {
                        return V{.349 * s + .213 * std::cos(pi * u), .873 + .255 * std::sin(pi * u),
                                 .677 + .041 * std::sin(pi * u)};
                    },
                    4);
            }
        } else if (hatch) {
            m.box(trim, white, {0, 1.374, 1.312}, X * .594, Y * .013, Z * .156);
        }
        fitBumpers(m);
        return m;
    }
    void check() const {
        for (int k : {-1, 1}) {
            for (int i = 0; i <= 120; i++) {
                double t = double(i) / 120;
                double z = k * hub + a * std::cos(pi * t);
                demand(ridge(z) - r - a * std::sin(pi * t) > .039, "insufficient tyre clearance");
                V p = top(k * h, t);
                demand((p - end(k, t, p.y)).len() < 1e-7, "split at bonnet");
                double y = mix(sill(k * h), ridge(k * h), t);
                demand((side(1, k * h, y) - end(k, 1, y)).len() < 1e-7, "split at bumper");
                auto q = top(mix(-h, h, t), 1);
                demand((side(1, mix(-h, h, t), q.y) - q).len() < 1e-7, "split at shoulder");
                if (!open) {
                    demand((screen(k, 1, t) - window(1, k > 0 ? 1. : 0., t)).len() < 1e-7,
                           "split at corner pillar");
                    demand((window(k, t, 1) - roof(t, k)).len() < 1e-7, "split at roof rail");
                }
                demand((screen(k, t, 0) - rim(k, t)).len() < 1e-7, "split at screen foot");
                for (int j = 0; j <= 90; j++) {
                    double u = k * (h - j * .006), a0 = t * .9998;
                    constexpr double eps = 1e-5;
                    auto base = top(u, a0), along = top(u + eps, a0) - base,
                         across = top(u, a0 + eps) - base;
                    demand(along.cross(across).y > .07 * eps * eps, "folded shoulder");
                }
            }
        }
    }
    void build() {
        check();
        skin();
        canopy();
        interior();
        lights();
        cooling();
        personalisation();
        doors();
        bonnet();
        aero();
        racingFilm();
        finishEnvelope();
    }
};
} // namespace touge
