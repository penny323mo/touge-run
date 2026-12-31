#pragma once
#include "kart_chassis.hpp"
#include "formula_chassis.hpp"
#include "race_slicks.hpp"
#include "occlusion.hpp"
#include <filesystem>

namespace touge::openwheel {

// The hood view sits ahead of the pilot and safety hoop. Check both the
// static envelope and the unobstructed centreline over the front suspension.
inline void validate(const Chassis &c) {
    double nose = 0, tail = 0;
    for (const Mesh *part : {&c.body, &c.film}) {
        for (const auto &group : part->groups) {
            const Surface &g = group.second;
            for (const auto &v : g.verts) {
                const V p = v.p;
                demand(std::abs(p.x) <= c.d.width * .5 + .0001 && std::abs(p.z) <= c.d.half + .0001 &&
                           p.y > .035,
                       "race body outside catalogue envelope");
                if (p.z < c.d.eyeZ && std::abs(p.x) < .12)
                    demand(p.y < c.d.eye - .13, "race body blocks bonnet view");
                nose = std::min(nose, p.z);
                tail = std::max(tail, p.z);
            }
            for (size_t i = 0; i < g.idx.size(); i += 3) {
                const auto &a = g.verts[g.idx[i]];
                const auto &b = g.verts[g.idx[i + 1]];
                const auto &d = g.verts[g.idx[i + 2]];
                V n = (b.p - a.p).cross(d.p - a.p);
                demand(n.dot(a.n + b.n + d.n) < 0., "open-wheel face winding");
            }
        }
    }
    demand(std::abs(nose + c.d.half) < .0001 && std::abs(tail - c.d.half) < .0001, "race body length");
}
// Opposite sides share a radial prescription. Front and rear rubber differ
// in width, offset and rim dimensions, so the normal car writer cannot copy
// the fronts to the rear axle. Keep the same binary contract and AO baker.
inline void write(Chassis &car, const std::filesystem::path &out) {
    auto &d = car.d;
    validate(car);
    for (auto role : {paint, glass, trim, head, stop})
        demand(car.body.groups.count(role), "missing race material");
    demand(car.body.groups.size() == 5 && car.film.groups.size() == 1 && car.film.groups.count(trim),
           "race draw calls");
    demand(car.shadow.count() > 0 && car.shadow.count() < 2000, "race shadow budget");
    Mesh wheels[4];
    int wheelFaces = 0;
    for (int end : {-1, 1})
        for (int side : {-1, 1}) {
            Mesh &wheel = wheels[(end > 0 ? 2 : 0) + (side > 0 ? 1 : 0)];
            wheel = slick(d, end, side);
            demand(wheel.groups.size() == 2 && wheel.groups.count(alloy), "wheel material budget");
            double bottom = d.radius;
            for (const auto &v : wheel.groups.at(rubber).verts) {
                bottom = std::min(bottom, v.p.y + d.radius);
                demand(std::hypot(v.p.y, v.p.z) <= d.radius + .0001 &&
                           std::abs(v.p.x) <= d.breadth(end) * .5 + .0001,
                       "slick outside tyre envelope");
            }
            demand(std::abs(bottom) < .0001, "tyre contact");
            wheelFaces += wheel.count();
        }
    int faces = car.body.count() + car.film.count() + wheelFaces;
    std::cout << d.id << " body " << car.body.count() << " four wheels " << wheelFaces << " race film "
              << car.film.count() << " total " << faces << " triangles, shadow " << car.shadow.count()
              << "\n"
              << std::flush;
    demand(faces < 90000, "open cockpit triangle budget");
    Visibility(car.body).bake(car.body);
    std::ofstream f(out / (std::string(d.id) + ".meshbin"), std::ios::binary);
    demand(f.good(), "missing open-wheel output directory");
    word(f, 0x43524732);
    label(f, d.id);
    real(f, d.radius);
    car.body.emit(f, "Body", {});
    for (int end : {-1, 1})
        for (int side : {-1, 1}) {
            Mesh &m = wheels[(end > 0 ? 2 : 0) + (side > 0 ? 1 : 0)];
            Visibility(m).bake(m, true);
            m.emit(f, std::string(end < 0 ? "F" : "R") + (side < 0 ? "L" : "R"), d.pivot(end, side));
        }
    car.shadow.emit(f, "Caster", {});
    car.film.emit(f, "RaceFilm", {});
    f.flush();
    demand(f.good(), "open-wheel mesh write");
}
inline void build(const std::filesystem::path &out) {
    Kart kart(grids[0]);
    kart.build();
    write(kart, out);
    for (int i : {1, 2}) {
        SingleSeater car(grids[i]);
        car.build();
        write(car, out);
    }
}
} // namespace touge::openwheel
