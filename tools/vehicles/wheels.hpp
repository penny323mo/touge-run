#pragma once
#include "designs.hpp"

namespace touge {
enum class WheelStyle { Alloy, Deep, Bronze, Race, Forged, Satin, Classic };
struct RunningGear {
    double centerX, hub, tyre, halfTyre;
    int spokes;
    bool splitSpokes;
    WheelStyle style;
};
inline RunningGear runningGear(const Design &d) {
    auto style = WheelStyle::Satin;
    switch (d.type) {
    case Type::Coupe:
        style = WheelStyle::Alloy;
        break;
    case Type::Muscle:
        style = WheelStyle::Deep;
        break;
    case Type::Sedan:
        style = WheelStyle::Bronze;
        break;
    case Type::Hyper:
        style = WheelStyle::Race;
        break;
    case Type::Hatch:
        style = WheelStyle::Forged;
        break;
    case Type::Tourer:
        break;
    }
    return {d.centerX(), d.hub(), d.tyre, d.halfTyre, d.spokes, d.splitSpokes, style};
}

// Local X is the hub axis, +X is the outside of a right wheel. The left
// wheel is mirrored in the mesh instead of using a negative scene scale.
inline Mesh wheel(const RunningGear &d, int s) {
    const bool classic = d.style == WheelStyle::Classic;
    const bool rally = d.style == WheelStyle::Bronze, forged = d.style == WheelStyle::Forged;
    const bool deep = d.style == WheelStyle::Deep, race = d.style == WheelStyle::Race;
    Mesh m;
    const double r = d.tyre, w = d.halfTyre, rim = r * (classic ? .663 : deep ? .744 : rally ? .759 : .786);
    const V N = X * s;
    auto band = [&](const char *layer, Color c, double x1, double r1, double x2, double r2,
                    int steps = 48) { m.ring(layer, c, N * x1, N * x2, Y, Z * double(s), r1, r2, steps); };
    // Sidewall shoulders and two tread channels catch glancing highlights.
    for (int side : {-1, 1}) {
        band(rubber, 0x171819, side * w * .83, rim - .009, side * w * .965, rim + .019);
        band(rubber, 0x25262a, side * w * .965, rim + .019, side * w, r * .869);
        band(rubber, 0x1a1c20, side * w, r * .869, side * w * .974, r * .949);
        band(rubber, 0x23252a, side * w * .974, r * .949, side * w * .815, r * .994);
        band(rubber, 0x171819, side * w * .815, r * .994, side * w * .45, r);
        band(rubber, 0x090a0e, side * w * .45, r, side * w * .4, r - .005);
        band(rubber, 0x0b0d0e, side * w * .4, r - .005, side * w * .35, r);
    }
    band(rubber, 0x1c1d20, -.35 * w, r, .35 * w, r);
    // The inboard wall is much darker than the outer machined lip.
    const Color face = classic ? 0x444447
                       : rally ? 0xb7864d
                               : (forged                         ? 0x424751
                                  : deep                         ? 0x35373a
                                  : race                         ? 0x4c4d51
                                  : d.style == WheelStyle::Alloy ? 0x626771
                                                                 : 0x989fa2);
    const Color cut = rally ? 0xe3ba79 : (forged ? 0xb3bec9 : deep ? 0x69727c : 0xb8c1cb);
    const Color lip = classic ? 0x898987
                      : rally ? 0xb58752
                              : (forged ? 0x8995a1
                                 : deep ? 0xd3d2c9
                                 : race ? 0x646a70
                                        : 0x91979a);
    const double dish = classic ? .627 : deep ? .61 : .786;
    band(alloy, 0x0e1014, -w * .77, rim, w * .826, rim);
    band(alloy, 0x34363a, w * .817, rim, w * .971, rim * .981);
    band(alloy, lip, w * .971, rim * .981, w * .971, rim * .951);
    band(alloy, deep ? 0x646c78 : 0x343840, w * .971, rim * .951, w * dish, rim * .918);
    band(alloy, face, w * dish, rim * .918, w * dish, rim * .886);
    band(alloy, 0x0b0e13, -w * .76, rim, -w * .76, 0, 32);
    // The disc is a narrow annulus, separated from both hub and wheel.
    const double rotor = rim * (forged ? .783 : race ? .802 : .75);
    band(alloy, 0x16191d, w * .219, rotor * 1.016, w * .294, rotor, 36);
    band(alloy, 0x383b40, w * .294, rotor, w * .294, rotor * .941, 36);
    band(alloy, 0x45474a, w * .294, rotor * .941, w * .294, rotor * .592, 36);
    band(alloy, 0x25292b, w * .294, rotor * .592, w * .363, rotor * .543, 36);
    band(alloy, 0x191c21, w * .363, rotor * .543, w * .363, rotor * .31, 24);
    for (int i = 0; i < 20; i++) {
        double t = i * 2 * pi / 20;
        V point =
            N * (w * .294 + .0012) + (Y * std::cos(t) + Z * std::sin(t)) * ((i % 2 ? .838 : .733) * rotor);
        m.ring(alloy, 0x08090a, point, point, Y, Z * double(s), .006, 0, 5);
    }
    // Each spoke has a swept, concave face, a polished edge, a root
    // and a deep return to the barrel. The silhouette changes by model.
    for (int i = 0; i < d.spokes; i++) {
        double angle = i * 2 * pi / d.spokes;
        V radial = Y * std::cos(angle) + Z * std::sin(angle),
          tangent = -Y * std::sin(angle) + Z * std::cos(angle);
        auto branch = [&](double r0, double r1, double u0, double u1, double a, double b, double z0,
                          double z1) {
            auto p = [&](double t, double across) {
                double width = mix(a, b, t);
                double depth = mix(z0, z1, t) - .076 * std::sin(t * pi);
                double sweep = mix(u0, u1, t) + .011 * std::sin(t * pi);
                return N * (w * depth) + radial * (rim * mix(r0, r1, t)) +
                       tangent * (sweep + width * across);
            };
            auto side = [&](double t, double v) { return p(t, v) - N * (.004 * std::abs(v)); };
            m.patch(alloy, face, 3, 2, N, [&](double t, double v) { return side(t, -.81 + 1.62 * v); });
            for (int k : {-1, 1}) {
                m.patch(alloy, cut, 3, 1, N,
                        [&](double t, double v) { return side(t, k * (.81 + .19 * v)) - N * (.004 * v); });
                m.patch(alloy,
                        forged  ? 0x262a30
                        : rally ? 0x5c422f
                                : 0x1a1d22,
                        3, 1, tangent * k,
                        [&](double t, double v) { return side(t, k) - N * (.004 + .035 * v); });
            }
        };
        if (classic) {
            // Eight individually crowned, rounded cast spokes, with a
            // short foot tucked inside the rolled lip of a 14-inch barrel.
            m.patch(alloy, face, 5, 8, N, [&](double t, double u) {
                double a = (u - .5) * 1.42 * pi;
                double depth = .511 + .112 * t + .072 * std::sin(t * pi);
                return radial * (rim * mix(.181, .940, t)) + tangent * ((.024 - .008 * t) * std::sin(a)) +
                       N * (w * depth + (.019 - .004 * t) * std::cos(a));
            });
        } else if (d.splitSpokes) {
            for (int side : {-1, 1}) {
                double gap = d.spokes > 8 ? .026 : rally ? .057 : .047;
                double halfWidth = d.spokes > 8 ? .008 : rally ? .014 : .012;
                branch(.183, .941, side * .009, side * gap, halfWidth * 1.38, halfWidth, .502, .866);
            }
        } else {
            double w0 = deep ? .037 : .022, w1 = deep ? .028 : .020;
            branch(.171, .932, 0, deep ? .020 : -.025, w0, w1, .502, deep ? .716 : .867);
        }
    }
    band(alloy, 0x36393e, w * .27, rim * .225, w * .53, rim * .26, 28);
    band(alloy, face, w * .53, rim * .26, w * .59, rim * .135, 28);
    band(alloy, lip, w * .59, rim * .135, w * .677, rim * .116, 20);
    band(alloy, seal, w * .677, rim * .116, w * .677, 0, 20);
    band(alloy, race ? 0xe8ad5c : 0xa31416, w * .679, rim * .071, w * .679, rim * .043, 12);
    const int lugs = classic ? 4 : 5;
    for (int i = 0; i < lugs; i++) {
        double t = i * 2 * pi / lugs;
        V p = N * (w * .613) + (Y * std::cos(t) + Z * std::sin(t)) * (rim * .189);
        m.ring(alloy, 0x14191c, p, p, Y, Z * double(s), .012, 0, 6);
        m.ring(alloy, silver, p + N * .003, p + N * .003, Y, Z * double(s), .0065, 0, 6);
    }
    return m;
}
} // namespace touge
