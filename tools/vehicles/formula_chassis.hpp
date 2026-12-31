#pragma once
#include "formula_wings.hpp"
#include "race_driver.hpp"

namespace touge::openwheel {
struct SingleSeater : Chassis {
    const bool gp;
    const double h, ax;
    explicit SingleSeater(const Layout &layout) : Chassis(layout), gp(d.gp()), h(d.half), ax(d.axle) {}
    Loft noseForm() const {
        // The compact chassis climbs into a high, rounded leg tunnel.
        // Grand Prix has a much broader spoon nose and teardrop cowl.
        return Loft{{{-h + (gp ? .042 : .082), 0, gp ? .138 : .248, gp ? .077 : .049, gp ? .033 : .044},
                     {-h + .163, 0, gp ? .163 : .255, gp ? .115 : .077, gp ? .055 : .071},
                     {-h + .331, 0, gp ? .198 : .282, gp ? .127 : .09, gp ? .08 : .083},
                     {-ax - .243, 0, gp ? .267 : .344, gp ? .143 : .11, gp ? .101 : .104},
                     {-ax, 0, gp ? .343 : .408, gp ? .159 : .148, gp ? .127 : .123},
                     {-ax + .39, 0, gp ? .404 : .434, gp ? .178 : .177, gp ? .15 : .139},
                     {-.854, 0, .437, gp ? .239 : .21, .184},
                     {-.678, 0, .444, gp ? .275 : .26, .207},
                     {-.537, 0, .422, .276, .206},
                     {-.517, 0, .413, .267, .184}},
                    gp ? 3.85 : 2.76};
    }
    void monocoque() {
        auto nose = noseForm();
        nose.shell(body, paint, white, 32, 3);
        nose.shell(shadow, trim, black, 8, 1);
        for (int s : {-1, 1}) {
            nose.stripe(body, d.key, s, -h + .075, -.61, .032, .29, .416, .863, 48);
            nose.stripe(body, d.stripe, s, -h + .105, -.625, .306, .768, .091, .127, 48);
            nose.stripe(film, cream, s, -h + (gp ? .956 : .786), -.704, 1.12, 1.255, .181, .081, 39);
            nose.stripe(film, d.stripe, s, -h + (gp ? .897 : .723), -.832, .837, 1.14, .145, .091, 42);
            // Side-facing timing sensors, unbranded and flush with the nose.
            V base = nose.point(-h + .448, s > 0 ? .183 : pi - .183);
            oval(body, carbon, base + X * (s * .011), .025, .021, .068, 16, 7, trim, 2.7);
            oval(body, white, base + V{s * .019, .001, -.054}, .014, .008, .017, 12, 7, head, 2.65);
        }
        auto badge = [&](double u, double v, double lift) {
            return nose.point(-h + (gp ? .578 : .395) + v * .326, mix(.93, pi - .93, u), lift);
        };
        body.patch(trim, cream, 15, 12, Y, [&](double u, double v) { return badge(u, v, .004); });
        number(body, d.number, d.key, Y,
               [&](double u, double v) { return badge(.063 + .874 * u, .122 + .742 * v, .007); });
        Loft keel{{{-ax - .063, 0, gp ? .281 : .336, .109, .058},
                   {-ax + .168, 0, .283, .155, .122},
                   {-.885, 0, .255, .207, .163},
                   {-.562, 0, .249, .29, .188},
                   {-.173, 0, .249, .316, .191},
                   {.35, 0, .246, .321, .185},
                   {.885, 0, .226, .262, .155},
                   {ax - .233, 0, .208, .154, .137},
                   {ax + .305, 0, .201, .119, .095}},
                  3.67};
        keel.shell(body, trim, carbon, 22, 2);
        keel.shell(shadow, trim, black, 8, 1);
        for (int s : {-1, 1}) {
            // Each shoulder is built around the pilot. The centre of the tub
            // stays open right through to the bucket, including the steerer.
            Loft coaming{{{-.739, .176 * s, .425, .086, .141},
                          {-.585, .209 * s, .459, .101, .186},
                          {-.368, .251 * s, .469, .081, .18},
                          {-.135, .263 * s, .481, .084, .203},
                          {.039, .251 * s, .519, .092, .254},
                          {.217, .227 * s, .515, .108, .266},
                          {.428, .176 * s, .492, .125, .198},
                          {.67, .15 * s, .475, .097, .133}},
                         3.23};
            coaming.shell(body, paint, white, 24, 3);
            coaming.stripe(body, d.key, s, -.611, .424, .254, .78, .468, .366, 32);
            coaming.stripe(film, d.stripe, s, -.548, .415, .584, 1.044, .093, .104, 32, .004);
            auto cushion = [&](double u) {
                auto r = coaming.at(mix(-.593, .284, u));
                return V{r.x - s * r.rx * .57, r.y + r.ry - .011, r.z};
            };
            body.line(trim, black, .032, X, 26, cushion, 10);
            body.line(trim, 0x5c6269, .003, X, 26, [&](double u) { return cushion(u) + Y * .032; }, 6);
            coaming.shell(shadow, trim, black, 8, 1);
            // A short, aero-section mirror, braced to the chassis rather
            // than hovering above a surface when the sidepod falls away.
            V mount{.265 * s, .547, -.435}, mirror{(gp ? .59 : .514) * s, gp ? .728 : .708, -.482};
            V lower = mirror - Y * .024;
            V stay{.404 * s, .601, -.521};
            bar(body, d.key, mount, stay, .015, 12);
            bar(body, d.key, stay, lower, .014, 12);
            bar(body, twill, {.297 * s, .467, -.361}, lower - X * (s * .046), .008, 10);
            oval(body, white, mirror, .102, .041, .054, 18, 9, paint, 3.1);
            oval(body, black, mirror + Z * .044, .091, .033, .016, 16, 8, trim, 3.);
            oval(body, zinc, mirror + Z * .057, .085, .027, .007, 16, 7, trim, 3.);
            body.line(
                trim, d.stripe, .005, Z, 13,
                [&](double u) {
                    return mirror + V{mix(-.088, .088, u), .022, -.041 + .019 * sq(2 * u - 1)};
                },
                6);
        }
        // Padded headrest and upper bucket. Dashboard follows the bulkhead.
        oval(body, carbon, {0, .582, .187}, .24, .252, .065, 22, 12, trim, 3.);
        oval(body, black, {0, .76, .16}, .174, .117, .063, 20, 9, trim, 3.2);
        oval(body, black, {0, .497, -.512}, .221, .125, .047, 18, 8, trim, 3.3);
        oval(body, twill, {0, .54, -.595}, .245, .12, .093, 18, 9, trim, 3.);
        Driver(*this).build();
        protection();
        oval(shadow, black, {0, d.eye, -.012}, .149, .14, .151, 10, 6);
    }
    void protection() {
        // The central post finishes behind the specified driving camera.
        // Arced branches pass just over the visor and fall to the headrest.
        double top = d.eye + .065;
        V forward{0, top, -.595}, foot{0, .623, -.566};
        for (int s : {-1, 1}) {
            V root{.247 * s, .738, .11};
            auto rail = [&](double u) {
                return bez(forward, {.261 * s, top + .043, -.575}, {.315 * s, top + .075, -.132}, root, u);
            };
            body.line(trim, gp ? 0x423266 : carbon, .027, Y, 28, rail, 12);
            body.line(
                trim, gp ? d.stripe : 0x6f8991, .004, Y, 28, [&](double u) { return rail(u) + Y * .025; },
                6);
            oval(body, d.key, root, .054, .047, .063, 16, 8, trim, 3.);
            for (int k : {-1, 1}) {
                V p = root + Z * (.043 * k);
                bar(body, zinc, p + Y * .037, p + Y * .048, .008, 8);
            }
            bar(shadow, carbon, rail(.267), rail(.875), .023, 6);
        }
        body.line(
            trim, carbon, .021, X, 12, [&](double u) { return quad(foot, {0, .781, -.627}, forward, u); },
            12);
        oval(body, carbon, forward, .041, .028, .038);
        oval(body, d.key, foot, .056, .057, .087, 16, 8, trim, 2.7);
        bar(shadow, black, foot, forward, .02, 6);
    }
    void induction() {
        // A broad airbox tapers down to the gearbox. The upper intake has
        // a recessed dark throat, an aluminium inner lip and a coloured rim.
        Loft cowl{{{.202, 0, .756, gp ? .157 : .14, .246},
                   {.264, 0, .798, gp ? .203 : .183, gp ? .323 : .337},
                   {.367, 0, .787, gp ? .231 : .207, gp ? .345 : .351},
                   {.569, 0, .743, gp ? .255 : .215, gp ? .294 : .319},
                   {.827, 0, .681, gp ? .228 : .198, gp ? .232 : .245},
                   {ax - .367, 0, .56, gp ? .182 : .167, gp ? .189 : .175},
                   {ax, 0, .465, .134, .14},
                   {ax + .245, 0, .413, .115, .121},
                   {ax + .37, 0, .397, .1, .089}},
                  2.54};
        cowl.shell(body, paint, white, 28, 4);
        cowl.shell(shadow, trim, black, 8, 1);
        for (int s : {-1, 1}) {
            cowl.stripe(body, d.key, s, .21, ax + .308, .625, .076, .613, .53, 48);
            cowl.stripe(body, d.stripe, s, .229, ax + .287, 1.015, .446, .103, .092, 48);
            cowl.stripe(film, cream, s, .469, ax - .067, -.149, -.311, .106, .113, 40);
            if (gp) {
                // Shark fin is a distinct vertical blade bridging the
                // narrowed spine to the exhaust deck.
                body.patch(trim, d.stripe, 8, 1, X * s, [&](double u, double v) {
                    return V{.012 * s, 1.079 - .303 * u + .023 * v, .508 + u * 1.043};
                });
            }
        }
        if (gp) {
            slab(body, paint, white, {}, Z, Y, X * .01,
                 {{.392, .987},
                  {.453, 1.126},
                  {.539, 1.123},
                  {1.573, .804},
                  {1.58, .556},
                  {1.26, .608},
                  {.642, .821}});
            V top{0, 1.165, .248};
            bar(body, carbon, top - Y * .083, top, .024, 12);
            oval(body, carbon, top, .158, .026, .044, 20, 9, trim, 3.5);
            oval(body, d.stripe, top + Y * .011, .149, .017, .041, 20, 8, trim, 3.5);
            for (int s : {-1, 1}) {
                V p = top + V{.109 * s, .002, -.035};
                bar(body, metal, p, p - Z * .013, .014, 14);
                bar(body, black, p - Z * .01, p - Z * .015, .009, 14);
            }
        }
        double y = gp ? .993 : 1.012, w = gp ? .164 : .133;
        auto intake = [&](double u, double r, double z) {
            XY p = profile(2 * pi * u, gp ? 3.25 : 2.48);
            return V{w * p.x * r * (1 + (gp ? .04 : -.237) * p.y), y + .115 * p.y * r, z + .013 * p.y};
        };
        auto strip = [&](const char *mat, Color c, double r0, double r1, double z0, double z1) {
            net(
                body, mat, c, 32, 3,
                [&](double u, double v) { return intake(u, mix(r0, r1, v), mix(z0, z1, v)); },
                [&](double u, double) {
                    return std::abs(z1 - z0) < .007 ? -Z
                                                    : V{std::cos(2 * pi * u), std::sin(2 * pi * u), 0.};
                },
                true);
        };
        strip(paint, white, 1., .926, .274, .168);
        strip(trim, d.stripe, .926, .802, .168, .163);
        strip(trim, twill, .802, .77, .163, .179);
        disc(body, trim, black, 32, {0, y, .179}, -Z, [&](double t) { return intake(t, .772, .179); });
        if (gp)
            for (int s : {-1, 1}) {
                V p{.055 * s, y, .164};
                bar(body, metal, p - Y * .085, p + Y * .085, .006, 8);
            }
        // Gearbox and cooling body, visible in the cutaway below the cowl.
        Loft gearbox{{{.277, 0, .401, .287, .22},
                      {.678, 0, .392, .29, .213},
                      {ax - .424, 0, .322, .191, .183},
                      {ax + .163, 0, .316, .152, .16},
                      {h - .27, 0, .31, .114, .108}},
                     3.15};
        gearbox.shell(body, trim, twill, 22, 3);
        gearbox.shell(shadow, trim, carbon, 8, 1);
    }
    void pods() {
        for (int s : {-1, 1}) {
            double start = gp ? -.719 : -.596;
            Loft podShape{
                {{start, (gp ? .506 : .475) * s, gp ? .484 : .405, gp ? .175 : .154, gp ? .091 : .139},
                 {start + .049, (gp ? .521 : .494) * s, gp ? .475 : .388, gp ? .219 : .19,
                  gp ? .134 : .192},
                 {-.386, (gp ? .533 : .494) * s, gp ? .453 : .38, gp ? .247 : .218, gp ? .172 : .216},
                 {-.008, (gp ? .53 : .5) * s, gp ? .416 : .357, gp ? .256 : .219, gp ? .195 : .209},
                 {.326, (gp ? .487 : .46) * s, gp ? .358 : .318, gp ? .25 : .202, gp ? .177 : .19},
                 {.677, (gp ? .408 : .384) * s, gp ? .279 : .27, gp ? .206 : .185, gp ? .136 : .154},
                 {ax - .431, .285 * s, .219, .131, .104},
                 {ax - .239, .186 * s, .216, .087, .093}},
                gp ? 3.25 : 3.85};
            podShape.shell(body, paint, white, 32, 4);
            podShape.shell(shadow, trim, black, 8, 1);
            podShape.stripe(body, d.key, s, start + .034, ax - .292, -.418, -.058, .559, .497, 54);
            podShape.stripe(body, d.stripe, s, start + .046, ax - .303, -.081, .304, .087, .134, 54);
            podShape.stripe(film, cream, s, start + .084, ax - .509, .224, .551, .126, .067, 54, .0046);
            podShape.stripe(film, d.stripe, s, start + .084, ax - .509, .439, .984, .116, .447, 54, .0041);
            // Dark kick below the pods leaves a pronounced tunnel on GP.
            Loft under{{{start + .119, .412 * s, .231, .112, .084},
                        {-.172, (gp ? .437 : .462) * s, .205, gp ? .132 : .191, .137},
                        {.337, .407 * s, .194, gp ? .142 : .198, .126},
                        {.787, .313 * s, .169, .141, .108},
                        {ax - .317, .217 * s, .168, .104, .107}},
                       3.4};
            under.shell(body, trim, carbon, 16, 2);
            // Brake and radiator intake lip seats against the pod's leading
            // shoulder, with a recessed mesh behind its rolled opening.
            auto front = podShape.stations.front();
            auto opening = [&](double u, double q, double z) {
                XY p = profile(u * 2 * pi, gp ? 3.48 : 3.76);
                return V{front.x + front.rx * q * p.x, front.y + front.ry * q * p.y,
                         start + z + (gp ? .018 : .011) * p.x * s - .013 * p.y};
            };
            auto ring = [&](Color c, double q0, double q1, double z0, double z1) {
                net(
                    body, trim, c, 28, 3,
                    [&](double u, double v) { return opening(u, mix(q0, q1, v), mix(z0, z1, v)); },
                    [&](double u, double) { return V{std::cos(2 * pi * u), std::sin(2 * pi * u), -1.}; },
                    true);
            };
            ring(d.key, 1.08, 1., .031, -.063);
            ring(d.stripe, 1., .928, -.063, -.066);
            ring(carbon, .928, .852, -.066, -.034);
            disc(body, trim, black, 28, {front.x, front.y, start - .034}, -Z,
                 [&](double t) { return opening(t, .854, -.034); });
            for (int j = -3; j <= 3; j++) {
                V p{front.x, front.y + front.ry * j * .197, start - .046 - .013 * j * .197};
                V v{front.rx * .954, 0, s * (gp ? .018 : .011)};
                bar(body, 0x2c353b, p - v, p + v, .003, 6);
            }
            bar(body, graphite, {front.x, front.y - front.ry * .93, start - .034},
                {front.x, front.y + front.ry * .93, start - .058}, .006, 8);
            if (gp) {
                // Edge floor stays and the stepped louvre cascade create
                // entirely different highlights from the flat junior pod.
                for (int j = 0; j < 8; j++) {
                    double z = -.18 + .077 * j;
                    auto vent = [&](double u, double v) {
                        double a = mix(1.066, 1.712, u);
                        return podShape.point(z - .091 * u + .033 * v, s > 0 ? a : pi - a,
                                              .0015 + v * .007);
                    };
                    body.patch(trim, black, 7, 1, Y, vent);
                    body.line(trim, 0x796795, .004, Z, 7, [&](double u) { return vent(u, 1.); }, 5);
                }
                bar(body, metal, {.751 * s, .076, .801}, {.345 * s, .385, .541}, .008, 8);
            } else {
                for (int j = 0; j < 4; j++) {
                    body.patch(trim, d.key, 7, 2, X * s, [&](double u, double v) {
                        double a = mix(.218, .81, u);
                        return podShape.point(.187 + .084 * j - .051 * u + .042 * v, s > 0 ? a : pi - a,
                                              .005);
                    });
                }
            }
        }
    }
    void groundEffects() {
        // Thin plank with broad forward tunnels, narrowing to clear the
        // rotating rears. Outboard edges drop to a separate rub strip.
        for (int s : {-1, 1}) {
            const double width = gp ? .824 : .729;
            const double start = gp ? -.94 : -.823;
            auto floor = [&](double u, double v) {
                double z = mix(start, ax + .125, u);
                double edge = width - .15 * (1 - smooth((z - start) / .28)) -
                              (width - .373) * smooth((z - ax + .672) / .349);
                return V{edge * s * v,
                         .07 + (gp ? .114 : .041) * sq(v) * (1 - smooth((z - start) / .4)) +
                             .018 * smooth((v - .876) / .121),
                         z};
            };
            for (int j : {0, 1})
                body.patch(trim, j ? carbon : 0x101622, 32, 5, j ? Y : -Y,
                           [&](double u, double v) { return floor(u, v) - Y * (j ? 0 : .021); });
            for (int j : {0, 1})
                body.patch(trim, twill, 5, 1, j ? Z : -Z,
                           [&](double u, double v) { return floor(j, u) - Y * (v * .021); });
            body.patch(trim, twill, 32, 1, X * s,
                       [&](double u, double v) { return floor(u, 1) - Y * (v * .021); });
            body.line(trim, d.stripe, .006, Y, 28, [&](double u) { return floor(.032 + .647 * u, 1.); }, 6);
            if (gp) {
                for (int j = 0; j < 4; j++) {
                    double f = .59 + .116 * j;
                    body.patch(trim, twill, 14, 2, X * s, [&](double u, double v) {
                        V a = floor(.007 + u * .207, f + .069 * u);
                        return a + Y * (v * (.204 - .115 * u)) - Z * ((1 - u) * .026 * v);
                    });
                }
                for (int j = 0; j < 2; j++)
                    body.line(
                        trim, graphite, .013, Y, 25,
                        [&](double u) {
                            V a = floor(.12 + .486 * u, 1.);
                            return a + X * (s * (.013 + j * .026) * std::sin(pi * u)) +
                                   Y * (.01 * std::sin(2 * pi * u));
                        },
                        7);
            }
            shadow.patch(trim, carbon, 8, 2, Y, floor);
        }
        box(body, 0x664b3a, {0, .057, .174}, .248, .027, 2.39);
        // Expanding rear diffuser. Outer channels curve up below the beam
        // wing, while the centre stays open for the crash cone strobes.
        double maxW = gp ? .512 : .469;
        auto exit = [&](double u, double v) {
            return V{(2 * u - 1) * mix(.367, maxW, v),
                     .064 + (gp ? .179 : .146) * sq(v) * (.722 + .278 * std::abs(2 * u - 1)),
                     mix(ax - .143, h - .087, v)};
        };
        for (int s : {-1, 1})
            body.patch(trim, carbon, 12, 10, Y * s,
                       [&](double u, double v) { return exit(u, v) + Y * (.008 * s); });
        for (int k = -4; k <= 4; k++) {
            double f = .5 + k * .125;
            body.patch(trim, twill, 8, 2, X * (k > 0 ? 1 : -1), [&](double u, double v) {
                V a = exit(f, .245 + .755 * u);
                return a + Y * ((.052 - a.y) * (1. - v) + .015 * v);
            });
        }
        body.line(trim, 0x58616b, .005, Z, 22, [&](double u) { return exit(u, 1); }, 6);
        shadow.patch(trim, black, 8, 4, Y, exit);
    }
    void suspension() {
        const Loft nose = noseForm();
        for (int end : {-1, 1})
            for (int s : {-1, 1}) {
                auto hardpoint = [&](double z, double angle) {
                    return nose.point(z, s > 0 ? angle : pi - angle, -.012);
                };
                V center = d.pivot(end, s);
                double inner = std::abs(center.x) - d.breadth(end) * .5;
                V hub{(inner - .018) * s, d.radius, center.z};
                bar(body, graphite, hub - X * (s * .022), center, .047, 12);
                bar(body, metal, hub - X * (s * .027), hub + X * (s * .04), .08, 16);
                bar(body, carbon, hub - Y * .113, hub + Y * .111, .034, 12);
                for (int k : {-1, 1}) {
                    V pickup = hub + Y * (.098 * k);
                    // Each forged, flattened arm has a leading and trailing leg.
                    for (int arm : {-1, 1}) {
                        double station = center.z + arm * (end < 0 ? .286 : .267);
                        V pin = end < 0 ? hardpoint(station, k * .477)
                                        : V{.099 * s, d.radius + .021 + k * .068, station};
                        V tip = pickup + Z * (arm * .015);
                        V axis = (tip - pin).unit(), a = Y.cross(axis).unit(), b = axis.cross(a);
                        body.ring(trim, carbon, pin, tip, a * .038, b * .014, 1., .736, 12);
                        bar(body, 0x626a77, blend(pin, tip, .06), blend(pin, tip, .193), .02, 8);
                        oval(body, twill, pin, .046, .03, .053, 12, 6, trim, 2.75);
                    }
                    oval(body, metal, pickup, .041, .025, .028, 12, 6);
                }
                V p = end < 0 ? hardpoint(center.z + .127, .847) : V{.109 * s, .448, center.z + .095},
                  q = hub - Y * .077;
                bar(body, graphite, p, q, .012, 10);
                bar(body, zinc, blend(p, q, .217), blend(p, q, .279), .013, 10);
                if (end < 0) {
                    bar(body, metal, hardpoint(center.z + .126, -.267), hub + Z * .06, .009, 8);
                    if (gp) {
                        // Fixed wheel wake deflector outside the chassis, with
                        // its own twin fastenings to the upper upright.
                        V vane = hub - X * (s * .157);
                        slab(body, trim, carbon, vane, Z, Y, X * .009,
                             {{-.091, -.049},
                              {.057, -.149},
                              {.111, -.102},
                              {.092, .089},
                              {.039, .142},
                              {-.071, .124}});
                        bar(body, metal, hub + Y * .048, vane + Y * .055, .013, 8);
                    }
                } else {
                    bar(body, twill, {0, d.radius, center.z}, hub, .025, 14);
                    for (double k : {.191, .803})
                        bar(body, metal, blend({0, d.radius, center.z}, hub, k),
                            blend({0, d.radius, center.z}, hub, k + .091), .033, 12);
                }
                bar(shadow, carbon, {.13 * s, .32, center.z}, hub, .031, 6);
            }
    }
    void stern() {
        double y = gp ? .515 : .477;
        // Impact structure, exhaust heat shields and the axial rain lamp.
        Loft tail{{{ax + .153, 0, .307, .141, .129},
                   {h - .336, 0, .301, .136, .113},
                   {h - .143, 0, .291, .094, .103},
                   {h - .037, 0, .278, .083, .083}},
                  3.26};
        tail.shell(body, trim, carbon, 16, 2);
        tail.shell(shadow, trim, carbon, 8, 1);
        V outlet{0, y, h - .329};
        V start{0, .419, ax + .173};
        double r = gp ? .079 : .067;
        body.ring(trim, 0x97836d, start, outlet, X, Y, r * .867, r, 32);
        body.ring(trim, metal, outlet - Z * .064, outlet + Z * .013, X, Y, r * 1.044, r * 1.027, 32);
        body.ring(trim, zinc, outlet + Z * .013, outlet + Z * .013, X, Y, r * 1.027, r * .898, 32);
        body.ring(trim, black, outlet + Z * .013, outlet - Z * .034, X, Y, r * .898, r * .891, 32);
        body.ring(trim, black, outlet - Z * .034, outlet - Z * .034, X, Y, 0, r * .891, 32);
        for (int s : {-1, 1}) {
            if (gp) {
                V p = outlet + V{.102 * s, -.047, -.041};
                bar(body, metal, start + X * (s * .092), p, .022, 16);
                body.ring(trim, black, p + Z * .001, p + Z * .001, X, Y, 0, .017, 16);
            }
            V p{.107 * s, .311, h - .249};
            for (int j = 0; j < 3; j++) {
                V mid = p - Z * (.087 * j);
                body.box(trim, graphite, mid, X * .017, Y * .039, Z * .023);
            }
        }
        V light{0, .282, h - .038};
        oval(body, 0x48515d, light, .089, .094, .036, 18, 10, trim, 3.38);
        box(body, black, light + Z * .033, .132, .163, .009);
        for (int j = -2; j <= 2; j++)
            for (int k = -2; k <= 2; k++) {
                V led = light + Z * .037 + Y * (j * .027) + X * (k * .023);
                box(body, white, led, .018, .022, .002, stop);
            }
    }
    void build() {
        monocoque();
        induction();
        pods();
        groundEffects();
        suspension();
        stern();
        Aero aero(*this);
        aero.front();
        aero.rear();
    }
};
} // namespace touge::openwheel
