#pragma once
#include "corners.hpp"

namespace touge {
struct Fascia {
    const Design &d;
    Mesh &m;
    // Paired inset panels. All edges follow the same rounded fascia as
    // the body, including the high return at either end of the bumper.
    void panel(int k, const char *mat, Color col, double x0, double x1, double y0, double y1,
               double height0, double height1, double out, double skew0 = 0, double skew1 = 0) const {
        for (int s : {-1, 1}) {
            m.patch(mat, col, std::max(3, int((x1 - x0) * 22)), 4, Z * k, [&](double u, double v) {
                double x = mix(x0 + skew0 * v, x1 + skew1 * v, u);
                double y = mix(y0 + height0 * v, y1 + height1 * v, u);
                return d.end(k, x * s, y, out);
            });
        }
    }
    void line(int k, const char *mat, Color col, double x0, double x1, double y, double rise, double width,
              double out) const {
        panel(k, mat, col, x0, x1, y, y + rise, width, width, out);
    }
    void plate(double w = .218) const {
        double y = d.numberHeight(), z = d.half() + .039;
        V c = Z * z + Y * (y + .059);
        V dx = X * w, dy = Y * .059;
        m.box(trim, 0x10151c, c - Z * .024, dx + X * .016, dy + Y * .014, Z * .023);
        m.box(trim, 0x414b55, c + Y * .073 - Z * .009, dx + X * .013, Y * .006, Z * .011);
        m.patch(
            trim, white, 2, 2, Z,
            [&](double u, double v) { return c + dx * (2 * u - 1) + dy * (2 * v - 1); }, true);
        for (int s : {-1, 1}) {
            auto p = c + X * (s * w * .733) + Y * .041 + Z * .001;
            m.ring(trim, graphite, p, p, X * .004, Y * .004, 1, 0, 8);
        }
    }
    void roundTail(double x, double y, double radius) const {
        for (int s : {-1, 1}) {
            V p = d.end(1, x * s, y, .044);
            V a = (d.end(1, x * s + .01, y) - d.end(1, x * s - .01, y)).unit() * radius;
            V b = Y * radius;
            m.ring(trim, 0x0c1116, p - Z * .047, p, a, b, 1.068, 1.045, 32);
            m.ring(trim, 0x787b7e, p, p, a, b, 1.046, .997, 32);
            m.ring(trim, 0x570d1e, p, p, a, b, 1., .009, 32);
            m.ring(stop, white, p + Z * .003, p + Z * .003, a, b, .889, .627, 32);
            m.ring(trim, 0x161522, p + Z * .004, p + Z * .004, a, b, .575, 0, 32);
            m.ring(trim, 0x4f5356, p + Z * .006, p + Z * .006, a, b, .398, .291, 24);
        }
    }
    void duct(int k, double x0, double x1, double y, double rise, double h, int ribs) const {
        panel(k, trim, graphite, x0 - .014, x1 + .015, y - .014, y + rise - .014, h + .032, h + .032, .009,
              .043, -.038);
        panel(k, trim, seal, x0, x1, y, y + rise, h, h, .014, .041, -.042);
        for (int r = 1; r <= ribs; r++) {
            double t = double(r) / (ribs + 1);
            line(k, trim, 0x38434e, x0 + .02 + .04 * t, x1 - .022 - .038 * t, y + t * h, rise, .013, .022);
        }
    }
    void exhaust(double x, double y, double radius, double oval, int count) const {
        for (int s : {-1, 1})
            for (int j = 0; j < count; j++) {
                V p = d.end(1, (x + j * radius * 2.5 * oval) * s, y, .026);
                V a = X * (radius * oval), b = Y * radius;
                V q = p + Z * .029;
                m.ring(trim, metal, p - Z * .095, q, a, b, 1, 1);
                m.ring(trim, 0x6d7276, q - Z * .016, q, a, b, 1.066, 1);
                m.ring(trim, 0xb3b4b3, q, q, a, b, 1, .884);
                m.ring(trim, seal, q - Z * .002, q - Z * .002, a, b, .91, 0);
                m.ring(trim, 0x211d1e, q - Z * .001, q - Z * .001, a, b, .666, .581);
            }
    }
    void tail() const {
        // The tracks are run at phone chase distance. Give each body its
        // own legible light signature and keep the reversing lens separate.
        double y = d.tail - .204;
        panel(1, trim, graphite, 0, .925, d.base() + .023, d.base() + .023, .118, .161, .012, 0, -.017);
        line(1, trim, metal, 0, .88, d.base() + .143, .037, .014, .018);
        if (!d.fourDoors() && d.type != Type::Tourer)
            for (int s : {-1, 1})
                for (double x : {.16, .304}) {
                    V p = d.end(1, x * s, d.base() + .055, .041);
                    m.box(trim, graphite, p, X * .011, Y * .061, Z * .075 + Y * .02);
                }
        switch (d.type) {
        case Type::Coupe:
            panel(1, trim, seal, 0, .928, y - .091, y - .09, .184, .199, .015, 0, -.036);
            line(1, trim, 0x353842, 0, .885, y + .082, .016, .009, .023);
            roundTail(.50, y + .003, .078);
            roundTail(.734, y + .009, .086);
            line(1, trim, 0xc2c7ca, .285, .376, y - .023, .003, .018, .023);
            duct(1, .538, .93, .32, .043, .142, 3);
            plate();
            exhaust(.521, .23, .054, 1.46, 1);
            break;
        case Type::Muscle:
            panel(1, trim, seal, 0, .909, y - .083, y - .062, .198, .182, .013, 0, -.015);
            line(1, trim, metal, 0, .89, y + .106, .006, .012, .023);
            for (int j = 0; j < 3; j++) {
                double x = .319 + .178 * j;
                panel(1, trim, 0x431220, x, x + .133, y - .055, y - .054, .136, .136, .02, .036, .036);
                for (int t = 0; t < 2; t++) {
                    double start = x + .009 + t * .09;
                    panel(1, stop, white, start, start + .025, y - .037, y - .037, .107, .107, .031, .034,
                          .034);
                }
            }
            for (int i = 0; i < 3; i++) {
                double x = .319 + i * .178;
                line(1, stop, white, x + .04, x + .141, y + .057, 0, .016, .034);
                line(1, stop, white, x + .012, x + .112, y - .039, 0, .012, .034);
            }
            plate();
            line(1, trim, 0xcd2720, .63, .873, .342, .017, .027, .014);
            exhaust(.554, .229, .049, 1.05, 2);
            break;
        case Type::Sedan:
            panel(1, trim, seal, .302, .933, y - .068, y - .05, .112, .163, .014, .077, -.036);
            panel(1, trim, 0x460e19, .326, .913, y - .051, y - .036, .078, .138, .021, .083, -.03);
            line(1, stop, white, .413, .884, y + .005, .062, .026, .032);
            line(1, stop, white, .594, .897, y - .038, .026, .021, .028);
            panel(1, stop, white, .823, .881, y - .028, y - .019, .083, .092, .029, .014, -.004);
            line(1, trim, 0xd1c8c0, .441, .562, y - .036, .018, .016, .027);
            line(1, trim, metal, 0, .365, y - .071, .015, .015, .015);
            plate();
            line(1, trim, 0xc31a25, .664, .905, .379, .031, .029, .013);
            exhaust(.638, .238, .055, 1.415, 1);
            break;
        case Type::Hyper:
            panel(1, trim, seal, 0, .913, y - .097, y - .079, .188, .183, .013, .0, -.046);
            for (int j = 0; j < 13; j++) {
                double x = .104 + .056 * j;
                panel(1, trim, 0x272c32, x, x + .015, y - .076, y - .073, .093, .093, .021, .027, .027);
            }
            line(1, stop, white, 0, .835, y + .034, .031, .025, .036);
            line(1, stop, white, .652, .829, y - .014, .036, .014, .034);
            plate(.176);
            duct(1, .46, .919, .254, .015, .167, 3);
            exhaust(.339, .352, .063, 1, 1);
            break;
        case Type::Hatch:
            // Separate smoked lamp pockets run out over the rear haunches.
            panel(1, trim, seal, 0, .938, y - .053, y - .094, .09, .166, .014);
            panel(1, trim, 0x4c101d, .296, .936, y - .005, y - .065, .049, .122, .022, .075, -.012);
            panel(1, stop, white, .317, .906, y + .008, y + .031, .017, .024, .034, .045, .002);
            panel(1, stop, white, .612, .891, y - .045, y - .029, .021, .019, .034, -.065, -.01);
            panel(1, stop, white, .868, .902, y - .027, y - .027, .06, .067, .035);
            line(1, trim, 0xa7b9c5, .414, .552, y - .021, .006, .014, .030);
            plate();
            panel(1, trim, graphite, 0, .861, .196, .215, .128, .053, .02, 0, -.05);
            duct(1, .636, .923, .335, .022, .115, 2);
            line(1, trim, 0xbc222b, .675, .902, .468, .019, .019, .023);
            exhaust(.474, .235, .06, 1.22, 1);
            break;
        case Type::Tourer:
            line(1, trim, seal, 0, .916, y - .071, .046, .117, .014);
            line(1, trim, 0x510e18, 0, .897, y - .052, .046, .078, .018);
            for (int i = 0; i < 2; i++)
                line(1, stop, white, .092, .874, y - .038 + i * .038, .044, .015, .026);
            plate();
            line(1, trim, 0xbc2621, .62, .884, .343, .026, .019, .018);
            exhaust(.677, .231, .049, 1.659, 1);
            break;
        }
        // A small, unbranded metal inset and the trunk opening line.
        for (int s : {-1, 1}) {
            V p = d.end(1, s * .035, y + .008, .031);
            m.box(trim, silver, p, X * .031 + Y * (.021 * s), Y * .009, Z * .004);
            if (d.fourDoors()) {
                m.line(trim, seal, .0038, Z, 20, [&](double t) {
                    double x = mix(.611, .689, smooth(t));
                    return d.end(1, s * x, mix(.432, y - .081, t), .007);
                });
            }
        }
    }
    // Bevelled intake, with dark walls, a separate inset throat and
    // inclined slats. Endpoints in each row are fractions of the half-width.
    void intake(double l, double r, double l2, double r2, double y, double hi, double rise, int blades,
                Color rim = graphite) const {
        for (int side : {-1, 1}) {
            const double inset = l == 0 ? 0 : .016;
            auto point = [&](double u, double v, double t) {
                double x = mix(mix(l, l2, v) + inset * t, mix(r, r2, v) - .017 * t, u);
                return d.end(-1, x * side, mix(y + .014 * t, hi - .014 * t, v) + rise * u,
                             .012 + .024 * (1 - t));
            };
            m.patch(trim, seal, 14, 6, -Z, [&](double u, double v) { return point(u, v, 1); });
            for (int k : {0, 1}) {
                m.patch(trim, k == 0 ? rim : 0x38424e, 14, 2, -Z,
                        [&](double u, double v) { return point(u, k, v); });
                if (l > 0 || k == 1)
                    m.patch(trim, rim, 3, 7, -Z, [&](double u, double v) { return point(k, v, u); });
                // Close the return to the painted bumper on the outer edge.
                m.patch(trim, graphite, 14, 1, Y * (k == 0 ? -1 : 1),
                        [&](double u, double v) { return point(u, k, 0) + Z * (.039 * v); });
                if (l > 0 || k == 1)
                    m.patch(trim, graphite, 2, 7, X * side * (k == 0 ? -1 : 1),
                            [&](double u, double v) { return point(k, v, 0) + Z * (.039 * u); });
            }
            for (int i = 1; i <= blades; i++) {
                double t = double(i) / (blades + 1);
                m.patch(trim, rim, 12, 2, -Z, [&](double u, double v) {
                    return point(u, t, 1) - Z * (.014 + .008 * v) + Y * (.016 * v);
                });
            }
        }
    }
    // Lens and collimator share the curvature of each front corner.
    // A circular aperture must remain circular in metres, not in UV space.
    void projector(double x, double y, double radius, bool halo = true) const {
        for (int s : {-1, 1}) {
            auto p = d.end(-1, s * x, y, .043);
            V a = (d.end(-1, s * x + .01, y, .043) - d.end(-1, s * x - .01, y, .043)).unit() * radius;
            V b = -Y * radius;
            m.ring(trim, graphite, p + Z * .041, p, a, b, 1.05, 1);
            m.ring(trim, metal, p, p, a, b, 1, .85);
            m.ring(halo ? head : trim, halo ? white : 0x8499b0, p, p, a, b, .85, .65);
            m.ring(trim, 0x304356, p, p, a, b, .65, 0);
            m.ring(trim, 0x718da6, p - Z * .002, p - Z * .002, a, b, .53, .37);
            auto hilite = p + a * .225 + Y * (radius * .264) - Z * .003;
            m.ring(head, white, hilite, hilite, a, b, .187, 0, 12);
        }
    }
    void nose() const {
        const double base = d.base() + .066;
        // The splitter wraps around the wheel-side returns. Keep the centre
        // lower than the ends so the approach angle remains readable.
        line(-1, trim, graphite, 0, .97, base - .036, .008, .039, .036);
        line(-1, trim, metal, 0, .967, base - .03, .008, .008, .043);
        double emblem = d.nose - .143;
        switch (d.type) {
        case Type::Coupe:
            // Retracted central jaw, two projector pairs, hooked running lights.
            intake(0, .565, 0, .413, base + .016, .452, .016, 3);
            intake(.628, .94, .547, .914, .226, .443, .026, 2, 0x404e5b);
            panel(-1, trim, seal, .304, .94, .476, .498, .071, .104, .018, .093, -.014);
            line(-1, head, white, .391, .913, .534, .043, .016, .038);
            panel(-1, head, white, .303, .343, .476, .477, .066, .066, .035, .097, .09);
            projector(.604, .518, .035, false);
            projector(.738, .531, .033);
            line(-1, trim, 0xd37425, .855, .934, .512, .009, .019, .036);
            break;
        case Type::Muscle:
            // Recessed four-lamp mask. Full-width metal brow above a
            // smaller chin grille and amber outboard marker pockets.
            intake(0, .622, 0, .669, .245, .449, .0, 3, 0x47525e);
            intake(.72, .902, .753, .91, .291, .413, .005, 0);
            panel(-1, trim, seal, 0, .935, .495, .494, .197, .208, .022, 0, -.024);
            line(-1, trim, silver, 0, .923, .692, .011, .014, .041);
            line(-1, trim, metal, 0, .925, .49, 0, .012, .036);
            for (int i = 0; i < 4; i++)
                line(-1, trim, 0x45515e, 0, .458, .522 + i * .041, 0, .012, .033);
            projector(.575, .593, .083);
            projector(.788, .598, .086);
            line(-1, trim, 0xff982c, .739, .889, .354, .004, .033, .043);
            line(-1, trim, metal, 0, .938, .21, .006, .017, .043);
            emblem = .597;
            break;
        case Type::Sedan:
            // A tall, bright edged shield between swept corner lamps.
            intake(0, .329, 0, .441, .321, .591, .008, 5, 0x556373);
            panel(-1, trim, silver, .327, .349, .323, .323, .276, .276, .041, .108, .108);
            line(-1, trim, silver, 0, .44, .59, .01, .014, .04);
            intake(0, .713, 0, .636, .215, .294, .011, 1);
            intake(.728, .911, .708, .933, .256, .449, .035, 2);
            panel(-1, trim, seal, .452, .934, .493, .518, .105, .117, .016, .026, -.018);
            projector(.612, .55, .043, false);
            projector(.764, .566, .046);
            line(-1, head, white, .463, .925, .578, .037, .018, .032);
            line(-1, head, white, .793, .915, .522, .02, .014, .033);
            emblem = .526;
            break;
        case Type::Hyper:
            // Arrowhead openings, narrow strips at the front and a
            // second lamp bank built into each rising front wing.
            intake(0, .32, 0, .179, .181, .316, .013, 2);
            intake(.37, .935, .293, .839, .181, .336, .045, 0);
            for (int j = 0; j < 3; j++) {
                double x = .48 + j * .147;
                panel(-1, trim, 0x414b58, x, x + .022, .212, .212, .131, .131, .035, -.055, -.055);
            }
            panel(-1, trim, seal, .409, .928, .362, .415, .064, .085, .021, .103, -.039);
            line(-1, head, white, .474, .887, .397, .072, .018, .037);
            line(-1, head, white, .708, .913, .404, .026, .012, .036);
            for (int s : {-1, 1}) {
                auto lamp = [&](double u, double v) {
                    return d.top(-d.half() + .034 + .352 * u,
                                 s * (.714 + .13 * u + v * (.159 - .118 * u))) +
                           Y * .013;
                };
                m.patch(trim, seal, 16, 4, Y, lamp);
                for (double x : {.138, .591})
                    m.patch(head, white, 13, 2, Y, [&](double u, double v) {
                        return lamp(.062 + .849 * u, x + .174 * v) + Y * .005;
                    });
            }
            emblem = .415;
            break;
        case Type::Hatch:
            // Low centre mouth, brake ducts and swept three-cell lights.
            intake(0, .613, 0, .495, .185, .429, .007, 3, 0x343840);
            intake(.692, .941, .61, .889, .217, .418, .032, 2);
            intake(0, .431, 0, .368, .486, .574, .003, 0);
            panel(-1, trim, seal, .422, .941, .487, .526, .091, .126, .018, -.035, -.019);
            panel(-1, trim, 0x374452, .487, .906, .512, .544, .052, .077, .023);
            for (int j = 0; j < 3; ++j) {
                const double x = .535 + .115 * j, y0 = .518 + .011 * j;
                panel(-1, head, white, x, x + .055, y0, y0 + .004, .027, .027, .032, .013, .013);
            }
            panel(-1, head, white, .433, .917, .564, .620, .014, .021, .033, -.013, 0);
            panel(-1, head, white, .493, .521, .506, .507, .063, .066, .034, -.066, -.066);
            line(-1, trim, 0xec4934, 0, .611, .179, .006, .012, .043);
            emblem = .538;
            break;
        case Type::Tourer:
            // Full width light bridge. Fine vertical fins run in a wide
            // low ellipse, following a different arc from the rear lamps.
            intake(0, .684, 0, .797, .234, .408, .021, 0, metal);
            for (int j = 0; j < 10; j++) {
                double x = .035 + .068 * j;
                panel(-1, trim, 0x818a96, x, x + .015, .257 + x * .019, .257 + x * .019, .134, .134, .031,
                      .026, .026);
            }
            line(-1, trim, seal, 0, .95, .439, .036, .091, .018);
            line(-1, head, white, 0, .931, .493, .041, .016, .034);
            line(-1, head, white, .465, .895, .467, .021, .017, .033);
            line(-1, trim, metal, 0, .892, .204, .023, .013, .038);
            panel(-1, trim, graphite, .781, .824, .238, .239, .174, .174, .022, .071, .071);
            emblem = .471;
            break;
        }
        for (int s : {-1, 1}) {
            V p = d.end(-1, s * .033, emblem, .049);
            m.box(trim, silver, p, X * .029 + Y * (.017 * s), Y * .008, Z * .006);
        }
    }
    void aero() const {
        // Choose a short upswept deck lip, a full racing wing, or a roof
        // deflector. Supports are actually attached to the parent shell.
        if (d.type == Type::Hatch)
            return; // Tailgate and elevated spoiler share mounts in Exterior.
        const bool wide = d.type == Type::Hyper;
        if (!wide && d.type != Type::Muscle) {
            // The saloon has only a fine boot crease. The two fastbacks
            // instead roll the deck up into their own integrated lip.
            const bool small = d.type == Type::Sedan;
            const double height = small ? .022 : (d.type == Type::Coupe ? .109 : .067);
            const double depth = small ? .065 : (d.type == Type::Coupe ? .179 : .145);
            const double width = small ? .806 : (d.type == Type::Coupe ? .966 : .909);
            for (int layer = 0; layer < 2; layer++)
                m.patch(paint, white, 40, 6, layer == 0 ? Y : Z, [&](double u, double v) {
                    double x = width * (2 * u - 1), taper = 1 - std::pow(2 * u - 1, 4.);
                    auto p = d.top(d.half() - .012 - depth * (layer == 0 ? 1 - v : 0), x);
                    return p + Y * (height * taper * (layer == 0 ? v * v : 1 - v) + .002) +
                           Z * (taper * .021 * (layer == 0 ? v : 1 - v));
                });
            if (!small)
                m.line(trim, graphite, .009, Y, 40, [&](double u) {
                    auto x = width * (2 * u - 1), taper = 1 - std::pow(2 * u - 1, 4.);
                    return d.top(d.half() - .012, x) + Y * (height * taper + .004) + Z * (taper * .021);
                });
            return;
        }
        double z = d.half() - .16;
        double level = d.tail + (wide ? .221 : .106);
        double span = d.width * (wide ? .481 : .418);
        auto point = [&](double t, double v) {
            return V{t * span, level + .022 * v + .031 * sq(v) - .047 * t * t, z + .12 * v - .096 * t * t};
        };
        for (int s : {-1, 1}) {
            V top = point(.465 * s, -.119), base = top - Z * .061;
            base.y = d.crown(z, .42) - .024;
            m.box(trim, graphite, blend(top, base, .5), X * .017, (top - base) * .55, Z * .056);
        }
        for (double dy : {0., -.029}) {
            m.patch(trim, dy == 0 ? 0x353a43 : seal, 24, 5, dy == 0 ? Y : -Y,
                    [&](double u, double v) { return point(2 * u - 1, mix(-1., .8, v)) + Y * dy; });
        }
        for (int s : {-1, 1}) {
            m.patch(trim, graphite, 24, 2, Z * s,
                    [&](double u, double v) { return point(2 * u - 1, s < 0 ? -1 : .8) - Y * (.029 * v); });
            auto a = point(s, -1), b = point(s, .8);
            m.face(trim, graphite, a, b, b - Y * .029, a - Y * .029, X * s);
            if (wide)
                m.box(trim, 0x1b242e, blend(a, b, .5), X * .012, Y * .061, Z * .122 + Y * .018);
        }
        if (wide) {
            // Recessed banks of engine cover vanes, visible under the rear wing.
            for (int s : {-1, 1}) {
                for (int j = 0; j < 6; j++) {
                    m.patch(trim, graphite, 9, 2, Y, [&](double u, double v) {
                        return d.top(d.rearFoot + .083 + j * .061 + .041 * v, s * mix(.074, .564, u)) +
                               Y * (.021 - .014 * v);
                    });
                }
            }
        }
        if (d.type == Type::Muscle || wide) {
            // Louvered cooling exits recessed into the bonnet.
            for (int s : {-1, 1})
                for (int j = 0; j < 5; j++) {
                    double z = -d.half() + .401 + .056 * j;
                    m.patch(trim, graphite, 6, 1, Y, [&](double u, double v) {
                        return d.top(z + .033 * v, s * mix(.266, .52, u)) + Y * (.016 - .01 * v);
                    });
                }
        }
    }
    void fit() const {
        tail();
        nose();
        aero();
        Corners{d, m}.fit();
    }
};
} // namespace touge
