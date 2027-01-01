#pragma once
#include "mesh.hpp"
#include <iterator>

namespace touge {
namespace concept_face {
// Wheel-aligned GT shell, in metres. The two sections lie in the waist
// and the crest of the bumper. Keep the original fins between the ducts.
inline V skin(double x, double y, double proud) {
    struct Sample {
        double x, waist, crest;
    };
    constexpr Sample section[] = {
        {0, 2.0552, 2.0989},    {.20, 2.0511, 2.0947}, {.30, 2.0445, 2.0881},
        {.40, 2.0315, 2.0756}, {.50, 2.0095, 2.0528}, {.60, 1.9747, 2.0169},
        {.65, 1.9526, 1.9938}, {.70, 1.9265, 1.9661}, {.75, 1.8925, 1.9294},
        {.80, 1.8434, 1.8736},
    };
    const double t = y < .20 ? (.20 - y) * 6.5
                   : y < .23 ? (y - .20) * 4.
                   : y < .30 ? mix(.12, .59, (y - .23) / .07)
                   : y < .38 ? mix(.59, .98, (y - .30) / .08)
                             : .98 + (y - .38);
    const double r = std::abs(x);
    const Sample *a = section;
    for (const auto &b : section) {
        if (r <= b.x && b.x > a->x) {
            const double u = (r - a->x) / (b.x - a->x);
            return {x, y, -mix(mix(a->waist, b.waist, u), mix(a->crest, b.crest, u), t) - proud};
        }
        a = &b;
    }
    throw std::runtime_error("GT intake outside measured bumper");
}

// A station gives the point where the flange seats, and the vector in
// elevation to the corresponding corner of the recessed throat.
struct Corner {
    double x, y, dx, dy;
};
using Rail = std::array<V, 4>;
inline Rail rail(Corner c, int side) {
    auto at = [&](double k, double depth) { return skin(side * (c.x + c.dx * k), c.y + c.dy * k, depth); };
    // Sink the outboard flange into the rounded cheeks. Leave a narrow
    // rolled shoulder and a steeper wall on the dark side of the throat.
    const double lift = .028 - .011 * smooth((c.x - .53) / .25);
    return {at(0, -.012), at(.33, lift), at(.48, lift + .002), at(1, .009)};
}

// Walk the perimeter clockwise in XY on the right. On the reflected
// part the cross product reverses. A fixed forward hint would flip the
// near-vertical returns in the curved outer corners.
inline void rim(Mesh &m, const Rail &a, const Rail &b, int side) {
    constexpr Color colour[] = {0x121821, 0x303c47, 0x0a1017};
    for (int i = 0; i < 3; ++i) {
        const V across = (b[i] - a[i]) + (b[i + 1] - a[i + 1]);
        const V inward = (a[i + 1] - a[i]) + (b[i + 1] - b[i]);
        m.face(trim, colour[i], a[i], b[i], b[i + 1], a[i + 1], across.cross(inward) * side);
    }
}

struct Section {
    Corner top, bottom;
};
template <size_t N>
inline void duct(Mesh &m, int side, const Section (&path)[N], bool centre) {
    auto top = rail(path[0].top, side), bottom = rail(path[0].bottom, side);
    if (!centre)
        rim(m, bottom, top, side);
    for (size_t i = 1; i < N; ++i) {
        auto upper = rail(path[i].top, side), lower = rail(path[i].bottom, side);
        rim(m, top, upper, side);
        rim(m, lower, bottom, side);
        m.face(trim, 0x04070b, top.back(), upper.back(), lower.back(), bottom.back(), -Z);
        top = upper;
        bottom = lower;
    }
    rim(m, top, bottom, side);
}

// Fold each blade back through the black backing. A slightly pitched
// crown catches light, while the lower return stays in shadow.
inline void blade(Mesh &m, int side, double x0, double x1, double x2, double y0, double y2) {
    auto profile = [&](double x) {
        const double y = mix(y0, y2, (x - x0) / (x2 - x0));
        const double d = .024 - .006 * smooth((x - .52) / .23);
        return Rail{skin(x * side, y + .010, .003), skin(x * side, y + .003, d),
                    skin(x * side, y - .003, d), skin(x * side, y - .010, .003)};
    };
    Rail a = profile(x0);
    if (x0 > 0)
        m.face(trim, 0x171b21, a[0], a[1], a[2], a[3], -X * side);
    for (double x : {x1, x2}) {
        const Rail b = profile(x);
        m.face(trim, 0x2a3543, a[0], b[0], b[1], a[1], Y);
        m.face(trim, 0x1b222b, a[1], b[1], b[2], a[2], -Z);
        m.face(trim, 0x090c11, a[2], b[2], b[3], a[3], -Y);
        a = b;
    }
    m.face(trim, 0x171b21, a[0], a[1], a[2], a[3], X * side);
}

inline void splitter(Mesh &m, int side) {
    // Leading edge offsets include the deeper tips of the original fins.
    // The raised outer ends terminate inside the painted bumper cheeks.
    struct Step {
        double x, y, depth;
    };
    constexpr Step path[] = {{0, .146, 2.103},    {.250, .147, 2.099}, {.450, .148, 2.087},
                             {.565, .145, 2.034}, {.680, .145, 1.981}, {.746, .151, 1.918},
                             {.800, .167, 1.818}};
    auto cut = [&](Step s) {
        const V p{s.x * side, s.y, -s.depth};
        const double h = .022 - .016 * smooth((s.x - .67) / .13);
        return std::array<V, 5>{p + Z * .09, p + Z * .005, p - Y * (h * .2), p - Y * (h * .9) + Z * .004,
                                p - Y * h + Z * .09};
    };
    auto a = cut(path[0]);
    for (size_t i = 1; i < std::size(path); ++i) {
        const auto b = cut(path[i]);
        m.face(trim, 0x1a222a, a[0], b[0], b[1], a[1], Y);
        m.face(trim, 0x424d58, a[1], b[1], b[2], a[2], Y - Z);
        m.face(trim, 0x131b23, a[2], b[2], b[3], a[3], -Z);
        m.face(trim, 0x0f1318, a[3], b[3], b[4], a[4], -Y);
        a = b;
    }
}
} // namespace concept_face

inline void concept_nose(Mesh &m) {
    using namespace concept_face;
    constexpr Section mouth[] = {
        {{0, .351, 0, -.030}, {0, .164, 0, .031}},
        {{.185, .358, -.002, -.030}, {.185, .167, -.005, .031}},
        {{.311, .356, -.014, -.030}, {.362, .179, -.023, .029}},
        {{.344, .336, -.022, -.024}, {.394, .199, -.031, .015}},
    };
    constexpr Section scoop[] = {
        {{.523, .268, .024, -.014}, {.533, .218, .021, .016}},
        {{.541, .305, .012, -.024}, {.552, .187, .011, .027}},
        {{.660, .352, -.004, -.027}, {.667, .185, -.012, .028}},
        {{.736, .387, -.011, -.029}, {.740, .216, -.018, .020}},
        {{.764, .387, -.018, -.033}, {.767, .321, -.019, -.002}},
    };
    for (int side : {-1, 1}) {
        duct(m, side, mouth, true);
        duct(m, side, scoop, false);
        blade(m, side, 0, .186, .347, .249, .262);
        blade(m, side, .546, .635, .742, .242, .304);
        splitter(m, side);
    }
}
} // namespace touge
