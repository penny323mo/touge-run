#pragma once
#include "body.hpp"

namespace touge {
// Model-specific mechanical fittings, in the same five material batches
// as the shell. There is no driving or collision behaviour in this file.
struct Exterior {
    Coachwork &car;
    const Design &d;
    Mesh &m;
    explicit Exterior(Coachwork &body) : car(body), d(body.d), m(body.shell) {}

    // Low return surfaces run between the wheel houses. Lower edges
    // meet the upright faces of the side skirt, with a projecting vane.
    void sill(int s) const {
        double l = d.hub() - d.arch(), b = d.base();
        bool fast = d.type == Type::Hyper, longGT = d.type == Type::Tourer;
        double height = fast ? .203 : longGT ? .094 : d.type == Type::Coupe ? .172 : .111;
        auto p = [&](double u, double v, double off) {
            double z = mix(-l + .011, l - .008, u);
            double y = b + .045 + v * (.032 + height * std::pow(u, 5.));
            return d.flank(z, y, s, off + .033 + .028 * smooth((u - .735) / .213));
        };
        m.patch(trim, 0x1c2127, 36, 4, X * s, [&](double u, double v) { return p(u, v, .022 + .011 * v); });
        m.patch(trim, 0x11151a, 36, 2, Y, [&](double u, double v) { return p(u, 1, .033 - .12 * v); });
        m.patch(trim, 0x101317, 36, 2, -Y, [&](double u, double v) { return p(u, 0, .024 - .088 * v); });
        m.patch(trim,
                (fast     ? 0xb28b4d
                 : longGT ? 0xb1aaa1
                          : 0x49505a),
                36, 2, X * s, [&](double u, double v) { return p(u, .823 + .089 * v, .036); });
        for (int k : {0, 1})
            m.patch(trim, 0x1a1d22, 5, 2, Z * (2 * k - 1),
                    [&](double u, double v) { return p(k, v, .022 + .011 * v - .109 * u); });
    }
    // A shaped vent opening. The leading edge stands proud, tapering back
    // into the bonnet. The aperture is recessed behind that physical lip.
    void intake(double x, double z, double w, double length, double height) const {
        auto hood = [&](double u, double v) {
            double t = u * 2 - 1;
            auto p = d.top(z + length * v, x + t * w * (1 - .32 * v));
            double lift = height * (1 - std::pow(t, 6)) * (1 - smooth(v));
            return p + Y * (lift + .002);
        };
        m.patch(paint, white, 20, 11, Y, hood);
        m.patch(trim, 0x0a0d12, 20, 3, -Z, [&](double u, double v) {
            auto p = hood(.023 + u * .954, .025);
            V base = p;
            base.y = d.crown(p.z, std::abs(p.x / (d.widthAt(p.z) * .972))) + .002;
            return blend(base, p, .89 * v);
        });
        m.line(trim, graphite, .0065, -Z, 20, [&](double u) { return hood(u, 0); });
        for (int i : {-1, 0, 1}) {
            auto p = hood(.5 + i * .209, 0) - Y * (height * .52);
            m.box(trim, 0x303841, p, X * .004, Y * (height * .43), Z * .013);
        }
    }
    void rally() const {
        intake(0, -1.736, .323, .412, .057);
        // Two angled pedestal mounts, an aerofoil with a raised trailing
        // edge, and narrow endplates. The opening under the blade remains
        // clear so the tail glass and high stop lamp can still be read.
        auto point = [&](double t, double v) {
            return V{.842 * t, 1.172 + .018 * std::cos(t * pi * .5) + .032 * v * v,
                     1.917 + .196 * v - .069 * t * t};
        };
        for (int s : {-1, 1}) {
            auto upright = [&](double t, double v) {
                V root = d.top(1.731 + .324 * t, s * (.692 + .047 * t)) - Y * .018;
                V top = point(.851 * s, t);
                return blend(root, top, v) + Z * (.036 * std::sin(pi * v));
            };
            for (int face : {-1, 1}) {
                m.patch(paint, white, 8, 9, X * face, [&](double u, double v) {
                    return upright(u, v) + X * (face * (.023 + .015 * (1 - v)));
                });
                m.patch(paint, white, 3, 9, Z * face, [&](double u, double v) {
                    return upright(face == 1 ? 1 : 0, v) + X * ((u * 2 - 1) * (.023 + .015 * (1 - v)));
                });
            }
            V p = point(s, .5);
            m.box(paint, white, p, X * .011, Y * .042, Z * .102 + Y * .017);
        }
        for (int sign : {-1, 1}) {
            m.patch(sign > 0 ? paint : trim, sign > 0 ? white : graphite, 28, 6, Y * sign,
                    [&](double u, double v) {
                        return point(u * 2 - 1, v) + Y * (sign * (.011 + .009 * std::sin(pi * v)));
                    });
            m.patch(paint, white, 28, 2, Z * sign, [&](double u, double v) {
                return point(u * 2 - 1, sign > 0 ? 1. : 0.) + Y * (.022 * v - .011);
            });
        }
        // Roof vortex guide and slim tail reflectors.
        auto p = car.roof(.833, 0);
        for (int s : {-1, 1}) {
            m.patch(paint, white, 8, 3, X * s, [&](double u, double v) {
                return p + Z * (.165 * u) + X * (s * (.017 + .009 * u) * (1 - v)) +
                       Y * (v * .081 * std::pow(u, 1.5) - .012);
            });
        }
    }
    void duct(int s) const {
        // The entry grows out of the flank. A car-coloured flying blade
        // bridges it and leaves a genuine dark wedge behind the door.
        double lip = d.hub() - d.arch() - .022;
        auto path = [&](double u, double v, double off) {
            double y = .229 + v * .416;
            double z = lip - u * (.113 + .372 * std::pow(v, .83));
            return d.flank(z, y, s, off + .012 + .023 * (1 - u) * v);
        };
        V n = X * s;
        m.patch(trim, 0x090d13, 12, 10, n, [&](double u, double v) { return path(u, v, .004); });
        m.patch(trim, 0x25292d, 5, 12, n,
                [&](double u, double v) { return path(.17 * u, v, .01 + .024 * (1 - u)); });
        m.patch(trim, 0x13181d, 16, 3, Y, [&](double u, double v) { return path(u, 1, v * .052); });
        m.patch(paint, white, 4, 16, n, [&](double u, double v) {
            return path(.895 + .169 * u, v, .021 + .036 * std::sin(pi * u));
        });
        for (int i : {1, 2, 3, 4}) {
            double t = .143 + .169 * i;
            m.patch(trim, 0x383c40, 8, 2, n,
                    [&](double u, double v) { return path(.12 + .663 * u, t + v * .022, .011); });
        }
        // Three cooling louvres above the front arch, each aligned to
        // the wing crown. Their small bevels give them a separate edge.
        for (int i = 0; i < 3; i++) {
            auto louvre = [&](double u, double v) {
                double z = -d.hub() + .207 + .073 * i + .036 * v + .053 * u;
                return d.top(z, s * (.698 + .207 * u)) + Y * (.005 + .012 * (1 - v));
            };
            m.patch(trim, 0x14191c, 10, 3, Y, louvre);
            m.line(trim, 0x656b6c, .0035, Y, 10, [&](double t) { return louvre(t, 0); });
        }
    }
    // The long bonnet leaves a bay between the wheel arch and the
    // front door. Each extractor is a recessed face with a raised blade.
    void extractors(int s) const {
        const V n = X * s;
        for (int i = 0; i < 3; i++) {
            auto plane = [&](double u, double v, double off) {
                double z = -d.hub() + d.arch() + .055 + .086 * i + .049 * u + .073 * v;
                double y = .472 + .199 * v + .024 * i;
                return d.flank(z, y, s, off);
            };
            m.patch(trim, 0x0c121a, 4, 12, n, [&](double u, double v) { return plane(u, v, .006); });
            m.patch(trim, metal, 4, 12, n, [&](double u, double v) {
                return plane(.26 * u, v, .008 + .014 * (1 - u) * std::sin(pi * v));
            });
            m.line(trim, silver, .004, n, 12,
                   [&](double t) { return plane(0, t, .009 + .014 * std::sin(pi * t)); });
        }
    }
    void liftgate() const {
        // Span the tail, from two brackets fixed to the painted hatch rails.
        // A raised trailing edge makes the aerofoil visible from the chase seat.
        auto blade = [&](double t, double u) {
            return V{t * .756, 1.195 + .060 * u - .012 * std::sin(u * pi) - .021 * t * t,
                     d.rearFoot - .194 + .260 * u - .056 * t * t};
        };
        for (int side : {-1, 1}) {
            m.patch(trim, side == 1 ? 0x282e38 : seal, 24, 4, Y * side,
                    [&](double t, double u) { return blade(2 * t - 1, u) + Y * (side * .013); });
            m.patch(trim, graphite, 24, 1, Z * side, [&](double t, double u) {
                return blade(2 * t - 1, side == 1 ? 1 : 0) + Y * ((u * 2 - 1) * .013);
            });
        }
        for (int s : {-1, 1}) {
            V foot = car.screen(1, s * .932, .173);
            V tangent = (car.screen(1, s * .932, .112) - foot).unit();
            V tip = blade(foot.x / .756, .381);
            m.box(trim, seal, foot, X * .036, (Y + Z * .41) * .012, tangent * .092);
            m.box(trim, 0x39414b, blend(foot, tip, .5), X * .016, (tip - foot) * .536, tangent * .049);
            m.box(trim, graphite, tip - Y * .013, X * .03, Y * .012, Z * .068 + Y * .012);
            V front = blade(s, 0), rear = blade(s, 1);
            m.box(trim, graphite, blend(front, rear, .5), X * .009, Y * .047, (rear - front) * .528);
            m.box(trim, 0xb43b2a, blend(front, rear, .68) + X * (s * .010), X * .001, Y * .006,
                  (rear - front) * .29);
            // Louvered cooling exits follow the actual bonnet curvature.
            for (int j = 0; j < 4; j++) {
                auto vent = [&](double u, double v) {
                    double t = .276 + .263 * u;
                    return d.top(-1.721 + .073 * j + .042 * v + u * .036, s * t) +
                           Y * (.005 + .012 * (1 - v));
                };
                m.patch(trim, seal, 8, 3, Y, vent);
                m.line(trim, metal, .0035, Y, 8, [&](double t) { return vent(t, 0); });
            }
            // Short returns next to the rear screen, joining the actual
            // door jamb and ending at the index of the outer lamp.
            m.line(trim, seal, .0045, Y, 14, [&](double t) {
                return d.top(mix(d.rearFoot - .114, d.half(), t), s * mix(.823, .716, t)) + Y * .005;
            });
            for (int k : {-1, 1}) {
                double hub = d.hub() * k;
                m.patch(paint, white, 40, 6, X * s, [&](double u, double v) {
                    double r = d.arch() + .004 + .055 * v;
                    return d.flank(hub + r * std::cos(u * pi), d.tyre + r * std::sin(u * pi), s,
                                   .004 + .029 * (1 - smooth((v - .18) / .82)));
                });
                for (int side : {-1, 1}) {
                    m.patch(paint, white, 6, 6, X * s, [&](double u, double v) {
                        return d.flank(hub + side * (d.arch() + .004 + .055 * v),
                                       mix(d.base() + .028, d.tyre, u), s,
                                       .004 + .029 * (1 - smooth((v - .18) / .82)));
                    });
                }
            }
        }
        // Rear wiper arm, in the shadow of the painted roof finisher.
        auto p = car.screen(1, .32, .062) + Z * .023;
        m.ring(trim, graphite, p - Z * .023, p, X * .022, Y * .022, 1., 1., 16);
        m.ring(trim, seal, p, p, X * .022, Y * .022, 1., 0., 16);
        m.line(trim, 0x17181d, .009, Z, 10,
               [&](double u) { return car.screen(1, .32 - .63 * u, .061 + .126 * u) + Z * .027; });
        m.line(trim, seal, .009, Z, 12,
               [&](double u) { return car.screen(1, -.656 + .751 * u, .185 - .021 * u) + Z * .027; });
    }
    void fit() const {
        for (int s : {-1, 1}) {
            sill(s);
            if (d.type == Type::Hyper)
                duct(s);
            if (d.type == Type::Tourer)
                extractors(s);
        }
        if (d.type == Type::Sedan)
            rally();
        if (d.type == Type::Hatch)
            liftgate();
    }
};
} // namespace touge
