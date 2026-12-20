#pragma once
#include "mesh.hpp"
namespace touge {
enum class Type { Coupe, Muscle, Sedan, Hyper, Hatch, Tourer };
struct Design {
    const char *id;
    Type type;
    int number;
    // Body envelope, distance between axles, tyre radius / half section.
    double length, width, axles, tyre, halfTyre;
    // Glasshouse stations, bottom and top of front and back screens.
    double frontFoot, frontBrow, rearBrow, rearFoot, roofHeight, halfRoof, halfBase;
    // A longitudinal section through the bonnet and one through the
    // upper body crease. They are designed separately at the same five
    // stations. A tyre no longer pushes an artificial hump into the glass.
    double nose, tail, cowl, frontDeck, rearDeck;
    std::array<double, 5> belt;
    double waist, corner;
    int spokes;
    bool splitSpokes;
    double base() const { return type == Type::Hyper ? .095 : (type == Type::Hatch ? .102 : .114); }
    bool fourDoors() const { return type == Type::Sedan; }
    double half() const { return length * .5; }
    double hub() const { return axles * .5; }
    double arch() const { return tyre + (fourDoors() ? .038 : .032); }
    double centerX() const { return width * .5 - halfTyre - .016; }

    // Shape-preserving cubic through stations in metres. At a local peak
    // both adjoining segments share a horizontal tangent, everywhere else
    // both use a monotone harmonic mean. This also works for a short nose.
    double section(double z, const std::array<double, 5> &h) const {
        const double a = half() - hub(), b = hub();
        std::array<double, 5> k{-half(), -b, 0, b, half()};
        int j = z < -b ? 0 : z < 0 ? 1 : z < b ? 2 : 3;
        auto slope = [&](int i) { return (h[i + 1] - h[i]) / ((i == 0 || i == 3) ? a : b); };
        auto tangent = [&](int i) {
            if (i == 0)
                return slope(0) * 1.34;
            if (i == 4)
                return slope(3) * 1.24;
            double l = slope(i - 1), r = slope(i);
            return l * r <= 0 ? 0. : 2 * l * r / (l + r);
        };
        double width = k[j + 1] - k[j], t = clamp((z - k[j]) / width);
        return mix(h[j], h[j + 1], smooth(t)) +
               t * (1 - t) * width * ((1 - t) * tangent(j) - t * tangent(j + 1));
    }
    double deck(double z) const {
        return section(z, {nose, frontDeck, cowl, rearDeck, tail}) -
               (z < 0 ? .030 : .016) * std::pow(z / half(), 36.);
    }
    double widthAt(double z) const {
        // Keep the cabin shoulders inside the body in plan view and take
        // the width out gradually at the corners. Full track at the hubs.
        double w = width * .5;
        double cut = type == Type::Muscle ? .046 : (type == Type::Hyper ? .108 : .074);
        return section(z, {w - cut, w - .007, w - waist, w, w - cut * .78});
    }
    double crown(double z, double u) const {
        const bool mid = type == Type::Hyper, longNose = type == Type::Tourer;
        double ridge = section(z, belt) - .017 * std::pow(z / half(), 32.);
        double hood = smooth((-z - .50) / .47) * smooth((half() + z) / .37);
        double sculpt = (type == Type::Muscle ? .052 : mid ? -.025 : type == Type::Hatch ? -.009 : .014);
        double centre = deck(z) + hood * sculpt * (1 - smooth((u - .28) / .14));
        double radius = type == Type::Muscle ? .044 : (mid ? .054 : .052);
        double shoulder = smooth((u - (longNose ? .43 : .36)) / (longNose ? .445 : .51));
        double arch = hood * (.009 * bell((u - .614) / .049) - .008 * bell((u - .517) / .067));
        // The outer rolled edge ends at exactly ridge. The bonnet centre
        // is width independent and never distorted by wheel cut clearance.
        return mix(centre, ridge + radius, shoulder) + arch * (1 - u * u) - radius * std::pow(u, 17.) -
               .022 * u * u * (1 - shoulder);
    }
    double endRound(double u) const {
        double oval = 1 - std::sqrt(std::max(0., 1 - u * u));
        return corner * (.32 * u * u + .68 * oval * oval);
    }
    // Ease into a rounded end without reversing the longitudinal tangent.
    // A power of z alone used to fold short noses back over the front wings.
    double turn(double z) const {
        double start = hub() + arch() + .003;
        return std::copysign(smooth((std::abs(z) - start) / (half() - start)), z);
    }
    V top(double z, double t) const {
        // Roof cut line and shoulder are continuous across the two wings.
        double u = std::abs(t);
        double station = z - endRound(u) * turn(z);
        return {widthAt(station) * .972 * t, crown(z, u), station};
    }
    // The outer corners rise towards the tyre instead of boxing in the
    // whole lower body. The centre of the valance still seats the diffuser.
    double kick(double z) const {
        double clearance = smooth((std::abs(z) - hub() - arch()) / (half() - hub() - arch()));
        return clearance * (z > 0 ? .044 : .019);
    }
    double sill(double z) const { return base() + .023 * std::pow(z / half(), 10) + kick(z); }
    double sideX(double z, double y) const {
        double span = crown(z, 1) - base();
        double v = clamp((y - base()) / span);
        // A continuous folded shoulder, flatter forward door and a lower
        // sill that sweeps into the rear wheel. Avoid stacked horizontal
        // sine waves: at most one undercut and one crest below the glass.
        double w = widthAt(z - corner * turn(z));
        double t = clamp((z + hub() - arch()) / (2 * (hub() - arch())));
        double door = smooth((z + hub() - .012) / .49) * (1 - smooth((z - hub() + .45) / .54));
        double depth =
            type == Type::Hyper
                ? .119
                : (type == Type::Coupe || type == Type::Hatch ? .068 : (fourDoors() ? .028 : .046));
        double hollow = depth * (.27 + .73 * t) * door;
        double sweep = .26 + .175 * t;
        double sculpt =
            hollow * smooth((v - .065) / (sweep - .065)) * (1 - smooth((v - sweep) / (.89 - sweep)));
        double bevel = .028 * w * std::pow(v, 14);
        double rocker = .064 * w * std::pow(1 - v, 5.);
        double belt = .008 * (1 - smooth((v - .705) / .115)) * smooth((v - .17) / .42);
        return w - bevel - rocker - sculpt - belt;
    }
    V flank(double z, double y, int s, double offset = 0) const {
        return {s * (sideX(z, y) + offset), y, z - corner * turn(z)};
    }
    double numberHeight() const {
        switch (type) {
        case Type::Muscle:
            return .418;
        case Type::Sedan:
            return .508;
        case Type::Hyper:
            return .329;
        case Type::Hatch:
            return .428;
        case Type::Tourer:
            return .36;
        default:
            return .408;
        }
    }
    V end(int s, double u, double y, double offset = 0) const {
        // u = signed fraction of the width. Physical lamp housings, grilles
        // and exhausts all use this same section so they seat on the panel.
        double belt = crown(half() * s, std::abs(u));
        double f = clamp((y - base() - .023) / (belt - base() - .023));
        double roll = .029 * std::sin(pi * f) * smooth((f - .73) / .19);
        double outward = .026 * std::sin(pi * f) - .045 * std::pow(1 - f, 4.) + roll;
        double w = std::abs(u);
        double band = smooth((f - .04) / .34) * (1 - smooth((f - .357) / .211));
        outward += band * (.032 + .029 * smooth((w - .28) / .47));
        if (s == 1) {
            // A recessed number-plate pocket below the metal garnish.
            double inset = smooth((y - numberHeight() + .097) / .09) *
                           (1 - smooth((y - numberHeight() - .136) / .055));
            outward -= .034 * inset * (1 - smooth((w - .245) / .197)) * smooth((1 - f) / .16);
        }
        double edge = smooth((std::abs(u) - .78) / .22);
        double station = half() - endRound(u);
        double flankY = mix(sill(s * half()), crown(s * half(), 1), f);
        double lift = kick(s * half()) * smooth((std::abs(u) - .69) / .31) * (1 - f);
        double x = widthAt(s * station) * .972 +
                   std::abs(u) * (sideX(s * half(), flankY) - widthAt(s * (half() - corner)) * .972);
        return {u * x, y + lift, s * (half() - endRound(u) + outward * (1 - edge) + offset)};
    }
};
// The six profiles are intentionally asymmetric fore/aft. Preserve the
// physical length, width and wheelbase of each existing catalog entry.
constexpr std::array<Design, 6> designs{
    {{"coupe", Type::Coupe, 2,     4.30, 2.00,  2.62,  .354,
      .134,    -1.086,      -.238, .415, 1.724, 1.278, .657,
      .842,    .682,        .892,  .863, .795,  .902,  {.621, .813, .837, .887, .818},
      .049,    .218,        5,     true},
     {"muscle", Type::Muscle, 3,     4.50, 1.94,  2.43,  .368,
      .141,     -.876,        -.110, .666, 1.586, 1.322, .685,
      .827,     .796,         .938,  .926, .899,  .954,  {.753, .867, .876, .932, .867},
      .027,     .137,         5,     false},
     {"sedan", Type::Sedan, 4,     4.40, 1.90,  2.47,  .341,
      .122,    -1.264,      -.491, .613, 1.473, 1.392, .693,
      .815,    .724,        .964,  .913, .833,  .969,  {.662, .801, .866, .928, .864},
      .029,    .201,        6,     true},
     {"hyper", Type::Hyper, 6,     4.05, 2.00,  2.55,  .339,
      .145,    -1.492,      -.513, .138, 1.109, 1.126, .597,
      .778,    .566,        .833,  .776, .712,  .827,  {.531, .789, .753, .836, .728},
      .079,    .202,        7,     true},
     {"pod", Type::Hatch, 7,     4.50,  1.63,  2.66,  .348,
      .128,  -1.081,      -.259, 1.030, 2.138, 1.356, .564,
      .685,  .712,        .937,  .884,  .808,  .945,  {.677, .818, .847, .954, .875},
      .039,  .15,         6,     true},
     {"liner", Type::Tourer, 8,    5.00,  1.60,  3.08,  .356,
      .119,    -.898,        .038, 1.319, 2.201, 1.284, .581,
      .684,    .641,         .852, .868,  .749,  .881,  {.589, .812, .824, .869, .772},
      .034,    .258,         10,   true}}};
} // namespace touge
