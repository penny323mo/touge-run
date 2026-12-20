#pragma once
#include "body.hpp"

namespace touge {
// Original cut-vinyl designs in the surface coordinates of each body.
// These are separate from the body so a driver can keep the factory paint.
struct Livery {
    const Coachwork &car;
    const Design &d;
    Mesh m;
    explicit Livery(const Coachwork &shell) : car(shell), d(shell.d) {}
    static constexpr Color ink = 0x101822, chalk = 0xf2efe4, scarlet = 0xee342a, brass = 0xe1b263;

    // Connect an arbitrary pair of slanted edges with a stripe on the
    // actual door. Height is independent of wheelbase and panel curvature.
    void bar(int s, Color col, double z0, double z1, double y0, double y1, double h0, double h1,
             double offset = .006) {
        m.patch(trim, col, std::max(3, int(std::abs(z1 - z0) * 16)), 4, X * s, [&](double u, double v) {
            double z = mix(z0, z1, u);
            double y = mix(y0 + h0 * v, y1 + h1 * v, u);
            return d.flank(z, y, s, offset);
        });
    }
    void slash(int s, Color col, double z, double run, double width, double y0, double y1,
               double off = .007) {
        m.patch(trim, col, 5, 13, X * s, [&](double u, double v) {
            return d.flank(z + run * v + width * u, mix(y0, y1, v), s, off);
        });
    }
    // A flat-topped italic number board. Always read left to right on
    // either side, including when seen via the garage orbit camera.
    void plate(int s, double z, double y, Color field, Color glyph, Color team) {
        auto box = [&](Color c, double x0, double x1, double y0, double y1, double lift) {
            int nx = std::max(2, int(std::abs(x1 - x0) * 34));
            int ny = std::max(2, int(std::abs(y1 - y0) * 44));
            m.patch(trim, c, nx, ny, X * s, [&](double u, double v) {
                double h = mix(y0, y1, v), pos = z - s * (mix(x0, x1, u) + .146 * h);
                return d.flank(pos, y + h, s, lift);
            });
        };
        box(field, -.187, .187, -.146, .146, .011);
        box(team, -.187, .187, .113, .146, .014);
        box(team, -.187, .187, -.146, -.129, .014);
        auto digit = [&](int num, double x) {
            constexpr int bars[] = {0x3f, 0x06, 0x5b, 0x4f, 0x66, 0x6d, 0x7d, 0x07, 0x7f, 0x6f};
            int mask = bars[num];
            for (int i = 0; i < 7; i++) {
                if (!(mask & (1 << i)))
                    continue;
                if (i == 0 || i == 3 || i == 6) {
                    double h = (i == 6 ? 0 : i == 0 ? .079 : -.079) - .009;
                    box(glyph, x - .062, x + .062, h - .018, h + .018, .017);
                } else {
                    double a = x + ((i == 1 || i == 2) ? .044 : -.044);
                    double b = (i == 1 || i == 5 ? .030 : -.049);
                    box(glyph, a - .018, a + .018, b - .041, b + .041, .017);
                }
            }
        };
        digit(0, -.078);
        digit(d.number, .078);
    }
    // Broad stripes and pinlines continue over the bonnet, roof and
    // tailgate. Clip along the real arced edges of the glazing.
    void spine(double x0, double x1, Color c) {
        auto part = [&](int k, int samples) {
            m.patch(trim, c, samples, 6, Y, [&](double u, double v) {
                double x = mix(x0, x1, v);
                double edge = (k < 0 ? d.frontFoot : d.rearFoot) - k * .158 * sq(x / d.halfBase);
                double z = mix(edge, k * d.half(), u);
                return d.top(z, x / (d.widthAt(z) * .972)) + Y * .004;
            });
        };
        part(-1, 35);
        part(1, 20);
        m.patch(trim, c, 23, 5, Y, [&](double u, double v) {
            return car.roof(u, mix(x0, x1, v) / (d.halfRoof * (1 - .044 * sq(2 * u - 1)))) + Y * .003;
        });
    }
    void build() {
        const double l = d.hub() - d.arch() - .034;
        for (int s : {-1, 1}) {
            switch (d.type) {
            case Type::Coupe:
                // Vermilion and graphite under a white club number board.
                bar(s, 0x18243b, -l, l, .225, .328, .093, .158);
                bar(s, scarlet, -l, l, .207, .295, .027, .035, .008);
                slash(s, 0x18243b, .124, .409, .196, .383, .79);
                slash(s, scarlet, .367, .393, .067, .431, .789);
                slash(s, 0x18243b, .482, .381, .03, .446, .788);
                plate(s, -.321, .519, chalk, ink, scarlet);
                break;
            case Type::Muscle:
                spine(s * .027, s * .208, 0x14181d);
                spine(s * .228, s * .242, 0x15181b);
                bar(s, ink, -l, l, .223, .234, .082, .087);
                bar(s, ink, -l, l, .322, .338, .014, .015);
                plate(s, -.113, .553, ink, chalk, 0xbd4128);
                break;
            case Type::Sedan:
                bar(s, 0x102149, -l, l, .217, .292, .079, .135);
                bar(s, brass, -l, l, .308, .432, .023, .063);
                slash(s, brass, .036, .688, .103, .423, .845);
                slash(s, 0xefdab1, .214, .615, .036, .449, .847);
                plate(s, -.346, .542, chalk, ink, 0xd79632);
                break;
            case Type::Hyper:
                bar(s, 0x111619, -l, .133, .203, .241, .146, .017);
                bar(s, brass, -l, .14, .345, .254, .025, .014, .009);
                plate(s, -.178, .496, ink, chalk, brass);
                break;
            case Type::Hatch:
                // A climbing pair of cut vinyl blades emphasises the rear
                // shoulder. Keep the lower door and the wheel lips exposed.
                bar(s, ink, -l, l, .214, .305, .046, .119);
                bar(s, scarlet, -l, l, .205, .277, .013, .028, .011);
                slash(s, ink, -.012, .617, .223, .279, .772);
                slash(s, chalk, .211, .617, .064, .298, .793, .009);
                slash(s, scarlet, .317, .531, .054, .317, .757, .010);
                plate(s, -.346, .529, chalk, ink, scarlet);
                break;
            case Type::Tourer:
                // Two long sweeps follow the rear wheel. Keep the door
                // clear above the sill and leave the extractor blades open.
                for (int j = 0; j < 2; ++j)
                    m.patch(trim, j ? 0x25b8bf : 0x122836, 48, 4, X * s, [&](double u, double v) {
                        double flare = std::pow(u, 6.);
                        double y = .233 + .036 * u + .246 * flare;
                        double w = .063 + .028 * u + .061 * flare;
                        return d.flank(mix(-l, l, u), y + (j ? w + .013 + .017 * v : w * v), s, .008);
                    });
                plate(s, -.375, .536, 0x162936, chalk, 0x25afb8);
                break;
            }
        }
        if (d.type == Type::Coupe) {
            spine(.136, .248, 0x172133);
            spine(.263, .293, scarlet);
        } else if (d.type == Type::Tourer) {
            spine(-.303, -.24, 0x12313b);
            spine(-.226, -.207, 0x21b1b3);
        } else if (d.type == Type::Hyper) {
            spine(-.025, .025, brass);
        }
        demand(m.groups.size() == 1 && m.count() < 7000, "livery draw budget");
    }
};
} // namespace touge
