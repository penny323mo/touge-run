#include "aero.hpp"
#include "livery.hpp"
#include "occlusion.hpp"
#include "wheels.hpp"
#include "fascia.hpp"
#include "classic.hpp"
#include "road_bodies.hpp"
#include "open_wheel.hpp"
#include "motorbike.hpp"
#include <filesystem>
#include <set>

using namespace touge;

// Shadow hull follows this model's deck and glasshouse. Wheels are
// excluded, like the existing body-only shadow. No full-detail second pass.
Mesh caster(const Design &d) {
    Mesh m;
    Coachwork car(d);
    auto h = d.half();
    m.patch(trim, white, 24, 10, Y, [&](double u, double v) { return d.top(mix(-h, h, u), 2 * v - 1); });
    m.patch(trim, white, 5, 8, Y, [&](double u, double v) { return car.roof(u, 2 * v - 1); });
    for (int s : {-1, 1}) {
        m.patch(trim, white, 8, 4, Z * s, [&](double u, double v) { return car.screen(s, u * 2 - 1, v); });
        m.patch(trim, white, 8, 4, X * s, [&](double u, double v) { return car.window(s, u, v); });
        m.patch(trim, white, 24, 3, X * s, [&](double u, double v) {
            double z = mix(-h, h, u);
            return d.flank(z, mix(d.sill(z), d.crown(z, 1), v), s);
        });
        m.patch(trim, white, 10, 3, Z * s, [&](double u, double v) {
            return d.end(s, 2 * u - 1, mix(d.base() + .023, d.crown(h * s, std::abs(2 * u - 1)), v));
        });
    }
    return m;
}

// These checks describe the shape, not its file size. Adjacent surfaces
// must coincide, and no corner of the bonnet may turn back on itself.
void check_skin(const Design &d) {
    if (d.type == Type::Hatch) {
        // The small three-door has to read as a rally car even with the vinyl off.
        // Keep both axles and the road-contact envelope fixed as the roof recedes.
        demand(d.length == 4.50 && d.width == 1.63 && d.axles == 2.66, "Pod chassis changed");
        demand(!d.fourDoors() && d.roofHeight <= 1.37 && d.rearBrow < d.hub() &&
                   d.rearBrow - d.frontBrow <= 1.528,
               "Pod needs a low, short three-door cabin");
        demand(d.rearFoot > d.hub() + d.arch() && d.half() - d.rearFoot < .17,
               "Pod rear glass must land on its liftgate");
    }
    for (int s : {-1, 1}) {
        for (int i = 0; i <= 120; i++) {
            double u = double(i) / 120;
            double z = s * d.hub() + d.arch() * std::cos(pi * u);
            double lip = d.tyre + d.arch() * std::sin(pi * u);
            demand(d.crown(z, 1) > lip + .039, "wheel arch intersects shoulder");
            double y = mix(d.base() + .023, d.crown(s * d.half(), 1), u);
            V side = d.flank(s * d.half(), mix(d.sill(s * d.half()), d.crown(s * d.half(), 1), u), 1);
            V upper = d.top(s * d.half(), u);
            demand((d.end(s, 1, y) - side).len() < 1e-6, "split at corner");
            demand((d.end(s, u, upper.y) - upper).len() < 1e-6, "split at deck");
            constexpr double step = 1e-5;
            for (int j = 0; j <= 100; j++) {
                auto station = s * (d.half() - .007 * j);
                double t = u * .9999;
                V p = d.top(station, t);
                auto along = d.top(station + step, t) - p;
                auto across = d.top(station, t + step) - p;
                demand(along.cross(across).y > step * step * .1, "folded front or rear wing");
            }
        }
    }
}

void writeCar(const std::filesystem::path &out, const char *id, const RunningGear &d, Mesh &body,
              const Mesh &shadow, const Mesh &detail, V pivot = {}, double lowerBy = 0.) {
    for (auto role : {paint, glass, trim, head, stop})
        demand(body.groups.count(role), "missing material");
    Mesh left = wheel(d, -1), right = wheel(d, 1);
    Visibility(body).bake(body);
    Visibility(left).bake(left, true);
    Visibility(right).bake(right, true);
    const int filmCount = lowerBy == 0. ? detail.count() : 0;
    int count = body.count() + detail.count() + 2 * left.count() + 2 * right.count();
    demand(count < 90000, "mobile face budget");
    demand(shadow.count() < 2000, "shadow budget");
    std::ofstream file(out / (std::string(id) + ".meshbin"), std::ios::binary);
    demand(file.good(), "output directory missing or unwritable");
    word(file, 0x43524732);
    label(file, id);
    real(file, d.tyre);
    body.emit(file, "Body", {});
    for (int axle : {-1, 1})
        for (int side : {-1, 1}) {
            std::string tag = axle < 0 ? "F" : "R";
            (side < 0 ? left : right)
                .emit(file, tag + (side < 0 ? "L" : "R"), {side * d.centerX, d.tyre, d.hub * axle});
        }
    shadow.emit(file, "Caster", {});
    if (lowerBy < 0.) {
        detail.emit(file, "Popups", pivot);
        real(file, lowerBy);
    } else
        detail.emit(file, "RaceFilm", {});
    file.flush();
    demand(file.good(), "mesh write failed");
    std::cout << id << " " << count << " tris, " << filmCount << " optional, " << body.groups.size()
              << " body materials\n";
}

void build(const Design &d, const std::filesystem::path &out) {
    Coachwork car(d);
    car.lower();
    car.cabin();
    Fascia{d, car.shell}.fit();
    Exterior(car).fit();
    Livery film(car);
    film.build();
    writeCar(out, d.id, runningGear(d), car.shell, caster(d), film.m);
}

int main(int argc, char **argv) {
    try {
        demand(argc == 2, "usage: build-vehicles <existing output directory>");
        std::set<int> plates;
        for (const auto &d : designs) {
            demand(plates.insert(d.number).second, "duplicate vehicle number");
            check_skin(d);
            build(d, argv[1]);
        }
        demand(plates.insert(5).second, "duplicate classic vehicle number");
        Classic classic;
        classic.build();
        Visibility(classic.lamps).bake(classic.lamps);
        for (auto &entry : classic.lamps.groups)
            for (auto &v : entry.second.verts)
                v.p = v.p - Classic::hinge;
        writeCar(argv[1], "tofu", Classic::gear, classic.shell, classic.shadow(), classic.lamps,
                 Classic::hinge, -Classic::travel);
        for (const auto &d : roadDesigns) {
            demand(plates.insert(d.number).second, "duplicate road vehicle number");
            RoadShell road(d);
            road.build();
            writeCar(argv[1], d.id, road.gear, road.body, road.caster(), road.film);
        }
        for (const auto &entry : openwheel::grids)
            demand(plates.insert(entry.number).second, "duplicate race vehicle number");
        openwheel::build(argv[1]);
        demand(plates.insert(16).second, "duplicate MOTO R number");
        Motorbike bike;
        bike.build();
        bike.write(argv[1]);
    } catch (const std::exception &e) {
        std::cerr << e.what() << "\n";
        return 1;
    }
}
