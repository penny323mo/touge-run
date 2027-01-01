#pragma once
#include "mesh.hpp"

namespace touge {
namespace rear_gt {
// Wheel-aligned metres. The shoulder falls away much faster than the
// valance at the same X. Fit both to the GT's measured rear profile.
inline V skin(int side, double x, double y, double lift) {
    const double h = y - .46;
    const double crown = 1.8243 - .508 * sq(y - .45) - 1.086 * sq(std::max(0., y - .59));
    const double roll = sq(x) * (.0834 + sq(x) * (.0466 + .19 * sq(x) * h + .708 * sq(h)));
    return {side * x, y, crown - roll + lift};
}

// Corresponding points on the two edges of a strip, in rear elevation.
struct Cut {
    double ax, ay, bx, by;
};

// Each return folds back into the painted shell. Split the dark floor
// at mid-height to follow the compound curve under the outboard hooks.
template <size_t N>
inline void pocket(Mesh &m, int side, const Cut (&cuts)[N], bool centre) {
    using Row = std::array<V, 7>;
    constexpr Color finish[] = {0x28313c, 0x101620, 0x06090e, 0x06090e, 0x262f3a, 0x121822};
    Row a{};
    for (size_t i = 0; i < N; ++i) {
        const auto [ax, ay, bx, by] = cuts[i];
        const double end = i == N - 1 ? .015 : (i == 0 && !centre ? -.015 : 0.);
        const double x = (ax + bx) * .5, y = (ay + by) * .5;
        auto p = [&](double u, double v, double d) { return skin(side, u, v, d); };
        const Row b = {p(ax + 2 * end, ay + .021, -.014), p(ax + end, ay + .010, .039),
                       p(ax, ay, .016), p(x, y, .016), p(bx, by, .016),
                       p(bx + end, by - .010, .039), p(bx + 2 * end, by - .021, -.014)};
        if (i)
            for (int j = 0; j < 6; ++j)
                m.face(trim, finish[j], a[j], b[j], b[j + 1], a[j + 1], Z);
        if (end != 0.) {
            const V crest = p(x + end, y, .039), root = p(x + 2 * end, y, -.014);
            for (int j : {0, 6}) {
                const int k = j == 0 ? 1 : -1;
                m.face(trim, graphite, b[j], b[j + k], crest, root, Z);
                m.face(trim, 0x101620, b[j + k], b[j + 2 * k], b[3], crest, Z);
            }
        }
        a = b;
    }
}

// Traverse the outside of the light guide and return along the inside.
// The walls stay dark ruby when the car brakes. Only the lens emits.
template <size_t N>
inline void relief(Mesh &m, int side, const Cut (&cuts)[N], const char *mat, Color face, Color edge) {
    auto wall = [&](V a, V b, Color colour) {
        const V depth = Z * .031;
        m.face(trim, colour, a, b, b - depth, a - depth, Z.cross(b - a) * side);
    };
    V a, b, shoulder;
    for (size_t i = 0; i < N; ++i) {
        const auto [ax, ay, bx, by] = cuts[i];
        const V c = skin(side, ax, ay, .029), d = skin(side, bx, by, .032);
        // Recess the luminous core under a polished, unlit ruby rim.
        const bool lens_face = mat == stop;
        const V inset = lens_face ? blend(c, d, .23) + Z * .005 : c;
        if (i) {
            if (lens_face)
                m.face(trim, 0x70132b, a, c, inset, shoulder, Z);
            m.face(mat, face, shoulder, inset, d, b, Z);
            wall(a, c, edge);
            wall(d, b, 0x151921);
        } else {
            wall(d, c, edge);
        }
        a = c;
        b = d;
        shoulder = inset;
    }
    wall(a, b, edge);
}

// Tapered blades sit on the floor of the outboard duct. A narrow rolled
// shoulder catches the overhead strip while the return stays in shadow.
inline void vane(Mesh &m, int side, const Cut (&cuts)[3]) {
    using Rib = std::array<V, 4>;
    Rib a{};
    for (int i = 0; i < 3; ++i) {
        const Cut &s = cuts[i];
        auto p = [&](double f, double lift) { return skin(side, mix(s.ax, s.bx, f), mix(s.ay, s.by, f), lift); };
        const Rib b = {p(0., .012), p(.20, .040), p(.38, .043), p(1., .011)};
        if (i) {
            m.face(trim, 0x17212a, a[0], b[0], b[1], a[1], Y);
            m.face(trim, 0x364352, a[1], b[1], b[2], a[2], Z);
            m.face(trim, 0x111923, a[2], b[2], b[3], a[3], -Y);
        }
        if (i != 1)
            m.face(trim, seal, b[0], b[1], b[2], b[3], X * ((i - 1) * side));
        a = b;
    }
}

inline void deck(Mesh &m, int side) {
    // The blade is seated below the deck skin at both roots. Keep the
    // leading edge aft of the high stop lens, then sweep the tips forward.
    struct Station {
        double x, y, z, chord;
    };
    constexpr Station path[] = {{0., .921, 1.764, .155},   {.22, .922, 1.756, .155},
                                {.42, .924, 1.731, .155}, {.57, .924, 1.702, .151},
                                {.70, .914, 1.663, .150}, {.79, .893, 1.614, .132},
                                {.86, .842, 1.533, .095}};
    using Section = std::array<V, 6>;
    constexpr Color finish[] = {0x0d151d, 0x1d2530, 0x3b4654, 0x161f29, 0x080e14};
    constexpr V outward[] = {{0, 1, -1}, Y, {0, 1, 1}, Z, {0, -1, 1}};
    Section a{};
    for (const auto &s : path) {
        auto p = [&](double dy, double dz) -> V { return {s.x * side, s.y + s.chord * dy, s.z + s.chord * dz}; };
        const Section b = {p(-.94, -.85), p(-.42, -1.), p(0, -.13),
                           p(-.056, 0), p(-.31, 0), p(-.94, -.57)};
        if (s.x > 0)
            for (int j = 0; j < 5; ++j)
                m.face(trim, finish[j], a[j], b[j], b[j + 1], a[j + 1], outward[j]);
        a = b;
    }
    m.face(trim, graphite, a[0], a[1], a[2], a[5], X * side);
    m.face(trim, graphite, a[5], a[2], a[3], a[4], X * side);
}

inline void valance(Mesh &m, int side) {
    // Rolled sill above the existing number plate.
    std::array<V, 4> a{};
    for (double x : {0., .255, .477}) {
        const double y = .365 + .065 * x;
        auto p = [&](double dy, double dz) { return skin(side, x, y + dy, dz); };
        const std::array<V, 4> b = {p(.022, -.010), p(.008, .023), p(-.009, .022), p(-.016, -.010)};
        if (x > 0) {
            m.face(trim, 0x353e48, a[0], b[0], b[1], a[1], Y);
            m.face(trim, 0x202a34, a[1], b[1], b[2], a[2], Z);
            m.face(trim, seal, a[2], b[2], b[3], a[3], -Y);
        }
        a = b;
    }
    m.face(trim, graphite, a[0], a[1], a[2], a[3], X * side);

    const V lip{side * .57, .257, 1.804}, mouth = lip + Z * .009;
    const V u = X * .098, v = Y * .051;
    m.ring(trim, graphite, lip - Z * .09, lip, u, v, 1., 1., 14);
    m.ring(trim, 0x617182, lip, mouth, u, v, 1., .80, 14);
    m.ring(trim, 0x040609, mouth, mouth, u, v, 0., .80, 14);

    for (double x : {.26, .368}) {
        const V foot{x * side, .137, 1.799}, tip = foot + V{0, .167, .039};
        const V base = foot - Z * .25, root = tip - Z * .21, w = X * .011;
        m.face(trim, graphite, foot - w, foot + w, tip + w, tip - w, Z);
        m.face(trim, seal, base - w, base + w, foot + w, foot - w, -Y);
        for (V d : {w, -w})
            m.face(trim, seal, base + d, foot + d, tip + d, root + d, d);
    }
}
} // namespace rear_gt

inline void concept_tail(Mesh &m) {
    using namespace rear_gt;
    constexpr Cut fascia[] = {{0., .704, 0., .605},
                              {.382, .704, .376, .589}, {.549, .710, .516, .558},
                              {.680, .717, .638, .539}, {.781, .720, .719, .538},
                              {.870, .716, .779, .548}};
    constexpr Cut guide[] = {{.147, .680, .187, .651}, {.329, .682, .336, .647},
                             {.504, .690, .502, .649}, {.648, .698, .640, .655},
                             {.754, .701, .736, .657}, {.841, .695, .773, .650},
                             {.798, .620, .750, .615}, {.744, .560, .717, .595},
                             {.636, .564, .646, .598}, {.508, .596, .563, .613}};
    constexpr Cut badge[] = {{.010, .650, .010, .624}, {.085, .686, .082, .658}};
    constexpr Cut vent[] = {{.523, .360, .523, .323}, {.694, .448, .678, .326},
                            {.875, .521, .850, .349}};
    constexpr Cut low[] = {{.554, .349, .581, .339}, {.679, .380, .679, .353}, {.843, .410, .833, .376}};
    constexpr Cut high[] = {{.619, .391, .650, .386}, {.735, .444, .730, .410}, {.850, .489, .841, .451}};
    for (int side : {-1, 1}) {
        pocket(m, side, fascia, true);
        relief(m, side, guide, stop, white, 0x82132a);
        relief(m, side, badge, trim, 0x9aa8b5, metal);
        pocket(m, side, vent, false);
        vane(m, side, low);
        vane(m, side, high);
        valance(m, side);
        deck(m, side);
    }
}
} // namespace touge
