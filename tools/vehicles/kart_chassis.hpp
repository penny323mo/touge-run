#pragma once
#include "race_driver.hpp"

namespace touge::openwheel {
struct Kart : Chassis {
    explicit Kart(const Layout &layout) : Chassis(layout) {}
    static constexpr Color tubing = 0xbf4119;
    void rails() {
        // Continuous hoop, footwell, belly pan, kingpins and steering links.
        slab(body, trim, twill, {0, .067, 0}, X, Z, Y * .005,
             {{-.218, -.707},
              {.218, -.707},
              {.287, -.277},
              {.27, .337},
              {.184, .49},
              {-.184, .49},
              {-.27, .337},
              {-.287, -.277}});
        for (int s : {-1, 1}) {
            Points path = {{0, .098, -.782},        {.211 * s, .098, -.769}, {.303 * s, .099, -.709},
                           {.383 * s, .099, -.528}, {.378 * s, .099, -.453}, {.31 * s, .096, -.333},
                           {.291 * s, .096, -.224}, {.31 * s, .096, .223},   {.318 * s, .097, .389},
                           {.31 * s, .097, .586},   {.289 * s, .101, .666},  {.247 * s, .106, .699},
                           {0, .106, .705}};
            body.tube(trim, tubing, path, .018, Y, 12);
            bar(body, tubing, {.323 * s, .104, -.544}, {.537 * s, .129, -.526}, .019);
            V axle{.536 * s, .14, -.525};
            bar(body, metal, axle - X * (s * .024), axle + X * (s * .086), .016);
            bar(body, zinc, axle - Y * .038, axle + Y * .038, .019, 8);
            bar(body, graphite, {0, .124, -.39}, {.514 * s, .141, -.493}, .008);
            bar(body, zinc, axle, {.514 * s, .141, -.493}, .011);
            bar(body, metal, {.205 * s, .085, -.601}, {.236 * s, .216, -.701}, .009);
            bar(body, metal, {.236 * s, .216, -.701}, {.149 * s, .216, -.701}, .012);
            for (double z : {-.257, .225}) {
                bar(body, metal, {.283 * s, .092, z}, {.538 * s, .088, z}, .012);
                bar(body, graphite, {.324 * s, .104, z}, {.498 * s, .157, z}, .008);
            }
            bar(body, zinc, {.31 * s, .101, .517}, {.318 * s, .161, .526}, .023);
            bar(body, tubing, {.27 * s, .103, .673}, {.396 * s, .128, .868}, .016);
            bar(body, graphite, {.363 * s, .118, .834}, {.416 * s, .219, .862}, .011);
            bar(body, zinc, {.19 * s, .082, -.333}, {.085 * s, .335, -.341}, .009);
            bar(body, graphite, {.211 * s, .088, .306}, {.178 * s, .343, .237}, .012);
            bar(body, graphite, {.21 * s, .094, .544}, {.144 * s, .507, .297}, .009);
        }
        for (double z : {-.563, -.282, .302, .607})
            bar(body, tubing, {-.306, .096, z}, {.306, .096, z}, .018);
        bar(body, zinc, {-.569, .14, .525}, {.569, .14, .525}, .023, 18);
        for (double x : {-.424, -.319, .316, .421}) {
            bar(body, graphite, {x - .016, .14, .525}, {x + .016, .14, .525}, .041, 18);
            bar(body, zinc, {x - .01, .14, .525}, {x + .01, .14, .525}, .044, 18);
        }
        // Steering column, translucent-looking moulded fuel tank and cap.
        bar(body, metal, {0, .111, -.411}, {0, .444, -.25}, .014, 14);
        oval(body, 0xe5dabe, {0, .19, -.224}, .107, .107, .147, 20, 12, trim, 3.5);
        bar(body, black, {0, .282, -.181}, {0, .315, -.181}, .042, 16);
        bar(body, orange, {0, .314, -.181}, {0, .32, -.181}, .038, 16);
        // Moulded bucket with an open lip around the driver's back.
        auto seat = [](double u, double v) {
            double t = mix(-1.95, 1.95, u);
            double rise = std::pow(std::cos(t * .76), 2);
            return V{std::sin(t) * mix(.208, .229, v), mix(.089, .262 + .255 * rise, v),
                     std::cos(t) * mix(.277, .179, v) + mix(.036, .138, v) + .018 * v * v};
        };
        net(body, trim, carbon, 36, 12, seat, [&](double u, double) {
            double t = mix(-1.95, 1.95, u);
            return X * std::sin(t) + Z * std::cos(t);
        });
        body.line(trim, 0x516076, .006, Y, 40, [&](double u) { return seat(u, 1); }, 8);
        body.patch(trim, d.stripe, 20, 2, Z, [&](double u, double v) {
            return seat(mix(.263, .737, u), mix(.92, .995, v)) + Z * .0025;
        });
        for (int s : {-1, 1}) {
            V a = seat(.5 + s * .081, .81), b = seat(.5 + s * .187, .24);
            body.line(
                trim, 0x3b4757, .009, Y, 13,
                [&](double u) { return seat(.5 + s * mix(.081, .187, u), mix(.81, .24, u)) + Z * .003; },
                6);
            for (V p : {a, b})
                bar(body, zinc, p, p + Z * .012, .012, 8);
        }
        oval(body, black, {0, .118, .097}, .212, .046, .229, 20, 9, trim, 2.8);
        // Twin-skin root bands and asymmetric brake disc mounted on the left.
        bar(body, metal, {-.229, .14, .525}, {-.215, .14, .525}, .092, 36);
        bar(body, graphite, {-.236, .14, .525}, {-.211, .14, .525}, .05, 18);
        for (int j = 0; j < 12; j++) {
            double a = j * pi / 6;
            V p = {-.221, .14 + .072 * std::cos(a), .525 + .072 * std::sin(a)};
            bar(body, black, p - X * .009, p + X * .009, .006, 6);
        }
        oval(body, 0xaf3030, {-.223, .196, .476}, .045, .037, .04, 14, 8, trim, 3.2);
        body.line(trim, carbon, .004, X, 12, [&](double u) {
            return bez({-.222, .206, .472}, {-.237, .389, .403}, {-.269, .136, -.123}, {-.214, .121, -.577},
                       u);
        });
    }
    void panels() {
        // One swept bumper. Its top edge recedes and rises towards the open
        // wheels, and the front edge reaches the full regulatory envelope.
        auto front = [](double u, double v, double lift = 0.) {
            double x = 2 * u - 1, t = std::abs(x), a = 2 * pi * v;
            XY k = profile(a, 3.9);
            double shrink = 1 - .54 * smooth((t - .91) / .09);
            return V{.593 * x, .16 + .019 * t * t + k.y * (.088 * shrink + lift),
                     -.8522354 + .082 * t * t + .019 * std::pow(t, 6.) + k.x * (.11 * shrink + lift) +
                         .012 * k.y * t * t};
        };
        net(
            body, paint, white, 40, 72, [&](double u, double v) { return front(v, u); },
            [](double u, double) { return Y * std::sin(u * 2 * pi) + Z * std::cos(u * 2 * pi); }, true);
        for (int s : {-1, 1}) {
            double edge = s > 0 ? 1 : 0;
            disc(body, trim, d.key, 40, {s * .593, .179, -.7512354}, X * s,
                 [&](double u) { return front(edge, u); });
            auto decal = [&](Mesh &m, Color c, double a, double b, double low, double high) {
                net(
                    m, trim, c, 32, 6,
                    [&](double u, double v) {
                        double t = mix(a, b, u) + .032 * v;
                        return front(.5 + s * t * .5, mix(low, high, v) - .021 * std::sin(u * pi), .003);
                    },
                    [](double, double) { return -Z; });
            };
            decal(body, d.key, .045, .885, .534, .65);
            decal(body, cream, .062, .907, .519, .534);
            decal(film, d.stripe, .282, .566, .346, .485);
            decal(film, cream, .60, .668, .357, .488);
            decal(film, d.key, .68, .877, .361, .491);
            V p{.478 * s, .186, -.884};
            oval(body, graphite, p, .052, .023, .018, 14, 8, trim, 3.);
            oval(body, white, p - Z * .011, .039, .009, .011, 12, 7, head, 3.);
            bar(body, metal, {.301 * s, .101, -.71}, {.368 * s, .133, -.805}, .012);
        }
        // Upturned nose carried by the steering braces, with an inset
        // competition-number field and two luminous edge pips.
        Loft bib{{{-.864, 0, .229, .175, .045},
                  {-.775, 0, .274, .164, .057},
                  {-.69, 0, .324, .126, .054},
                  {-.532, 0, .426, .123, .048},
                  {-.435, 0, .468, .119, .036},
                  {-.413, 0, .47, .107, .023}},
                 3.8};
        bib.shell(body, paint, white, 36, 5);
        auto plate = [&](double u, double v, double lift) {
            return bib.point(mix(-.698, -.461, v), mix(.862, 2.28, u), lift);
        };
        body.patch(trim, cream, 14, 14, Y - Z, [&](double u, double v) { return plate(u, v, .004); });
        number(body, 13, d.key, Y - Z,
               [&](double u, double v) { return plate(.07 + .86 * u, .12 + .76 * v, .007); });
        for (int s : {-1, 1}) {
            bib.stripe(body, d.key, s, -.851, -.419, .66, .472, .408, .394, 22);
            bib.stripe(film, d.stripe, s, -.835, -.426, 1.034, .962, .174, .08, 28, .004);
            bar(body, metal, {.074 * s, .325, -.366}, {.095 * s, .407, -.495}, .008);
            Loft podForm{{{-.335, .472 * s, .147, .066, .057},
                          {-.288, .498 * s, .163, .109, .095},
                          {-.139, .508 * s, .157, .116, .091},
                          {.123, .502 * s, .153, .122, .093},
                          {.255, .498 * s, .16, .119, .10},
                          {.335, .484 * s, .168, .074, .072}},
                         4.35};
            podForm.shell(body, paint, white, 36, 5);
            podForm.stripe(body, d.key, s, -.33, .327, -.42, -.15, .625, .714, 32);
            podForm.stripe(body, cream, s, -.325, .31, -.064, .257, .085, .098, 30);
            podForm.stripe(film, d.stripe, s, -.31, .31, .748, 1.046, .161, .577, 36, .0036);
            podForm.stripe(film, d.key, s, -.312, .312, 1.047, 1.58, .241, .162, 38, .0038);
            auto mark = [&](double u, double v, double lift) {
                double z = s * mix(.124, -.124, u), ang = mix(-.544, .56, v);
                return podForm.point(z, s > 0 ? ang : pi - ang, lift);
            };
            body.patch(trim, cream, 14, 7, X * s, [&](double u, double v) { return mark(u, v, .006); });
            number(body, 13, d.key, X * s,
                   [&](double u, double v) { return mark(.29 + .45 * u, .065 + .85 * v, .009); });
            for (int j = 0; j < 3; j++) {
                double z = .158 + j * .042;
                body.line(
                    trim, black, .008, X, 5,
                    [&](double u) {
                        double a = mix(.18, .715, u);
                        return podForm.point(z + .026 * u, s > 0 ? a : pi - a, .002);
                    },
                    6);
            }
            podForm.shell(shadow, trim, white, 8, 1);
        }
        // Two full-width, rounded impact rails with colour-coded sections.
        for (double y : {.104, .232}) {
            auto rear = [&](double u, double v, double lift = 0.) {
                XY k = profile(u * 2 * pi, 3.4);
                double x = 2 * v - 1;
                return V{.635 * x, y + k.y * (.043 + lift),
                         .908 - .07 * std::pow(x, 4.) + k.x * (.047 + lift)};
            };
            net(
                body, trim, carbon, 16, 34, [&](double u, double v) { return rear(u, v); },
                [](double u, double) { return Y * std::sin(u * 2 * pi) + Z * std::cos(u * 2 * pi); }, true);
            for (int s : {-1, 1}) {
                disc(body, trim, carbon, 16, {.635 * s, y, .838}, X * s,
                     [&](double u) { return rear(u, s > 0 ? 1. : 0.); });
                body.patch(paint, white, 10, 12, Z, [&](double u, double v) {
                    return rear(mix(-.186, .195, u), .5 + s * mix(.124, .464, v), .0016);
                });
            }
        }
        for (int s : {-1, 1})
            for (double x : {.178, .421, .613}) {
                V p{x * s, .163, .909 - .059 * std::pow(x / .612, 4.)};
                oval(body, carbon, p, .031, .107, .046, 14, 9, trim, 3.8);
            }
        for (int s : {-1, 1}) {
            V p{.477 * s, .23, .927};
            oval(body, black, p, .09, .032, .021, 16, 8, trim, 3.);
            oval(body, white, p + Z * .013, .073, .015, .01, 16, 8, stop, 3.);
            oval(body, d.key, {s * .322, .171, .904}, .063, .074, .042, 14, 8, trim, 3.);
        }
        box(body, graphite, {0, .174, .93}, .314, .196, .061);
        box(body, cream, {0, .174, .96}, .286, .168, .006);
        number(body, 13, d.key, Z,
               [&](double u, double v) { return V{(u - .5) * .151, .107 + .135 * v, .965}; });
        box(shadow, carbon, {0, .166, -.846}, 1.04, .143, .15);
        box(shadow, carbon, {0, .166, .89}, 1.12, .177, .083);
        bib.shell(shadow, trim, white, 8, 1);
    }
    void engine() {
        // Driven right rear sprocket, chain and clutch. Fixed to Body so the
        // suspension-free axle and radiator do not orbit the wheel pivots.
        V drive{.393, .181, .268}, sprocket{.393, .14, .525};
        for (V p : {drive, sprocket}) {
            double radius = p.z > .4 ? .085 : .041;
            bar(body, bronze, p - X * .009, p + X * .009, radius, 32);
            bar(body, graphite, p - X * .013, p + X * .013, radius * .71, 24);
            for (int j = 0; j < 8; j++) {
                double a = j * pi / 4;
                V pin = p + (Y * std::cos(a) + Z * std::sin(a)) * (radius * .47);
                bar(body, zinc, pin - X * .014, pin + X * .014, .005, 6);
            }
        }
        for (int s : {-1, 1}) {
            V a = drive + Y * (s * .041), b = sprocket + Y * (s * .085);
            bar(body, metal, a, b, .006, 8);
            for (int j = 0; j < 13; j++) {
                V p = blend(a, b, (j + .45) / 13.);
                bar(body, graphite, p - X * .01, p + X * .01, .006, 6);
            }
        }
        V block{.342, .224, .243};
        oval(body, 0x828c94, block, .099, .121, .119, 22, 11, trim, 3.4);
        V top = block + V{.016, .112, .033};
        bar(body, metal, top - Y * .064, top + Y * .101, .058, 24);
        for (int j = 0; j < 8; j++) {
            V p = top + Y * (.017 * j - .049);
            bar(body, j == 7 ? orange : zinc, p, p + Y * .007, .075 - j * .001, 24);
        }
        bar(body, cream, top + Y * .071, top + Y * .114, .014, 12);
        body.line(
            trim, carbon, .008, X, 18,
            [&](double u) {
                return bez(top + Y * .106, top + Y * .21, block - Z * .146 + Y * .213, block - Z * .086, u);
            },
            8);
        // Carburettor, intake trumpet and ribbed airbox.
        bar(body, zinc, {.364, .29, .06}, {.363, .31, .239}, .029, 16);
        oval(body, carbon, {.379, .25, .062}, .081, .092, .112, 20, 10, trim, 3.);
        for (int j = 0; j < 4; j++)
            bar(body, twill, {.379, .251, .014 + j * .022}, {.379, .251, .02 + j * .022}, .094, 18);
        for (int s : {-1, 1}) {
            V p{.379 + s * .032, .311, .014};
            bar(body, black, p, p + Y * .074, .025, 16);
            bar(body, graphite, p + Y * .07, p + Y * .08, .029, 16);
            bar(body, black, p + Y * .078, p + Y * .081, .022, 16);
        }
        // The pipe runs behind the seat into a tapered expansion chamber.
        body.line(
            trim, 0x956750, .029, X, 20,
            [&](double u) {
                return bez(top + Z * .041, top + Z * .18, {.36, .268, .62}, {.306, .29, .69}, u);
            },
            12);
        auto along = [&](double t) { return V{mix(.32, -.369, t), .287 + .023 * t, .688 + .061 * t}; };
        struct Chamber {
            double a, b, r0, r1;
            Color color;
        };
        for (auto q : std::vector<Chamber>{{0, .08, .029, .043, 0x725852},
                                           {.08, .18, .043, .064, 0x9d8175},
                                           {.18, .23, .064, .073, 0x8f8080},
                                           {.23, .54, .073, .073, 0x80838c},
                                           {.54, .73, .073, .048, 0x918383},
                                           {.73, .83, .048, .032, 0x8f735d},
                                           {.83, 1, .032, .024, 0x746056}}) {
            body.ring(trim, q.color, along(q.a), along(q.b), Y, Z, q.r0, q.r1, 28);
            body.ring(trim, 0x595664, along(q.a), along(q.a + .005), Y, Z, q.r0 + .002, q.r0 + .002, 28);
        }
        for (double u : {.22, .287, .49, .556}) {
            V a = along(u);
            bar(body, graphite, a, along(u + .014), .075, 24);
        }
        for (double u : {.27, .56})
            bar(body, metal, along(u), along(u) - Y * .178 - Z * .07, .011);
        for (double u : {.295, .496}) {
            V clip = along(u) + (Y + Z) * .051;
            box(body, graphite, clip, .025, .016, .011);
            bar(body, zinc, clip - Y * .002, clip + Y * .013, .005, 6);
        }
        for (int j = 0; j < 6; j++) {
            V patch = along(.332 + .025 * j) + Y * .029 + Z * .066;
            body.box(trim, j == 0 ? orange : graphite, patch, X * .004, (Y - Z * .419) * .015, Z * .002);
        }
        V tip = along(1);
        body.ring(trim, metal, tip, tip + Z * .07, X, Y, .024, .026, 16);
        body.ring(trim, zinc, tip + Z * .07, tip + Z * .07, X, Y, .026, .02, 16);
        body.ring(trim, black, tip + Z * .068, tip + Z * .068, X, Y, 0, .02, 16);
        // Side radiator with a fin stack, two welded tanks and coolant hoses.
        V rad{-.356, .304, .184}, up = (Y + Z * .22).unit(), right = (X + Z * .25).unit(),
                                  normal = right.cross(up).unit();
        body.box(trim, graphite, rad, right * .111, up * .163, normal * .022);
        for (int k = 0; k < 19; k++) {
            V p = rad + up * ((k - 9) * .0167);
            body.box(trim, metal, p, right * .111, up * .0021, normal * .024);
        }
        for (int s : {-1, 1}) {
            V p = rad + up * (s * .161);
            bar(body, zinc, p - right * .118, p + right * .118, .018, 14);
            bar(body, metal, rad + right * (s * .114) - up * .161, rad + right * (s * .114) + up * .161,
                .009, 10);
            bar(body, graphite, rad + right * (s * .085), {-.312, .097, .301}, .009);
            auto hose = [&](double u) {
                return bez(p + right * .069, {-.25, .426 + s * .035, .447}, {.112, .379 + s * .02, .452},
                           top + Y * (s * .042), u);
            };
            body.line(trim, s > 0 ? 0x235985 : carbon, .011, Y, 24, hose, 8);
        }
        bar(body, metal, rad + up * .151, rad + up * .2, .021, 14);
        bar(body, carbon, rad + up * .196, rad + up * .213, .026, 12);
        oval(shadow, black, block, .103, .168, .128, 10, 6);
        shadow.box(trim, black, rad, right * .088, up * .155, normal * .027);
        bar(shadow, black, along(.12), along(.79), .052, 8);
    }
    void build() {
        rails();
        panels();
        engine();
        Driver(*this).build();
        box(shadow, black, {0, .106, 0}, .56, .067, 1.31);
        oval(shadow, black, {0, .363, .146}, .201, .262, .134, 12, 7);
        oval(shadow, black, {0, .773, .139}, .142, .15, .159, 12, 7);
        for (int s : {-1, 1}) {
            bar(shadow, black, {.175 * s, .325, -.204}, {.204 * s, .153, -.548}, .057, 8);
            bar(shadow, black, {.191 * s, .538, .153}, {.184 * s, .425, -.238}, .061, 8);
        }
    }
};
} // namespace touge::openwheel
