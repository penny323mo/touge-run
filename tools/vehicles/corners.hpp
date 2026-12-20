#pragma once
#include "designs.hpp"

namespace touge {
// The end skin rolls around to the wing. Return all trim to the side
// pressing instead of terminating it abruptly at a front or rear plane.
struct Corners {
    const Design &d;
    Mesh &m;
    V at(int k, int s, double from, double length, double t, double y, double pad) const {
        double z = k * d.half();
        double y1 = d.end(k, s, y).y;
        if (t < .5) {
            double x = 1 - (1 - from) * sq(1 - 2 * t);
            double a = pi * .5 * smooth((t - .253) / .247);
            return d.end(k, s * x, y) + Z * (k * pad * std::cos(a)) + X * (s * pad * std::sin(a));
        }
        double q = t * 2 - 1;
        return d.flank(z - k * q * length, mix(y1, y, smooth(q)), s, pad);
    }
    // Each end height and position can change independently, giving the
    // outer edge a taper. Use coincident samples for the concentric inserts.
    void sweep(int k, const char *layer, Color c, double from, double length, double low, double rise,
               double h0, double h1, double pad, double slope = 0) const {
        for (int s : {-1, 1}) {
            m.patch(layer, c, 26, 3, X * s + Z * k, [&](double t, double v) {
                double h = mix(h0, h1, t);
                double x = from + slope * v;
                double y = low + rise * t + v * h;
                return at(k, s, x, length, t, y, pad);
            });
        }
    }
    void lamps() const {
        double y = d.tail - .204;
        switch (d.type) {
        case Type::Coupe:
            sweep(1, trim, seal, .815, .386, y - .041, .087, .136, .028, .013);
            sweep(1, trim, 0x600b16, .838, .356, y - .022, .081, .102, .018, .019);
            sweep(1, stop, white, .816, .303, y + .023, .049, .022, .006, .025);
            sweep(-1, trim, seal, .813, .348, .497, .127, .104, .021, .02);
            sweep(-1, head, white, .875, .266, .567, .066, .017, .006, .027);
            break;
        case Type::Muscle:
            // A squared-off black surround, side repeaters and a slit in the valance.
            sweep(1, trim, 0x13161a, .871, .209, y - .062, .024, .181, .121, .016);
            sweep(1, trim, 0x831d1e, .955, .312, .488, .019, .042, .033, .013);
            sweep(-1, trim, 0x141619, .886, .22, .495, .009, .205, .144, .019);
            sweep(-1, trim, 0xff8928, .927, .256, .442, .022, .039, .031, .016);
            break;
        case Type::Sedan:
            sweep(1, trim, seal, .817, .424, y - .058, .114, .158, .058, .016, -.03);
            sweep(1, trim, 0x640c18, .826, .409, y - .048, .115, .138, .039, .021, -.022);
            sweep(1, stop, white, .828, .36, y + .043, .048, .026, .012, .027);
            sweep(1, stop, white, .847, .285, y - .013, .046, .014, .011, .031);
            sweep(-1, trim, seal, .811, .421, .516, .124, .118, .052, .019);
            sweep(-1, head, white, .838, .382, .595, .093, .019, .009, .03);
            sweep(-1, trim, 0xe28733, .946, .249, .537, .087, .022, .013, .029);
            break;
        case Type::Hyper:
            sweep(1, trim, seal, .82, .257, y - .073, .13, .167, .025, .016);
            sweep(1, stop, white, .808, .235, y + .058, .025, .026, .009, .032);
            sweep(-1, trim, seal, .827, .263, .403, .101, .091, .021, .02);
            sweep(-1, head, white, .857, .197, .45, .063, .015, .009, .03);
            break;
        case Type::Hatch:
            sweep(1, trim, seal, .825, .378, y - .089, .158, .159, .027, .018);
            sweep(1, trim, 0x4c101d, .858, .348, y - .06, .118, .12, .022, .024);
            sweep(1, stop, white, .862, .319, y + .032, .041, .023, .009, .035);
            sweep(1, stop, white, .874, .243, y - .031, .054, .019, .006, .033);
            sweep(-1, trim, seal, .859, .367, .518, .161, .135, .024, .021);
            sweep(-1, head, white, .876, .324, .616, .072, .021, .007, .034);
            sweep(-1, trim, 0xe89543, .966, .19, .561, .075, .019, .009, .029);
            break;
        case Type::Tourer:
            sweep(1, trim, seal, .856, .469, y - .033, .09, .116, .011, .016);
            sweep(1, trim, 0x501420, .882, .444, y - .016, .084, .073, .012, .021);
            sweep(1, stop, white, .831, .404, y + .034, .044, .017, .009, .027);
            sweep(-1, trim, seal, .884, .448, .472, .123, .092, .016, .023);
            sweep(-1, head, white, .864, .413, .529, .08, .016, .005, .033);
            break;
        }
    }
    void skirt(int k) const {
        double b = d.base() + .023;
        double length = d.half() - d.hub() - d.arch() - .004;
        double depth = (k > 0 ? .143 : .061);
        if (d.type == Type::Hyper)
            depth += .04;
        auto upper = [&](double t) {
            double v = smooth((t - .43) / .57);
            return mix(depth, k > 0 ? .061 : .036, v) + .046 * std::sin(t * pi);
        };
        for (int s : {-1, 1}) {
            const V out = Z * k + X * s;
            auto pt = [&](double t, double y, double lift) {
                return at(k, s, .789, length, t, b + y, lift);
            };
            m.patch(trim, 0x161c25, 28, 6, out,
                    [&](double t, double v) { return pt(t, .001 + upper(t) * v, .014 + .003 * v); });
            m.patch(trim, graphite, 28, 2, out,
                    [&](double t, double v) { return pt(t, .002 + .022 * v, .031 + .007 * v); });
            m.patch(trim, 0x535860, 28, 2, Y,
                    [&](double t, double v) { return pt(t, .024 + .004 * v, .038 - .04 * v); });
            m.patch(trim, 0x0b0f15, 28, 2, -Y,
                    [&](double t, double v) { return pt(t, .003 * v, .035 - .068 * v); });
            // Vertical air break at the face of the front bumper.
            if (k < 0 && d.type != Type::Muscle && d.type != Type::Hatch) {
                auto cut = [&](double t, double v) {
                    return at(k, s, .873, length, t, b + .052 + .233 * v + .061 * t, .017 + .016 * (1 - v));
                };
                m.patch(trim, seal, 16, 5, out,
                        [&](double u, double v) { return cut(.151 + .07 * v + (.47 - .224 * v) * u, v); });
                for (int i = 0; i < 2; i++) {
                    m.patch(trim, 0x323944, 14, 2, out, [&](double u, double v) {
                        double r = .257 + i * .314 + .049 * v;
                        return cut(.196 + .061 * r + (.36 - .17 * r) * u, r) + out * (.003 + .006 * v);
                    });
                }
            }
        }
    }
    void fit() const {
        lamps();
        skirt(1);
        skirt(-1);
    }
};
} // namespace touge
