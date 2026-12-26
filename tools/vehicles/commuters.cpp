// Original civilian cars. Use the garage's metric sections, silhouettes
// and visibility baker, with a much smaller sampling grid for road traffic.
#include "body.hpp"
#include "occlusion.hpp"
#include <filesystem>
using namespace touge;
namespace {

constexpr std::array<Design, 3> profiles{
    {{"traffic_a", Type::Hatch, 12,    4.30, 1.82,  2.58,  .320,
      .104,        -1.29,       -.603, .936, 1.741, 1.437, .627,
      .761,        .704,        .913,  .903, .811,  .972,  {.672, .842, .865, .936, .851},
      .038,        .168,        5,     false},
     {"traffic_b", Type::Sedan, 23,    4.60, 2.02,  2.784, .348,
      .12,         -1.282,      -.492, .601, 1.507, 1.415, .718,
      .862,        .712,        .933,  .965, .855,  .974,  {.688, .87, .891, .948, .902},
      .04,         .204,        7,     false},
     {"liftback", Type::Coupe, 34,    4.20, 1.68,  2.37,  .297,
      .094,       -1.063,      -.394, .434, 1.654, 1.302, .586,
      .713,       .658,        .851,  .824, .738,  .932,  {.605, .775, .785, .86, .813},
      .018,       .121,        4,     false}}};

// One material per moving part. A constant surface tag, in UV.x, selects
// the optical response. Normals and per-vertex occlusion remain independent.
Mesh combine(Mesh &m, bool wheel = false) {
    Visibility(m).bake(m, wheel);
    Mesh out;
    auto &dst = out.groups["Street"];
    for (const auto &[key, group] : m.groups) {
        double tag = key == paint    ? 1.
                     : key == glass  ? 2.
                     : key == stop   ? 3.
                     : key == head   ? 4.
                     : key == alloy  ? 5.
                     : key == rubber ? 6.
                                     : 0.;
        uint32_t base = dst.verts.size();
        for (auto vertex : group.verts) {
            vertex.uv.u = tag;
            dst.verts.push_back(vertex);
        }
        for (auto i : group.idx)
            dst.idx.push_back(base + i);
    }
    return out;
}

Mesh roadWheel(const Design &d, int s) {
    Mesh m;
    const V x = X * s, outer = x * d.halfTyre, rim = outer - x * .007;
    const V b = Z * s;
    const double r = d.tyre;
    m.ring(rubber, seal, -outer, rim, Y, b, r * .97, r, 20);
    m.ring(rubber, graphite, rim, outer, Y, b, r, r * .895, 20);
    m.ring(rubber, 0x1a1e21, outer, outer, Y, b, r * .895, r * .67, 20);
    m.ring(alloy, 0x99a2a9, outer, outer, Y, b, r * .67, r * .594, 20);
    m.ring(trim, graphite, rim, rim, Y, b, r * .62, r * .01, 20);
    m.ring(alloy, silver, outer, outer, Y, b, r * .19, 0., 12);
    for (int i = 0; i < d.spokes; i++) {
        double a = 2 * pi * i / d.spokes;
        V v = Y * std::cos(a) + b * std::sin(a), w = x.cross(v);
        m.face(alloy, 0xb2b4b5, outer + v * r * .11 - w * .025, outer + v * r * .11 + w * .025,
               outer + v * r * .62 + w * .045, outer + v * r * .62 - w * .008, x);
    }
    return combine(m, true);
}

Mesh streetBody(const Design &d) {
    Coachwork form(d);
    Mesh &m = form.shell;
    const double h = d.half(), a = d.arch(), hub = d.hub();
    const bool hatch = d.type == Type::Hatch, wide = d.type == Type::Sedan;
    auto lateral = [](double u) { return -std::cos(pi * u); };
    // Both flank seams and the bonnet follow the same wheel-arch stations.
    auto panel = [&](double from, double to, int n, bool arch) {
        auto station = [&](double u) { return mix(from, to, arch ? .5 + .5 * lateral(u) : u); };
        auto lip = [&](double u) { return arch ? d.tyre + a * std::sin(pi * u) : d.sill(station(u)); };
        m.patch(paint, white, n, 12, Y, [&](double u, double v) { return d.top(station(u), lateral(v)); });
        for (int s : {-1, 1}) {
            m.patch(paint, white, n, 5, X * s, [&](double u, double v) {
                double z = station(u);
                return d.flank(z, mix(lip(u), d.crown(z, 1), v), s);
            });
            if (arch) {
                m.patch(trim, seal, n, 1, X * s, [&](double u, double v) {
                    auto p = d.flank(station(u), lip(u), s);
                    return blend(p, V{p.x - s * .175, d.sill(station(u)), p.z}, v);
                });
            } else {
                m.patch(trim, graphite, n, 1, X * s, [&](double u, double v) {
                    return d.flank(station(u), lip(u) + .012 + v * .079, s, .009);
                });
            }
        }
    };
    panel(-h, -hub - a, 5, false);
    panel(-hub - a, -hub + a, 12, true);
    panel(-hub + a, hub - a, 7, false);
    panel(hub - a, hub + a, 12, true);
    panel(hub + a, h, 5, false);
    m.patch(paint, white, 6, 8, Y, [&](double u, double v) { return form.roof(u, lateral(v)); });

    for (int s : {-1, 1}) {
        // Curved windscreens, rubber seals, and body-colour pillars.
        m.patch(paint, white, 8, 4, Z * s,
                [&](double u, double v) { return form.screen(s, lateral(u), v); });
        m.patch(glass, white, 10, 5, Z * s, [&](double u, double v) {
            return form.screen(s, lateral(u) * .922, .065 + .872 * v) + Z * (s * .014) + Y * .013;
        });
        m.patch(paint, white, 9, 4, X * s, [&](double u, double v) { return form.window(s, u, v); });
        const double divider = wide ? .468 : (hatch ? .519 : .643);
        for (int pane = 0; pane < 2; pane++) {
            double left = pane ? divider + .025 : .051,
                   right = pane ? (hatch ? .89 : .833) : divider - .025;
            m.patch(glass, white, 5, 4, X * s, [&](double u, double v) {
                return form.window(s, mix(left, right, u), .076 + v * .84) + X * (s * .014);
            });
        }
        for (double u : {.467, .861}) {
            if (u > .6 && !wide && !hatch)
                continue;
            double z = mix(d.frontFoot + .158, d.rearFoot - .158, u);
            auto p = d.flank(z, d.crown(z, 1) - .115, s, .012);
            m.box(alloy, metal, p, X * .014, Y * .017, Z * .071);
            m.patch(trim, 0x232834, 1, 4, X * s, [&](double w, double v) {
                return d.flank(z + .044 + w * .009, mix(d.sill(z) + .10, d.crown(z, 1) - .02, v), s, .006);
            });
        }
        auto mirror = form.window(s, .142, .118);
        m.box(trim, seal, mirror + X * (s * .102), X * .107, Y * .026, Z * .052);
        m.box(paint, white, mirror + V{s * .199, .051, 0}, X * .074, Y * .047, Z * .09);
        m.box(glass, silver, mirror + V{s * .199, .051, .093}, X * .065, Y * .038, Z * .006);

        m.patch(paint, white, 14, 6, Z * s, [&](double u, double v) {
            double t = lateral(u);
            return d.end(s, t, mix(d.base() + .023, d.crown(h * s, std::abs(t)), v));
        });
        // Lower air inlet / valance and rear registration recess.
        auto strip = [&](const char *mat, Color c, double lo, double hi, double y0, double y1,
                         double offset, double rise = 0., int divs = 8) {
            m.patch(mat, c, divs, 2, Z * s, [&](double u, double v) {
                return d.end(s, mix(lo, hi, u), mix(y0, y1, v) + u * rise, offset);
            });
        };
        strip(trim, seal, -.88, .88, .162, s > 0 ? .318 : .403, .022);
        strip(alloy, metal, -.74, .74, .196, .211, .037);
        for (int side : {-1, 1}) {
            if (s > 0) {
                double y = wide ? .736 : hatch ? .681 : .615;
                double in = wide ? .184 : hatch ? .588 : .323;
                double rise = hatch ? .094 : wide ? .038 : .012;
                strip(trim, seal, side * (in - .047), side * .982, y - .086, y + .089, .033, rise);
                strip(stop, lens, side * in, side * .97, y + .003, y + .057, .048, rise);
                strip(stop, lens, side * (in + .057), side * .933, y - .059, y - .03, .048, rise);
                strip(alloy, silver, side * (in + .029), side * (in + .158), y - .022, y + .002, .051,
                      rise * .22, 3);
                if (hatch)
                    strip(stop, lens, side * .89, side * .96, y - .116, y + .052, .059, rise, 2);
                if (wide)
                    strip(stop, lens, side * .813, side * .918, .262, .289, .043, .0, 2);
                // Two-piece chromed exhaust.
                auto outlet = d.end(1, .55 * side, .244, .051);
                m.ring(alloy, silver, outlet, outlet, X, Y, .048, .034, 10);
                m.ring(trim, seal, outlet, outlet, X, Y, .034, 0., 10);
            } else {
                strip(trim, seal, side * .36, side * .939, .473, .61, .029, .034);
                strip(head, white, side * .433, side * .9, .529, .587, .046, .031);
                strip(head, white, side * .639, side * .862, .493, .510, .047, .021, 3);
            }
        }
        if (s > 0) {
            double y = d.numberHeight();
            // Enamel frame, reflective plate and a stamped group of digits.
            strip(trim, seal, -.325, .325, y - .105, y + .095, .043);
            strip(trim, 0xd4d3c8, -.246, .246, y - .08, y + .066, .063);
            for (int i = 0; i < 6; i++) {
                double t = -.191 + i * .066 + (i >= 2 ? .025 : 0.);
                strip(trim, graphite, t, t + .029, y - .049, y + .003 + (i % 3) * .012, .071, 0., 1);
            }
            strip(alloy, silver, -.36, .36, y + .115, y + .136, .032);
            // A working high mount in the rear screen.
            m.patch(stop, lens, 4, 1, Z, [&](double u, double v) {
                return form.screen(1, (2 * u - 1) * .263, .798 + .048 * v) + V{0, .03, .033};
            });
            if (hatch) {
                auto tip = form.roof(1, 0);
                m.box(paint, white, tip + Z * .068 - Y * .037, X * (d.halfRoof * .985), Y * .021, Z * .114);
            }
        } else {
            strip(trim, seal, -.352, .352, .451, .561, .027);
            strip(alloy, metal, -.311, .311, .498, .517, .042);
        }
    }
    return combine(m);
}

Mesh streetShadow(const Design &d) {
    Mesh m;
    Coachwork c(d);
    auto h = d.half();
    m.patch(trim, white, 12, 6, Y, [&](double u, double v) { return d.top(mix(-h, h, u), 2 * v - 1); });
    m.patch(trim, white, 4, 4, Y, [&](double u, double v) { return c.roof(u, 2 * v - 1); });
    for (int s : {-1, 1}) {
        m.patch(trim, white, 5, 3, Z * s, [&](double u, double v) { return c.screen(s, u * 2 - 1, v); });
        m.patch(trim, white, 6, 2, X * s, [&](double u, double v) { return c.window(s, u, v); });
        m.patch(trim, white, 12, 2, X * s, [&](double u, double v) {
            double z = mix(-h, h, u);
            return d.flank(z, mix(d.sill(z), d.crown(z, 1), v), s);
        });
        m.patch(trim, white, 6, 2, Z * s, [&](double u, double v) {
            return d.end(s, 2 * u - 1, mix(d.base() + .023, d.crown(h * s, std::abs(2 * u - 1)), v));
        });
    }
    return m;
}

void writeStreet(const std::filesystem::path &out, const Design &d) {
    Mesh body = streetBody(d), left = roadWheel(d, -1), right = roadWheel(d, 1), shadow = streetShadow(d);
    int triangles = body.count() + 2 * (left.count() + right.count());
    demand(triangles <= 6500 && shadow.count() <= 800, "commuter budget exceeded");
    std::ofstream file(out / (std::string(d.id) + ".meshbin"), std::ios::binary);
    demand(file.good(), "cannot open commuter mesh");
    word(file, 0x43524732);
    label(file, d.id);
    real(file, d.tyre);
    body.emit(file, "Body", {});
    for (int axle : {-1, 1})
        for (int side : {-1, 1}) {
            std::string tag = axle < 0 ? "F" : "R";
            (side < 0 ? left : right)
                .emit(file, tag + (side < 0 ? "L" : "R"), {side * d.centerX(), d.tyre, d.hub() * axle});
        }
    shadow.emit(file, "Caster", {});
    file.flush();
    demand(file.good(), "short commuter mesh write");
    std::cout << d.id << ": " << triangles << " triangles, " << shadow.count() << " shadow\n";
}
} // namespace

int main(int argc, char **argv) {
    try {
        demand(argc == 2, "commuters <staging-directory>");
        for (const auto &d : profiles)
            writeStreet(argv[1], d);
    } catch (const std::exception &e) {
        std::cerr << e.what() << '\n';
        return 1;
    }
}
