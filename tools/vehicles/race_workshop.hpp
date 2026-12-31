#pragma once
#include "mesh.hpp"

// Shared fabrication tools for the three open-cockpit cars. Units are
// metres. The frames below deliberately work for mirrored right/left parts.
namespace touge::openwheel {
constexpr Color carbon = 0x161d29, twill = 0x252f3c, black = 0x060b12, cream = 0xf9f6ea, ice = 0x63fff2,
                orange = 0xff6322, gold = 0xffc82c, bronze = 0xc98a47, zinc = 0xc5cdda;
struct Layout {
    const char *id;
    int number;
    double half, width, axle, radius, front, rear, eye, eyeZ;
    Color stripe, key, suit;
    bool kart() const { return number == 13; }
    bool gp() const { return number == 15; }
    double breadth(int end) const { return end < 0 ? front : rear; }
    V pivot(int end, int side) const { return {side * (width - breadth(end)) * .5, radius, end * axle}; }
};
constexpr Layout grids[] = {
    {"kart", 13, .965, 1.38, .525, .14, .132, .205, .78, -.335, orange, 0x152645, 0x1b3155},
    {"formula", 14, 2.43, 1.87, 1.455, .334, .258, .325, .95, -.79, gold, 0x092e43, 0x0c555e},
    {"grandprix", 15, 2.61, 2., 1.65, .36, .315, .402, .92, -.80, ice, 0x1e1937, 0x302057}};
struct XY {
    double x, y;
};
inline V quad(V a, V b, V c, double u) {
    return blend(blend(a, b, u), blend(b, c, u), u);
}
inline V bez(V a, V b, V c, V d, double u) {
    return blend(quad(a, b, c, u), quad(b, c, d, u), u);
}
inline V basis(V axis) {
    return axis.cross(std::abs(axis.y) < .86 ? Y : Z).unit();
}
inline XY profile(double t, double power) {
    double x = std::cos(t), y = std::sin(t);
    double k = std::pow(std::pow(std::abs(x), power) + std::pow(std::abs(y), power), -1 / power);
    return {x * k, y * k};
}
inline void bar(Mesh &m, Color c, V a, V b, double r, int n = 10, const char *mat = trim) {
    V e = (b - a).unit(), u = basis(e) * r, v = e.cross(u);
    m.ring(mat, c, a, b, u, v, 1, 1, n);
    m.ring(mat, c, a, a, v, u, 0, 1, n);
    m.ring(mat, c, b, b, u, v, 0, 1, n);
}
inline void box(Mesh &m, Color c, V centre, double x, double y, double z, const char *mat = trim) {
    m.box(mat, c, centre, X * (x * .5), Y * (y * .5), Z * (z * .5));
}
// A ring generated from a profile, traversed without a hard seam. Each
// vertex carries the outward normal from the actual local derivatives.
template <class Point, class Out>
inline void net(Mesh &m, const char *mat, Color c, int nu, int nv, Point pos, Out hint, bool wrap = false) {
    auto &g = m.groups[mat];
    auto base = uint32_t(g.verts.size());
    auto stride = uint32_t(nu + 1);
    for (int j = 0; j <= nv; j++)
        for (int i = 0; i <= nu; i++) {
            const double u = double(i) / nu, v = double(j) / nv, d = 1.e-5;
            V p = pos(u, v),
              a = pos(wrap ? u + d : std::min(1., u + d), v) - pos(wrap ? u - d : std::max(0., u - d), v);
            V b = pos(u, std::min(1., v + d)) - pos(u, std::max(0., v - d));
            V normal = a.unit().cross(b.unit()).unit(), h = hint(u, v).unit();
            if (normal.dot(h) < 0)
                normal = -normal;
            if (normal.len() < .5)
                normal = h;
            g.verts.push_back({p, normal, c, {}});
            if (i && j) {
                auto k = base + stride * j + i;
                g.tri(k - stride - 1, k - stride, k);
                g.tri(k - stride - 1, k, k - 1);
            }
        }
}
template <class Point>
inline void disc(Mesh &m, const char *mat, Color c, int steps, V center, V normal, Point point) {
    auto &g = m.groups[mat];
    auto base = uint32_t(g.verts.size());
    g.verts.push_back({center, normal, c, {}});
    for (int i = 0; i < steps; i++)
        g.verts.push_back({point(double(i) / steps), normal, c, {}});
    for (int i = 0; i < steps; i++)
        g.tri(base, base + i + 1, base + (i + 1) % steps + 1);
}
// Rounded forms use an explicit pole fan so normals and winding stay valid
// after the offline writer converts positions to single precision.
inline void pod(Mesh &m, Color c, V o, V a, V b, V d, int n = 16, int rows = 8, const char *mat = trim,
                double p = 2.) {
    auto point = [&](double u, double v) {
        XY xy = profile(2 * pi * u, p), zr = profile((v - .5) * pi, p);
        return o + (a * xy.x + b * xy.y) * zr.x + d * zr.y;
    };
    auto side = [&](double u, double v) { return point(u, mix(1. / rows, 1. - 1. / rows, v)); };
    net(m, mat, c, n, rows - 2, side, [&](double u, double v) { return side(u, v) - o; }, true);
    for (int s : {-1, 1})
        disc(m, mat, c, n, o + d * s, d.unit() * s, [&](double u) { return side(u, s > 0 ? 1. : 0.); });
}
inline void oval(Mesh &m, Color c, V o, double x, double y, double z, int n = 16, int rows = 8,
                 const char *mat = trim, double p = 2.) {
    pod(m, c, o, X * x, Y * y, Z * z, n, rows, mat, p);
}
// Shape-preserving cubic interpolation for unequal station spacings.
struct Rail {
    double z, x, y, rx, ry;
    Rail operator+(Rail a) const { return {z + a.z, x + a.x, y + a.y, rx + a.rx, ry + a.ry}; }
    Rail operator-(Rail a) const { return {z - a.z, x - a.x, y - a.y, rx - a.rx, ry - a.ry}; }
    Rail operator*(double k) const { return {z * k, x * k, y * k, rx * k, ry * k}; }
};
struct Loft {
    std::vector<Rail> stations;
    double power;
    Loft(std::initializer_list<Rail> r, double p = 2.8) : stations(r), power(p) {
        demand(stations.size() > 1, "loft needs stations");
        for (size_t i = 1; i < stations.size(); i++)
            demand(stations[i - 1].z < stations[i].z, "axial station order");
    }
    double start() const { return stations.front().z; }
    double end() const { return stations.back().z; }
    Rail at(double z) const {
        int n = int(stations.size()) - 1;
        int i = 0;
        while (i < n - 1 && z > stations[i + 1].z)
            ++i;
        Rail a = stations[i], b = stations[i + 1];
        double dz = b.z - a.z;
        auto slope = [&](int j) {
            auto sec = [&](int k) {
                return (stations[k + 1] - stations[k]) * (1. / (stations[k + 1].z - stations[k].z));
            };
            if (!j || j == n)
                return sec(j == 0 ? 0 : n - 1);
            Rail l = sec(j - 1), r = sec(j);
            auto hm = [](double f, double g) { return f * g <= 0. ? 0. : 2 * f * g / (f + g); };
            return Rail{1., hm(l.x, r.x), hm(l.y, r.y), hm(l.rx, r.rx), hm(l.ry, r.ry)};
        };
        double t = clamp((z - a.z) / dz), q = 1 - t;
        return a * (q * q * (1 + 2 * t)) + b * (t * t * (3 - 2 * t)) + slope(i) * (dz * t * q * q) -
               slope(i + 1) * (dz * t * t * q);
    }
    V point(double z, double theta, double lift = 0.) const {
        Rail q = at(z);
        XY xy = profile(theta, power);
        return {q.x + (q.rx + lift) * xy.x, q.y + (q.ry + lift) * xy.y, z};
    }
    void shell(Mesh &m, const char *mat = paint, Color c = white, int n = 28, int steps = 3,
               bool caps = true) const {
        for (size_t i = 1; i < stations.size(); i++) {
            auto z = [&](double t) { return mix(stations[i - 1].z, stations[i].z, t); };
            net(
                m, mat, c, n, steps, [&](double u, double v) { return point(z(v), 2 * pi * u); },
                [&](double u, double) { return X * std::cos(u * 2 * pi) + Y * std::sin(u * 2 * pi); },
                true);
        }
        if (caps)
            for (int s : {-1, 1}) {
                Rail q = s < 0 ? stations.front() : stations.back();
                disc(m, mat, c, n, {q.x, q.y, q.z}, Z * s,
                     [&](double t) { return point(q.z, 2 * pi * t); });
            }
    }
    // Decals follow the actual curved skin. Angles on the left side are
    // reflected about the vertical axis rather than rotating the artwork.
    void stripe(Mesh &m, Color c, int s, double z0, double z1, double a, double b, double w0, double w1,
                int steps = 24, double lift = .003) const {
        auto angle = [&](double u, double v) {
            double t = mix(a, b, smooth(u)) + (v - .5) * mix(w0, w1, u);
            return s > 0 ? t : pi - t;
        };
        net(
            m, trim, c, steps, 3,
            [&](double u, double v) { return point(mix(z0, z1, u), angle(u, v), lift); },
            [&](double u, double v) { return X * std::cos(angle(u, v)) + Y * std::sin(angle(u, v)); });
    }
};
// Shaped longitudinal panel extruded normal to the side or the floor.
// Both outlines must be ordered around an interior centre.
inline void slab(Mesh &m, const char *mat, Color c, V mid, V u, V v, V thickness,
                 const std::vector<XY> &outline) {
    auto at = [&](size_t i) {
        auto a = outline[i % outline.size()];
        return mid + u * a.x + v * a.y;
    };
    V center;
    for (size_t i = 0; i < outline.size(); i++)
        center = center + at(i);
    center = center * (1. / outline.size());
    for (size_t i = 0; i < outline.size(); i++) {
        V a = at(i), b = at(i + 1);
        m.face(mat, c, a - thickness, b - thickness, b + thickness, a + thickness, (a + b) * .5 - center);
        for (int s : {-1, 1}) {
            V t = thickness * s;
            auto &g = m.groups[mat];
            auto first = uint32_t(g.verts.size());
            for (V point : {center, a, b})
                g.verts.push_back({point + t, t.unit(), c, {}});
            g.tri(first, first + 1, first + 2);
        }
    }
}
// Slanted stencil digits. The small flat strokes are independent facets,
// which lets the same artwork conform to either a fairing or a wing.
template <class Fn> inline void number(Mesh &m, int value, Color c, V out, Fn point) {
    auto stroke = [&](int d, double x0, double y0, double x1, double y1, double w) {
        double dx = x1 - x0, dy = y1 - y0, inv = .5 * w / std::hypot(dx, dy);
        m.patch(trim, c, 4, 1, out, [&](double u, double v) {
            double x = mix(x0, x1, u) - dy * inv * (2 * v - 1), y = mix(y0, y1, u) + dx * inv * (2 * v - 1);
            return point((d * .49 + x * .47 + .13 * (y - .5)), y);
        });
    };
    stroke(0, .52, .03, .52, .98, .31);
    stroke(0, .22, .77, .56, .92, .18);
    int digit = value % 10;
    if (digit == 4) {
        stroke(1, .68, .02, .68, .98, .30);
        stroke(1, .04, .31, .94, .31, .164);
        stroke(1, .125, .30, .62, .935, .18);
    } else {
        for (double y : {.10, .50, .90})
            stroke(1, .07, y, .78, y, .165);
        stroke(1, .72, .055, .72, .515, .29);
        double x = digit == 3 ? .72 : .20;
        stroke(1, x, .485, x, .947, .29);
    }
}
struct Chassis {
    const Layout &d;
    Mesh body, film, shadow;
    explicit Chassis(const Layout &layout) : d(layout) {}
};
} // namespace touge::openwheel
