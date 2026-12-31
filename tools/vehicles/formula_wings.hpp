#pragma once
#include "race_workshop.hpp"

namespace touge::openwheel {
// Doubly curved aerodynamic sections. The returned point is at span u
// and chord v, with depth along Y. Thickness closes at both chord ends.
template <class Fn>
inline void foil(Mesh &m, const char *mat, Color c, int spans, int chords, Fn section, double thickness) {
    auto point = [&](double u, double z, int s) {
        double v = .5 - .5 * std::cos(pi * z);
        return section(u, v) + Y * (s * thickness * std::sin(pi * z) * (1.25 - .65 * v));
    };
    for (int s : {-1, 1}) {
        m.patch(mat, c, spans, chords, Y * s, [&](double u, double v) { return point(u, v, s); });
        for (int end : {0, 1}) {
            if (s < 0)
                continue;
            V out = section(end, .5) - section(1 - end, .5);
            m.patch(mat, c, chords, 1, out,
                    [&](double v, double t) { return blend(point(end, v, -1), point(end, v, 1), t); });
        }
    }
}
struct Aero {
    Chassis &car;
    const Layout &d;
    Mesh &m, &film;
    bool gp;
    double h;
    explicit Aero(Chassis &a) : car(a), d(a.d), m(a.body), film(a.film), gp(d.gp()), h(d.half) {}
    void front() {
        double width = d.width * .5 - (gp ? .047 : .059);
        int count = gp ? 4 : 3;
        // The leading element is continuous through the centre. The other
        // planes rise towards the tips and terminate against the end fences.
        auto position = [&](int row, double x, double t) {
            double q = std::abs(x), lift = gp ? .085 * std::pow(q, 4.) : .023 * sq(q);
            double start = gp ? .077 * q * q : .027 * sq(q), ramp = smooth((q - .12) / .47);
            double y = gp ? .103 : .098;
            double camber = t * (1 - t);
            if (row == 0) {
                double chord = gp ? .192 - .019 * q : .213;
                return V{width * x, y + lift + (.043 + .011 * ramp) * t - .047 * camber,
                         -h + start + chord * t};
            }
            double reach = gp ? .086 : .135;
            double step = gp ? .046 : .074;
            double z = -h + start + (gp ? .175 - .019 * q : .19) + (row - 1) * reach;
            y += lift + .065 + (row - 1) * step + ramp * (gp ? .031 : .026);
            return V{width * x, y + step * t - .019 * camber, z + t * (reach + .012)};
        };
        foil(m, trim, carbon, 30, 8, [&](double u, double v) { return position(0, 2 * u - 1, v); }, .013);
        for (int s : {-1, 1}) {
            for (int j = 1; j < count; j++) {
                bool dark = gp ? j == 2 : j == 1;
                foil(
                    m, dark ? trim : paint, dark ? d.key : white, 14, 6,
                    [&](double u, double v) { return position(j, s * mix(.067, 1., u), v); }, .009);
                for (double f : {.296, .738}) {
                    V a = position(j - 1, s * f, .807), b = position(j, s * f, .204);
                    bar(m, metal, a, b, .004, 6);
                }
            }
            // Edge protection and witness marks break the front planes into
            // deliberate colour blocks independent of the main pigment.
            m.line(
                trim, d.stripe, .007, Y, 22,
                [&](double u) { return position(count - 1, s * mix(.075, .998, u), 1); }, 6);
            m.line(
                trim, 0x515a69, .004, Y, 18,
                [&](double u) { return position(0, s * mix(.165, .995, u), .042) + Y * .007; }, 6);
            for (int k = 0; k < 3; k++)
                film.patch(trim, k ? d.stripe : cream, 3, 8, Y, [&](double u, double v) {
                    double x = mix(.415, .493, u) + .103 * k - .075 * v;
                    return position(count - 1, s * x, v) + Y * (.003 + .011 * std::sin(pi * v));
                });
            V p{width * s, 0, -h};
            std::vector<XY> end =
                gp ? std::vector<XY>{{.067, .157}, {.079, .127}, {.201, .106}, {.465, .099}, {.527, .129},
                                     {.526, .307}, {.48, .42},   {.37, .402},  {.183, .315}, {.099, .245}}
                   : std::vector<XY>{{.022, .082}, {.053, .059}, {.392, .061}, {.481, .083}, {.481, .344},
                                     {.446, .377}, {.308, .366}, {.193, .26},  {.051, .231}};
            slab(m, paint, white, p, Z, Y, X * .008, end);
            if (gp) {
                // The last element turns down ahead of a narrow footplate.
                slab(m, trim, carbon, p + X * (s * .014), Z, Y, X * .026,
                     {{.105, .123}, {.285, .08}, {.422, .075}, {.516, .092}, {.516, .139}, {.265, .163}});
                V a = p + V{.009 * s, .284, .246}, b = p + V{.039 * s, .28, .413};
                bar(m, d.stripe, a, b, .008, 8);
            } else {
                slab(m, trim, carbon, p + X * (s * .014), Z, Y, X * .037,
                     {{.02, .059}, {.484, .056}, {.476, .081}, {.126, .101}, {.022, .093}});
                for (int k = 0; k < 2; k++)
                    slab(m, trim, k ? cream : d.key, p + X * (s * .013), Z, Y, X * .009,
                         {{.115, .133 + .043 * k},
                          {.441, .139 + .047 * k},
                          {.447, .168 + .048 * k},
                          {.142, .158 + .048 * k}});
            }
            m.patch(trim, d.key, 6, 2, X * s, [&](double u, double v) {
                return p + V{s * .01, .101 + .041 * u + .048 * v, .177 + .254 * u - .048 * v};
            });
            // Strakes connect to the pressure side without touching the road.
            for (double f : {.39, .75}) {
                V a = position(0, s * f, .4);
                slab(m, trim, twill, a, Z, Y, X * .004,
                     {{-.047, .008}, {.174, .051}, {.172, -.032}, {.007, -.031}});
            }
            // Two crested pylons on the raised Formula nose. The lower GP
            // nose mounts to its wing farther forward and uses shorter feet.
            V root{.068 * s, 0, -h};
            slab(m, trim, twill, root, Z, Y, X * .014,
                 {{.105, .103}, {.285, .163}, {.319, gp ? .19 : .292}, {.151, gp ? .174 : .255}});
            for (int j = 0; j < 3; j++) {
                V inset = p + V{-.005 * s, .143 + j * .024, gp ? .097 : .047};
                bar(m, graphite, inset, inset + Z * .029, .009, 8);
                bar(m, white, inset - Z * .002, inset + Z * .002, .006, 8, head);
            }
        }
        box(car.shadow, black, {0, .137, -h + .237}, width * 1.94, .082, .38);
    }
    void rear() {
        double span = gp ? .613 : .553, base = gp ? .647 : .728;
        auto bow = [&](double x) { return gp ? .213 * std::pow(std::abs(x), 4.) : .019 * x * x; };
        auto main = [&](double u, double v) {
            double t = 2 * u - 1;
            return V{span * t, base + bow(t) + v * (gp ? .087 : .113) - .109 * v * (1 - v),
                     h - (gp ? .493 : .446) + .282 * v + (gp ? .052 : .012) * t * t};
        };
        auto flap = [&](double u, double v) {
            double t = 2 * u - 1;
            return V{span * t,
                     base + (gp ? .107 : .131) + bow(t) * .723 + (gp ? .175 : .162) * v -
                         .055 * v * (1 - v),
                     h - (gp ? .239 : .188) + (gp ? .183 : .171) * v + (gp ? .042 : .008) * t * t};
        };
        foil(m, trim, d.key, 32, 9, main, .021);
        foil(m, paint, white, 32, 8, flap, .014);
        // The trailing-edge gurney follows the same camber as the flap.
        m.line(trim, d.stripe, .008, Y, 36, [&](double u) { return flap(u, 1.); }, 8);
        m.line(trim, twill, .006, Y, 40, [&](double u) { return main(u, 0); }, 6);
        auto back = [&](double u, double v, double offset) {
            return flap(u, v) + Z * (offset + .015 * std::sin(pi * v));
        };
        for (int s : {-1, 1}) {
            V edge{span * s, 0, h};
            std::vector<XY> fin =
                gp ? std::vector<XY>{{-.508, .535}, {-.476, .382}, {-.363, .342},  {-.193, .375},
                                     {-.054, .514}, {-.006, .945}, {-.009, 1.074}, {-.071, 1.086},
                                     {-.295, .996}, {-.45, .905}}
                   : std::vector<XY>{{-.467, .493},  {-.439, .419},  {-.312, .391},
                                     {-.093, .463},  {-.012, .552},  {0, 1.046},
                                     {-.062, 1.068}, {-.353, 1.045}, {-.462, .934}};
            slab(m, gp ? trim : paint, gp ? d.key : white, edge, Z, Y, X * .008, fin);
            auto panel = [&](double u, double v, double lift) {
                return edge + V{s * lift, (gp ? .669 : .717) + .231 * v,
                                (gp ? -.235 : -.215) + s * (.5 - u) * .295 + .027 * v};
            };
            if (!gp)
                m.patch(trim, cream, 1, 1, X * s, [&](double u, double v) { return panel(u, v, .01); });
            number(m, d.number, gp ? cream : d.key, X * s,
                   [&](double u, double v) { return panel(.13 + .74 * u, .087 + .822 * v, .0125); });
            for (int j = 0; j < 2; j++) {
                m.patch(trim, j == 0 ? d.stripe : cream, 4, 1, X * s, [&](double u, double v) {
                    return edge +
                           V{.011 * s, .539 + .069 * j + .037 * v + .031 * u, -.417 + .331 * u + .023 * v};
                });
            }
            if (gp) {
                for (int j = 0; j < 2; j++)
                    m.patch(trim, j ? cream : d.stripe, 12, 4, Z, [&](double u, double v) {
                        double q = mix(.062, .468, u), f = (j ? .138 : .248) * (1 - .58 * u);
                        double y = .095 + u * u * .514 + (j ? .292 : 0.) + f * v;
                        return back(.5 + s * q, y, .005);
                    });
            } else
                for (int j = 0; j < 3; j++) {
                    double t = .106 * j;
                    m.patch(trim, j == 0 ? cream : d.stripe, 4, 4, Z, [&](double u, double v) {
                        double x = .5 + s * (.44 - .041 * u - .041 * v - t);
                        return back(x, .07 + .84 * v, .005);
                    });
                }
            // Lower beam wing meets the endplate and central crash structure.
            foil(
                m, trim, carbon, 12, 6,
                [&](double u, double v) {
                    return V{span * u * s, (gp ? .325 : .353) + .063 * u + .081 * v - .032 * v * (1 - v),
                             h - .434 + .186 * v};
                },
                .014);
            if (gp)
                foil(
                    m, trim, twill, 12, 6,
                    [&](double u, double v) {
                        return V{span * u * s, .405 + .037 * u + .07 * v, h - .351 + .143 * v};
                    },
                    .010);
            // Small end fences and rain lights use a dedicated TailRed role.
            if (gp) {
                V p = edge + V{0, .693, -.031};
                V tilt = (Y + Z * .102).unit();
                m.box(trim, black, p, X * .014, tilt * .137, Z * .013);
                for (int i = -4; i <= 4; i++)
                    m.box(stop, white, p + tilt * (.026 * i) + Z * .014, X * .009, tilt * .009, Z * .003);
            }
            for (int j = 0; j < 3; j++) {
                double t = h - .101 - .109 * j;
                V pt{span * s, .515, t};
                bar(m, zinc, pt - X * .012, pt + X * .012, .008, 8);
            }
            // Twin thin stays on Formula R, a raised arc each side of the
            // exhaust on Grand Prix. Both terminate inside the main plane.
            V p{(gp ? .092 : .127) * s, 0, h};
            if (gp)
                slab(m, trim, carbon, p, Z, Y, X * .012,
                     {{-.556, .289},
                      {-.407, .303},
                      {-.363, .509},
                      {-.317, .688},
                      {-.246, .716},
                      {-.31, .736},
                      {-.415, .678},
                      {-.489, .47}});
            else
                slab(m, trim, twill, p, Z, Y, X * .012,
                     {{-.502, .262}, {-.393, .284}, {-.27, .783}, {-.382, .747}, {-.438, .534}});
            bar(m, 0x5e6b78, main(.5 + s * .267, .851), flap(.5 + s * .267, .236), .008, 8);
        }
        // Central adjuster actuator on the back edge, and extra team kit.
        V hinge = flap(.5, .693);
        V mount = main(.5, .14);
        bar(m, graphite, mount, hinge, .018, 12);
        oval(m, carbon, hinge, .038, .025, .067, 14, 8, trim, 2.8);
        if (!gp)
            for (int s : {-1, 1})
                film.patch(trim, d.stripe, 8, 5, Z, [&](double u, double v) {
                    return back(.5 + s * (.058 + .117 * u + .033 * v), .157 + .257 * v, .005);
                });
        box(car.shadow, carbon, {0, base + .081, h - .254}, span * 1.889, .089, .362);
        for (int s : {-1, 1})
            box(car.shadow, carbon, {span * s, base, h - .204}, .022, .543, .324);
    }
};
} // namespace touge::openwheel
