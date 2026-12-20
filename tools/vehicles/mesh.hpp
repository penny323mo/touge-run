#pragma once
// Small offline mesh writer. Right handed metres, +Y up, nose facing -Z.
// No runtime dependency. Godot consumes clockwise triangles in pack.gd.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <fstream>
#include <functional>
#include <iostream>
#include <map>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>

namespace touge {
constexpr double pi = 3.14159265358979323846;
using Color = uint32_t;
constexpr Color white = 0xffffff, seal = 0x080b10, graphite = 0x202932, metal = 0x626c78, silver = 0xafb8bf,
                lens = 0x981423;
constexpr auto paint = "White", glass = "Windows", stop = "TailRed", trim = "BodyTrim", head = "LampGlass",
               rubber = "Tyre", alloy = "Machined";

struct V {
    double x = 0, y = 0, z = 0;
    V operator+(V b) const { return {x + b.x, y + b.y, z + b.z}; }
    V operator-(V b) const { return {x - b.x, y - b.y, z - b.z}; }
    V operator*(double k) const { return {k * x, k * y, k * z}; }
    V operator-() const { return {-x, -y, -z}; }
    double dot(V b) const { return x * b.x + y * b.y + z * b.z; }
    V cross(V b) const { return {y * b.z - z * b.y, z * b.x - x * b.z, x * b.y - y * b.x}; }
    double len() const { return std::sqrt(dot(*this)); }
    V unit() const {
        double n = len();
        return n > 1e-10 ? *this * (1 / n) : V{};
    }
};
constexpr V X{1, 0, 0}, Y{0, 1, 0}, Z{0, 0, 1};
struct UV {
    double u = .75, v = .5;
};
struct Vert {
    V p, n;
    Color c;
    UV uv;
};
inline double clamp(double t) {
    return std::clamp(t, 0., 1.);
}
inline double mix(double a, double b, double t) {
    return a + (b - a) * t;
}
inline double smooth(double x) {
    x = clamp(x);
    return x * x * (3 - 2 * x);
}
inline double bell(double x) {
    return std::exp(-x * x);
}
inline V blend(V a, V b, double t) {
    return a + (b - a) * t;
}
inline double sq(double t) {
    return t * t;
}
inline void demand(bool ok, const std::string &why) {
    if (!ok)
        throw std::runtime_error(why);
}
using Points = std::vector<V>;
struct Surface {
    std::vector<Vert> verts;
    std::vector<uint32_t> idx;
    void tri(uint32_t a, uint32_t b, uint32_t c) {
        auto n = (verts[b].p - verts[a].p).cross(verts[c].p - verts[a].p);
        if (n.len() < 1e-11)
            return;
        if (n.dot(verts[a].n + verts[b].n + verts[c].n) > 0)
            std::swap(b, c);
        idx.insert(idx.end(), {a, b, c});
    }
};
inline void word(std::ostream &s, uint32_t v) {
    s.write(reinterpret_cast<const char *>(&v), 4);
}
inline void real(std::ostream &s, double v) {
    float f = static_cast<float>(v);
    demand(std::isfinite(f) && std::abs(f) < 10, "coordinate outside model");
    s.write(reinterpret_cast<const char *>(&f), 4);
}
inline void vec(std::ostream &s, V p) {
    real(s, p.x);
    real(s, p.y);
    real(s, p.z);
}
inline void label(std::ostream &s, const std::string &v) {
    word(s, v.size());
    s.write(v.data(), v.size());
}

struct Mesh {
    std::map<std::string, Surface> groups;
    // A smooth rectangular patch. Normals use the analytic surface just
    // to either side of a sample, independent of the triangle diagonal.
    template <class Fn>
    void patch(const char *mat, Color col, int nu, int nv, V outward, Fn pos, bool plate = false) {
        auto &g = groups[mat];
        const uint32_t base = g.verts.size(), stride = nu + 1;
        for (int j = 0; j <= nv; j++)
            for (int i = 0; i <= nu; i++) {
                const double u = double(i) / nu, v = double(j) / nv, d = 1e-4;
                V p = pos(u, v);
                V a = pos(std::min(1., u + d), v) - pos(std::max(0., u - d), v);
                V b = pos(u, std::min(1., v + d)) - pos(u, std::max(0., v - d));
                V n = a.unit().cross(b.unit()).unit();
                if (n.dot(outward) < 0)
                    n = -n;
                if (n.len() < .1)
                    n = outward.unit();
                auto uv = plate ? UV{u * .4375, (1 - v) * .4375} : UV{};
                g.verts.push_back({p, n, col, uv});
                if (i && j) {
                    auto t = base + j * stride + i;
                    g.tri(t - stride - 1, t - stride, t);
                    g.tri(t - stride - 1, t, t - 1);
                }
            }
    }
    void face(const char *mat, Color col, V a, V b, V c, V d, V out) {
        patch(mat, col, 1, 1, out,
              [&](double u, double v) { return blend(blend(a, b, u), blend(d, c, u), v); });
    }
    // Local vectors are half dimensions. Used for small, machined parts.
    void box(const char *mat, Color c, V ctr, V a, V b, V d) {
        for (int sign : {-1, 1}) {
            V p = ctr + a * sign;
            face(mat, c, p - b - d, p + b - d, p + b + d, p - b + d, a * sign);
            p = ctr + b * sign;
            face(mat, c, p - a - d, p + a - d, p + a + d, p - a + d, b * sign);
            p = ctr + d * sign;
            face(mat, c, p - a - b, p + a - b, p + a + b, p - a + b, d * sign);
        }
    }
    // Round bead / wire / extrusion along a 3D path.
    void tube(const char *mat, Color col, const Points &pts, double r, V hint, int sides = 6) {
        auto &g = groups[mat];
        auto base = uint32_t(g.verts.size());
        for (size_t i = 0; i < pts.size(); i++) {
            V t = (pts[std::min(i + 1, pts.size() - 1)] - pts[i ? i - 1 : 0]).unit();
            V a = t.cross(hint).unit(), b = a.cross(t).unit();
            if (a.len() < .5)
                throw std::runtime_error("parallel extrusion frame");
            for (int j = 0; j < sides; j++) {
                double theta = j * 2 * pi / sides;
                V n = a * std::cos(theta) + b * std::sin(theta);
                g.verts.push_back({pts[i] + n * r, n, col, {}});
            }
            if (!i)
                continue;
            for (int j = 0; j < sides; j++) {
                auto ia = base + uint32_t(i * sides + j), ib = base + uint32_t(i * sides + (j + 1) % sides);
                g.tri(ia - sides, ib - sides, ib);
                g.tri(ia - sides, ib, ia);
            }
        }
    }
    template <class Fn>
    void line(const char *mat, Color col, double r, V hint, int n, Fn f, int sides = 5) {
        Points p;
        for (int i = 0; i <= n; i++)
            p.push_back(f(double(i) / n));
        tube(mat, col, p, r, hint, sides);
    }
    // Closed elliptic cylinder or exhaust lip with independently controlled
    // radii at the two ends. Leave the middle open for an inset.
    void ring(const char *mat, Color col, V p, V q, V a, V b, double k0, double k1, int n = 24) {
        auto &g = groups[mat];
        auto base = uint32_t(g.verts.size());
        for (int i = 0; i < n; i++) {
            double t = i * 2 * pi / n;
            V rad = a * std::cos(t) + b * std::sin(t);
            V tang = b * std::cos(t) - a * std::sin(t);
            V normal = (q - p + rad * (k1 - k0)).cross(tang).unit();
            if ((q - p).len() > 1e-6 && normal.dot(rad) < 0)
                normal = -normal;
            if ((q - p).len() <= 1e-6)
                normal = a.cross(b).unit();
            g.verts.push_back({p + rad * k0, normal, col, {}});
            g.verts.push_back({q + rad * k1, normal, col, {}});
        }
        for (int i = 0; i < n; i++) {
            auto j = base + 2 * i, k = base + 2 * ((i + 1) % n);
            g.tri(j, j + 1, k + 1);
            g.tri(j, k + 1, k);
        }
    }
    int count() const {
        int n = 0;
        for (auto &pair : groups)
            n += pair.second.idx.size() / 3;
        return n;
    }
    void emit(std::ostream &s, const std::string &name, V center) const {
        label(s, name);
        vec(s, center);
        word(s, groups.size());
        for (auto &[key, g] : groups) {
            demand(!g.idx.empty() && g.idx.size() % 3 == 0, "empty or invalid surface " + key);
            label(s, key);
            word(s, g.verts.size());
            word(s, g.idx.size());
            for (auto &v : g.verts)
                vec(s, v.p);
            for (auto &v : g.verts) {
                demand(std::abs(v.n.len() - 1) < .0001, "bad normal in " + name + "/" + key);
                vec(s, v.n);
            }
            for (auto &v : g.verts)
                word(s, v.c);
            for (auto &v : g.verts) {
                real(s, v.uv.u);
                real(s, v.uv.v);
            }
            for (auto i : g.idx) {
                demand(i < g.verts.size(), "bad index");
                word(s, i);
            }
        }
    }
};
} // namespace touge
