#pragma once
#include "mesh.hpp"

namespace touge {
// Bake the short-range sky visibility of the actual body, spoilers and
// recesses. These rays are only traced while authoring a car on the Mac.
// No screen-space blur, render targets or ray tracing on the phone.
class Visibility {
    struct Facet {
        V a, ab, ac, middle;
        double trace(V p, V d, double limit) const {
            V h = d.cross(ac);
            double det = ab.dot(h);
            if (std::abs(det) < 1e-12)
                return limit;
            V delta = p - a;
            double inv = 1 / det, u = delta.dot(h) * inv;
            if (u < 0 || u > 1)
                return limit;
            auto q = delta.cross(ab);
            double v = d.dot(q) * inv;
            if (v < 0 || v + u > 1)
                return limit;
            double t = ac.dot(q) * inv;
            return t > .00015 && t < limit ? t : limit;
        }
    };
    struct Bounds {
        V lo{100., 100., 100.}, hi{-100., -100., -100.};
        void include(V p) {
            lo = {std::min(lo.x, p.x), std::min(lo.y, p.y), std::min(lo.z, p.z)};
            hi = {std::max(hi.x, p.x), std::max(hi.y, p.y), std::max(hi.z, p.z)};
        }
        bool hits(V p, V inv, double limit) const {
            double x0 = (lo.x - p.x) * inv.x, x1 = (hi.x - p.x) * inv.x;
            double y0 = (lo.y - p.y) * inv.y, y1 = (hi.y - p.y) * inv.y;
            double z0 = (lo.z - p.z) * inv.z, z1 = (hi.z - p.z) * inv.z;
            double entry = std::max({0., std::min(x0, x1), std::min(y0, y1), std::min(z0, z1)});
            double exit = std::min({limit, std::max(x0, x1), std::max(y0, y1), std::max(z0, z1)});
            return entry <= exit;
        }
    };
    struct Node {
        Bounds box;
        int from, to, left, right;
    };
    std::vector<Facet> faces;
    std::vector<Node> nodes;
    int split(int begin, int end) {
        int index = int(nodes.size());
        Bounds box;
        for (int i = begin; i < end; i++) {
            const auto &f = faces[i];
            box.include(f.a);
            box.include(f.a + f.ab);
            box.include(f.a + f.ac);
        }
        nodes.push_back({box, begin, end, -1, -1});
        if (end - begin > 7) {
            V e = box.hi - box.lo;
            V axis = (e.x > e.y && e.x > e.z) ? X : (e.y > e.z ? Y : Z);
            int middle = (begin + end) / 2;
            std::nth_element(
                faces.begin() + begin, faces.begin() + middle, faces.begin() + end,
                [&](const Facet &a, const Facet &b) { return a.middle.dot(axis) < b.middle.dot(axis); });
            int left = split(begin, middle);
            int right = split(middle, end);
            nodes[index].left = left;
            nodes[index].right = right;
        }
        return index;
    }
    double trace(int index, V p, V d, V inv, double limit) const {
        const auto &n = nodes[index];
        if (!n.box.hits(p, inv, limit))
            return limit;
        if (n.left < 0) {
            for (int i = n.from; i < n.to; i++)
                limit = faces[i].trace(p, d, limit);
            return limit;
        }
        return trace(n.right, p, d, inv, trace(n.left, p, d, inv, limit));
    }
    static double reciprocal(double n) { return std::abs(n) < 1e-12 ? std::copysign(1e12, n) : 1 / n; }

    // A fixed cosine-weighted disc yields the same result on a second
    // build. Distances taper to zero occlusion at the local sample radius.
    double sample(const Vert &v, double radius) const {
        constexpr int count = 32;
        static const auto directions = [] {
            std::array<V, count> samples{};
            for (int i = 0; i < count; i++) {
                double angle = i * 2.39996322972865, f = (i + .5) / count;
                double r = std::sqrt(f);
                samples[i] = {r * std::cos(angle), r * std::sin(angle), std::sqrt(1 - f)};
            }
            return samples;
        }();
        V n = v.n, a = n.cross(std::abs(n.y) > .91 ? Z : Y).unit(), b = n.cross(a);
        V p = v.p + n * .0025;
        double blocked = 0;
        for (V local : directions) {
            V d = a * local.x + b * local.y + n * local.z;
            V inv{reciprocal(d.x), reciprocal(d.y), reciprocal(d.z)};
            double hit = trace(0, p, d, inv, radius);
            blocked += sq(1 - hit / radius);
        }
        return blocked / count;
    }

  public:
    explicit Visibility(const Mesh &m) {
        for (const auto &[name, g] : m.groups) {
            if (name == glass)
                continue;
            for (size_t i = 0; i < g.idx.size(); i += 3) {
                V a = g.verts[g.idx[i]].p, b = g.verts[g.idx[i + 1]].p, c = g.verts[g.idx[i + 2]].p;
                faces.push_back({a, b - a, c - a, (a + b + c) * (1. / 3.)});
            }
        }
        demand(!faces.empty(), "empty occlusion mesh");
        split(0, int(faces.size()));
    }
    void bake(Mesh &m, bool wheel = false) const {
        for (auto &[name, g] : m.groups) {
            if (name != paint && name != trim && name != alloy)
                continue;
            std::vector<double> ao, total(g.verts.size()), weights(g.verts.size());
            ao.reserve(g.verts.size());
            for (auto &v : g.verts)
                ao.push_back(sample(v, wheel ? .091 : .287));
            // Filter locally along the actual mesh. Do not bleed across a
            // panel gap, a separate lamp or the cut edge of an air intake.
            for (size_t i = 0; i < g.idx.size(); i += 3) {
                for (int j = 0; j < 3; j++) {
                    auto a = g.idx[i + j], b = g.idx[i + (j + 1) % 3];
                    double w = 1 / (1 + sq((g.verts[a].p - g.verts[b].p).len() / .058));
                    total[a] += w * ao[b];
                    total[b] += w * ao[a];
                    weights[a] += w;
                    weights[b] += w;
                }
            }
            for (size_t i = 0; i < g.verts.size(); i++) {
                auto &v = g.verts[i];
                double occ = (ao[i] * 4 + total[i]) / (4 + weights[i]);
                double factor =
                    name == paint ? 1 - .48 * occ : 1 - .52 * std::sqrt(occ) * smooth(occ / .13);
                if (name == paint)
                    factor *= .76 + .24 * smooth((v.p.y - .102) / .42);
                auto scale = [&](int bit) {
                    return Color(std::lround(((v.c >> bit) & 255) * factor)) << bit;
                };
                v.c = scale(16) | scale(8) | scale(0);
            }
        }
    }
};
} // namespace touge
