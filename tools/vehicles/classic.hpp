#pragma once
#include "wheels.hpp"

namespace touge {
// Independent stamped-panel body for the delivery hatch. Dimensions follow
// the existing playable car. All surfaces share the sill, belt and roof rails.
struct Classic {
    static constexpr RunningGear gear{.711, 1.185, .297, .099, 8, false, WheelStyle::Classic};
    static constexpr double arch = .327, end = 2.007;
    static constexpr Color rubberBlack = 0x191b20, chrome = 0x909399, amber = 0xf88122;
    static constexpr V hinge{0, .750, -1.594};
    static constexpr double travel = .487;
    Mesh shell, lamps;

    static V rotateLamp(V p, double angle) {
        V q = p - hinge;
        return hinge + V{q.x, q.y * std::cos(angle) - q.z * std::sin(angle),
                         q.y * std::sin(angle) + q.z * std::cos(angle)};
    }

    static double belt(double z) { return .810 + .031 * z - .119 * sq(clamp((-z - .952) / 1.055)); }
    static double width(double z) { return .816 - .056 * sq(clamp((std::abs(z) - 1.794) / .213)); }
    static V flank(int s, double z, double y, double extra = 0) {
        double top = smooth((y - .724) / (std::max(.758, belt(z)) - .724));
        double rocker = smooth((.43 - y) / .291);
        double x = width(z) - .026 * top - .057 * rocker + .009 * bell((y - .479) / .073);
        return {s * (x + extra), y, z};
    }
    static V deck(double z, double t) {
        auto p = flank(1, z, belt(z));
        double crease = bell((std::abs(t) - .69) / .063);
        double bulge = (.03 + .009 * crease * smooth((-z - .812) / .30)) * (1 - std::pow(t, 8));
        return {p.x * t, p.y + bulge, z};
    }

    // Every course of the two-tone pressing stops at the actual arch. The
    // side skirt and bumper bands can never bridge a wheel opening.
    static double sill(double z) {
        double rise = z > 0 ? .069 : .028;
        return .133 + rise * smooth((std::abs(z) - 1.572) / (end - 1.572));
    }
    void panels(int s) {
        auto run = [&](int n, auto edge) {
            auto band = [&](const char *mat, Color color, double low, double high, int rows) {
                shell.patch(mat, color, n, rows, X * s, [&](double u, double v) {
                    V p = edge(u);
                    double top = high > 1 ? belt(p.z) : high;
                    double y = mix(std::max(p.y, low), std::max(p.y, top), v);
                    return flank(s, p.z, y);
                });
            };
            band(trim, 0x15191f, .133, .177, 1);
            band(trim, 0x25272b, .177, .367, 3);
            band(paint, white, .367, .440, 1);
            band(trim, rubberBlack, .440, .514, 2);
            band(paint, white, .514, 1.1, 5);
        };
        auto flat = [&](double a, double b, int n) {
            run(n, [&](double u) {
                double z = mix(a, b, u);
                return V{0, sill(z), z};
            });
        };
        flat(-end, -gear.hub - arch, 8);
        flat(-gear.hub + arch, gear.hub - arch, 18);
        flat(gear.hub + arch, end, 8);
        for (int k : {-1, 1}) {
            const double center = k * gear.hub;
            auto arc = [&](double u, double r) {
                return V{0, gear.tyre + r * std::sin(pi * u), center + r * std::cos(pi * u)};
            };
            run(28, [&](double u) { return arc(u, arch); });
            auto rim = [&](double u, double v) {
                auto pt = arc(u, arch + .037 * v);
                return flank(s, pt.z, pt.y, .003 + .014 * (1 - smooth(v)));
            };
            double first = std::asin((.507 - gear.tyre) / (arch + .022)) / pi;
            for (int i = 0; i < 3; i++) {
                const double split[] = {0, first, 1 - first, 1};
                shell.patch(i == 1 ? paint : trim, i == 1 ? white : rubberBlack, i == 1 ? 24 : 10, 3, X * s,
                            [&](double u, double v) { return rim(mix(split[i], split[i + 1], u), v); });
            }
            shell.patch(trim, seal, 36, 1, X * s,
                        [&](double u, double v) { return rim(u, 0) - X * (s * .206 * v); });
            shell.line(trim, rubberBlack, .008, X * s, 36, [&](double u) { return rim(u, 0); });
            // Dark wheel well behind the spinning tyre, with returns below the hub.
            V centerPoint{.525 * s, gear.tyre, center};
            shell.ring(trim, seal, centerPoint, centerPoint, Y, Z * s, arch + .028, 0., 36);
            for (int j : {-1, 1}) {
                auto edge = [&](double t) {
                    return flank(s, center + j * arch, mix(.133, gear.tyre, t), .014);
                };
                shell.patch(trim, rubberBlack, 4, 1, X * s, [&](double u, double v) {
                    return blend(edge(u),
                                 flank(s, center + j * (arch + .037), mix(.133, gear.tyre, u), .003), v);
                });
                shell.patch(trim, seal, 4, 1, Z * (-j),
                            [&](double u, double v) { return edge(u) - X * (s * .237 * v); });
            }
        }
        // Long single door. Its vertical seams continue through both colours.
        auto seam = [&](double z, double slope) {
            shell.line(trim, 0x29292b, .0038, X * s, 15, [&](double v) {
                double p = z + slope * (1 - v);
                return flank(s, p, mix(.209, belt(p) - .002, v), .0025);
            });
        };
        seam(-.835, .025);
        seam(.414, -.087);
        shell.line(trim, seal, .004, X * s, 16,
                   [&](double u) { return flank(s, mix(-.81, .327, u), .209, .002); });
        shell.line(trim, 0x393b3e, .007, X * s, 12,
                   [&](double u) { return flank(s, mix(-.805, .805, u), .471, .004); });
        V latch = flank(s, .280, .728, .005);
        shell.box(trim, seal, latch, X * .011, Y * .022, Z * .079);
        shell.box(trim, 0x46474c, latch + X * (s * .010) + Y * .006, X * .007, Y * .009, Z * .062);
        V lock = flank(s, .335, .675, .006);
        shell.ring(trim, chrome, lock, lock, Y, Z * s, .011, 0, 10);
        // Small rectangular repeater in the front wing.
        V lamp = flank(s, -1.683, .548, .004);
        shell.box(trim, seal, lamp, X * .012, Y * .022, Z * .055);
        shell.box(trim, amber, lamp + X * (s * .012), X * .005, Y * .015, Z * .047);
    }

    static V roof(double u, double t) {
        double camber = sq(2 * u - 1);
        return {t * (.577 - .014 * camber), 1.335 - .028 * camber - .037 * t * t - .012 * std::pow(t, 10),
                mix(-.271 + .045 * t * t, .702 - .046 * t * t, u)};
    }
    static V foot(int k, double t) {
        double z = k < 0 ? -1.007 + .118 * t * t : 1.881 - .135 * t * t;
        return deck(z, .946 * t);
    }
    static V screen(int k, double t, double v) {
        auto p = blend(foot(k, t), roof(k < 0 ? 0 : 1, t), v);
        return p + (Y * .015 + Z * (k * .014)) * (std::sin(pi * v) * (1 - .4 * t * t));
    }
    static V side(int s, double u, double v) {
        V p = blend(screen(-1, s, v), screen(1, s, v), u);
        V lo = blend(foot(-1, s), foot(1, s), u);
        p = p + (deck(lo.z, .946 * s) - lo) * (1 - v);
        p = p + (roof(u, s) - blend(roof(0, s), roof(1, s), u)) * v;
        return p + X * (s * .009 * std::sin(pi * u) * std::sin(pi * v));
    }

    // Use common boundaries for bonnet, parcel deck, and the small shoulder
    // spanning between the side window and the crease at the door tops.
    void upper() {
        for (int k : {-1, 1}) {
            double join = foot(k, 1).z;
            auto outer = [&](double t) { return std::abs(t) > .946 ? join : foot(k, t / .946).z; };
            shell.patch(paint, white, 32, 10, Y, [&](double u, double v) {
                double t = 2 * u - 1;
                return deck(mix(k * end, outer(t), v), t);
            });
            for (int s : {-1, 1}) {
                double inset = k < 0 ? .862 : .827;
                shell.line(trim, 0x292b2f, .0039, Y, 16, [&](double t) {
                    return deck(mix(k * end, outer(inset), t), inset * s) + Y * .002;
                });
            }
        }
        for (int s : {-1, 1}) {
            shell.patch(paint, white, 24, 3, Y, [&](double u, double v) {
                return deck(mix(foot(-1, s).z, foot(1, s).z, u), s * mix(.946, 1, v));
            });
        }
        shell.patch(paint, white, 10, 20, Y, [&](double u, double v) { return roof(u, v * 2 - 1); });
        for (int k : {-1, 1}) {
            V n = Y + Z * k;
            double glassEdge = k < 0 ? .922 : .874;
            auto pane = [&](const char *role, Color col, double a, double b, double lo, double hi, int x,
                            int y) {
                shell.patch(role, col, x, y, n,
                            [&](double u, double v) { return screen(k, mix(a, b, u), mix(lo, hi, v)); });
            };
            pane(glass, white, -glassEdge, glassEdge, .069, .947, 18, 8);
            pane(trim, seal, -glassEdge, glassEdge, 0, .069, 18, 1);
            pane(trim, seal, -glassEdge, glassEdge, .947, 1, 18, 1);
            for (int s : {-1, 1}) {
                pane(trim, seal, glassEdge * s, (glassEdge + .025) * s, 0, 1, 1, 9);
                pane(paint, white, (glassEdge + .025) * s, s, 0, 1, 3, 9);
                shell.line(trim, rubberBlack, .005, n, 10,
                           [&](double v) { return screen(k, glassEdge * s, v); });
            }
        }
    }

    void greenhouse(int s) {
        // Establish the B-pillar at a longitudinal station, independent
        // of the unequal angles of the windscreen and liftback.
        auto edge = [&](int i, double v) {
            double a = side(s, 0, v).z, b = side(s, 1, v).z;
            double middle = (mix(.405, .422, v) - a) / (b - a);
            double inset = 1 / (b - a);
            // A clipped corner above the wheel distinguishes a fixed quarter
            // pane from a long, unbroken modern piece of glass.
            double rear = .129 + .075 * (1 - v) + .226 * clamp((.345 - v) / .234);
            double u[] = {0,
                          .033 * inset,
                          .055 * inset,
                          middle - .045 * inset,
                          middle + .050 * inset,
                          1 - rear * inset,
                          1 - (rear - .026) * inset,
                          1};
            return u[i];
        };
        for (int i = 0; i < 7; i++) {
            bool transparent = i == 2 || i == 4;
            auto panel = [&](double lo, double hi, const char *mat, Color col, int rows) {
                shell.patch(mat, col, transparent ? 10 : 3, rows, X * s, [&](double u, double t) {
                    double v = mix(lo, hi, t);
                    return side(s, mix(edge(i, v), edge(i + 1, v), u), v);
                });
            };
            // Subdivide all neighbouring regions at identical vertical
            // stations. Keep the clipped corner locked to the rubber seal.
            const double v0 = .061, v1 = .111, corner = .345, v2 = .928;
            auto slice = [&](double a, double b, int n) {
                if (transparent) {
                    if (b <= v0 || a >= v2 || (i == 4 && b <= v1))
                        panel(a, b, trim, seal, n);
                    else
                        panel(a, b, glass, white, n);
                } else if (i == 0 || i == 6)
                    panel(a, b, paint, white, n);
                else
                    panel(a, b, trim, i == 3 ? 0x25262b : seal, n);
            };
            slice(0, v0, 1);
            slice(v0, v1, 1);
            slice(v1, corner, 3);
            slice(corner, v2, 6);
            slice(v2, 1, 1);
        }
        shell.line(trim, seal, .009, X * s, 18, [&](double t) { return side(s, t, .017); });
        shell.line(trim, 0x424750, .008, Y, 12, [&](double t) { return roof(t, .985 * s); });
        shell.line(trim, 0x47484a, .004, X * s, 8, [&](double t) { return side(s, edge(3, t), t); });
        shell.line(trim, seal, .005, X * s, 8, [&](double t) { return side(s, edge(4, t), t); });
        // The mirror box narrows on its forward edge. Sweep its housing
        // around the glass without letting it protrude past the steering envelope.
        V p = side(s, .057, .135), ctr{.849 * s, .887, -.735};
        shell.tube(trim, seal, {p - X * (s * .021), ctr + Z * .017 - Y * .019}, .022, Y, 8);
        auto bowl = [&](double t, double v) {
            auto profile = [](double f) { return std::copysign(std::pow(std::abs(f), .58), f); };
            double x = profile(std::cos(t * 2 * pi)), y = profile(std::sin(t * 2 * pi));
            double radius = 1 - .31 * std::pow(1 - v, 3);
            return ctr + X * (s * (.084 * x * radius + .014 * v)) + Y * (.052 * y * radius + .006 * x) +
                   Z * (mix(-.058, .047, v) + x * .013);
        };
        for (int a = 0; a < 4; a++) {
            auto radial = [&](double t) { return mix(double(a) * .25, (a + 1) * .25, t); };
            V normal = bowl(radial(.5), .5) - ctr;
            shell.patch(trim, 0x21242a, 5, 4, normal,
                        [&](double t, double v) { return bowl(radial(t), v); });
        }
        for (int k : {-1, 1}) {
            V centre = ctr + Z * (k == 1 ? .047 : -.058) + X * (k == 1 ? s * .014 : 0);
            shell.patch(trim, k == 1 ? 0x788493 : 0x1e2127, 20, 2, Z * k, [&](double u, double v) {
                return blend(centre + Z * (k * .002), bowl(u, k == 1 ? 1 : 0), v);
            });
        }
        shell.line(trim, seal, .007, Z, 20, [&](double t) { return bowl(t, 1); });
    }

    void cabin() {
        shell.box(trim, 0x0d0e12, {0, .422, 0}, X * .522, Y * .270, Z * 1.825);
        shell.box(trim, 0x191b21, {0, .742, -.698}, X * .677, Y * .063, Z * .193);
        shell.box(trim, 0x292b31, {0, .765, 1.255}, X * .626, Y * .048, Z * .479);
        for (int s : {-1, 1}) {
            V seat{.332 * s, .756, .212};
            shell.box(trim, 0x282932, seat, X * .199, Y * .246 + Z * .048, Z * .059);
            shell.box(trim, 0x39383b, seat + Y * .030 - Z * .061, X * .145, Y * .182 + Z * .031, Z * .005);
            shell.box(trim, 0x242730, seat + Y * .302 + Z * .057, X * .124, Y * .080 + Z * .014, Z * .051);
            for (int k : {-1, 1}) {
                V top = seat + Y * .231 + Z * .055 + X * (k * .067);
                shell.ring(trim, chrome, top, top + Y * .04, X * .006, Z * .006, 1, 1, 8);
            }
        }
        V boss{.338, .82, -.435};
        V dy = Y * .92 - Z * .393;
        shell.line(
            trim, rubberBlack, .016, Z, 28,
            [&](double t) { return boss + (X * std::cos(2 * pi * t) + dy * std::sin(2 * pi * t)) * .164; },
            6);
        shell.box(trim, graphite, boss, X * .137, dy * .027, Z * .018);
        V mirror = screen(-1, 0, .83) + Z * .091;
        shell.box(trim, rubberBlack, mirror, X * .105, Y * .038, Z * .018);
        shell.tube(trim, seal, {mirror, screen(-1, 0, .966)}, .009, X);
        for (int k : {-1, 1}) {
            for (double start : {-.734, .052}) {
                if (k > 0 && start > 0)
                    continue;
                V n = (Y + Z * k).unit();
                auto point = [&](double t) {
                    double x = k < 0 ? start + .661 * t : -.566 + 1.055 * t;
                    return screen(k, x, .125 + .047 * t) + n * .009;
                };
                shell.line(trim, seal, .007, n, 10, point);
                V hub = screen(k, k < 0 ? start + .607 : .29, .037) + n * .008;
                shell.tube(trim, graphite, {hub, point(.54) + n * .003}, .008, n);
            }
        }
    }
    // The nose and tail use a stepped black rub strip, a separate white
    // highlight band, recessed grilles, a lower valance and turned corners.
    static double overhang(int k, double y) {
        return end + .066 * smooth((.536 - y) / .055) + .017 * smooth((.463 - y) / .072) -
               (k < 0 ? .018 : .068) * smooth((.333 - y) / .17);
    }
    static V corner(int k, double t, double y) {
        double x = flank(1, k * end, y).x;
        return {t * x, y, k * (end + (overhang(k, y) - end) * (1 - std::pow(t, 12)))};
    }
    void bumper(int k) {
        auto strip = [&](const char *mat, Color color, double low, double high, int rows) {
            shell.patch(mat, color, 24, rows, Z * k,
                        [&](double u, double v) { return corner(k, u * 2 - 1, mix(low, high, v)); });
        };
        double bottom = sill(k * end);
        strip(trim, 0x111317, bottom, .211, 1);
        strip(trim, 0x27292d, .211, .367, 4);
        strip(paint, white, .367, .440, 2);
        strip(trim, 0x1d2026, .440, .521, 3);
        strip(trim, seal, .521, .538, 2);
        strip(paint, white, .538, belt(k * end), 4);
        shell.patch(paint, white, 28, 2, Z * k, [&](double u, double v) {
            double t = 2 * u - 1;
            return blend(corner(k, t, belt(k * end)), deck(k * end, t), v);
        });
        shell.patch(trim, seal, 20, 1, -Y, [&](double u, double v) {
            return blend(corner(k, 2 * u - 1, bottom), V{(2 * u - 1) * .693, .133, k * 1.688}, v);
        });
        for (int s : {-1, 1}) {
            shell.line(trim, seal, .005, X * s, 8,
                       [&](double u) { return flank(s, k * mix(1.57, end, u), .516, .003); });
        }
        V plate = Z * (k * (k < 0 ? 2.103 : 2.038)) + Y * (k < 0 ? .303 : .660);
        V dx = X * (k * .184), dy = Y * .060;
        shell.box(trim, seal, plate - Z * (k * .019), dx * 1.07, dy * 1.15, Z * .018);
        shell.patch(
            trim, white, 2, 2, Z * k,
            [&](double u, double v) { return plate + dx * (2 * u - 1) + dy * (2 * v - 1); }, true);
    }
    void popup(int s) {
        // A pressed lid over an open bucket. Its two wedge-shaped cheeks
        // return to the bonnet at the hinge, behind the rectangular optic.
        // Sample the closed lid directly on the bonnet. Derive the open
        // position from one hinge, so the inverse motion fits the panel gap.
        auto closed = [&](double u, double v) {
            double x = s * (.539 + .164 * u), z = mix(-1.988, hinge.z, v);
            return deck(z, x / flank(1, z, belt(z)).x) + Y * .006;
        };
        auto lid = [&](double u, double v) { return rotateLamp(closed(u, v), travel); };
        for (double i : {-1., 1.}) {
            shell.line(trim, seal, .004, Y, 9, [&](double v) { return closed(i, v) - Y * .001; });
            shell.line(trim, seal, .004, Y, 9,
                       [&](double u) { return closed(2 * u - 1, (i + 1) * .5) - Y * .001; });
        }
        lamps.patch(paint, white, 8, 5, Y, [&](double u, double v) { return lid(u * 2 - 1, v); });
        lamps.patch(trim, rubberBlack, 8, 1, -Z,
                    [&](double u, double v) { return lid(2 * u - 1, 0) - Y * (v * .021); });
        for (int j : {-1, 1}) {
            auto base = [&](double v) {
                V p = lid(j, v);
                return V{p.x, deck(p.z, p.x / width(p.z)).y - .008, p.z};
            };
            lamps.patch(trim, rubberBlack, 6, 2, X * (s * j),
                        [&](double u, double v) { return blend(base(u), lid(j, u) - Y * .012, v); });
            lamps.patch(paint, white, 6, 1, X * (s * j),
                        [&](double u, double v) { return lid(j, u) - Y * (.014 * v); });
        }
        V center{.539 * s, .746, -1.960};
        lamps.box(trim, seal, center, X * .161, Y * .092, Z * .021);
        lamps.box(trim, 0x55575a, center - Z * .021, X * .136, Y * .075, Z * .003);
        lamps.box(trim, graphite, center - Z * .024, X * .130, Y * .070, Z * .002);
        auto lensPoint = [&](double u, double v) {
            return center + X * (.122 * u * (1 - .045 * std::pow(v, 8))) + Y * (.062 * v) -
                   Z * (.028 + .007 * (1 - u * u) * (1 - v * v));
        };
        lamps.patch(head, white, 10, 6, -Z,
                    [&](double u, double v) { return lensPoint(2 * u - 1, 2 * v - 1); });
        for (double x : {-.785, -.467, .467, .785}) {
            lamps.line(
                trim, 0xb5aca0, .002, -Z, 4, [&](double v) { return lensPoint(x, 2 * v - 1) - Z * .0009; },
                4);
        }
        lamps.line(
            trim, 0xa6a69b, .002, -Z, 10, [&](double u) { return lensPoint(u * 2 - 1, -.34) - Z * .001; },
            4);
    }
    void front() {
        shell.box(trim, seal, {0, .584, -2.010}, X * .464, Y * .054, Z * .009);
        for (int i = 0; i < 3; i++)
            shell.box(trim, 0x34383e, {0, .545 + .033 * i, -2.021}, X * .450, Y * .004, Z * .004);
        shell.box(trim, 0x0c0e12, {0, .278, -2.090}, X * .409, Y * .076, Z * .007);
        for (int j = 0; j < 4; j++)
            shell.box(trim, 0x282c32, {0, .222 + j * .034, -2.097}, X * .404, Y * .005, Z * .002);
        for (int s : {-1, 1}) {
            popup(s);
            // Warm amber lower driving lenses and a separate corner marker.
            V signal{s * .596, .578, -2.013};
            shell.box(trim, seal, signal, X * .133, Y * .047, Z * .010);
            shell.box(trim, 0xafa897, signal - Z * .011, X * .124, Y * .038, Z * .006);
            shell.box(head, white, signal - X * (s * .036) - Z * .016, X * .081, Y * .026, Z * .001);
            shell.box(trim, amber, signal + X * (s * .091) - Z * .018, X * .033, Y * .039, Z * .004);
            shell.box(trim, 0x979286, signal - Z * .018, X * .125, Y * .002, Z * .002);
            V fog{.487 * s, .273, -2.086};
            shell.box(trim, rubberBlack, fog, X * .098, Y * .062, Z * .021);
            shell.box(trim, 0xcf7616, fog - Z * .022, X * .083, Y * .047, Z * .003);
            shell.box(trim, 0xffca30, fog - Z * .025, X * .077, Y * .042, Z * .003);
            for (int j = -2; j <= 2; j++) {
                shell.box(trim, 0xffe08a, fog - Z * .029 + X * (j * .028), X * .003, Y * .036, Z * .001);
            }
            shell.box(trim, 0x0d0e13, {s * .636, .438, -2.073}, X * .073, Y * .033, Z * .015);
            shell.box(trim, amber, {s * .636, .438, -2.090}, X * .066, Y * .022, Z * .003);
        }
        shell.line(trim, rubberBlack, .011, Z, 24,
                   [&](double u) { return corner(-1, 2 * u - 1, .173) - Z * .004; });
    }
    void tail() {
        shell.box(trim, 0x121418, {0, .665, 2.009}, X * .736, Y * .097, Z * .012);
        shell.box(trim, 0x292d32, {0, .772, 2.012}, X * .713, Y * .009, Z * .014);
        for (int s : {-1, 1}) {
            // Deep ribbed combination lamp. Only the red parts receive
            // the per-car brake material. The inboard reverser stays clear.
            auto lensPanel = [&](const char *role, Color tint, double lo, double hi, double y0, double y1) {
                shell.patch(role, tint, 6, 2, Z, [&](double u, double v) {
                    double x = mix(lo, hi, u);
                    return V{x * s, mix(y0, y1, v),
                             2.029 + .007 * std::sin(v * pi) - .005 * sq((x - .46) / .27)};
                });
            };
            lensPanel(trim, 0xd6d7ce, .224, .313, .593, .735);
            lensPanel(trim, 0xee7c17, .538, .710, .695, .741);
            lensPanel(stop, white, .328, .527, .695, .741);
            for (int j = 0; j < 2; j++)
                lensPanel(stop, white, .328, .710, .587 + j * .053, .632 + j * .053);
            for (int j = 0; j < 2; j++)
                shell.box(trim, 0x757982, {s * .269, .635 + j * .052, 2.036}, X * .044, Y * .003, Z * .001);
            auto turn = [&](double u, double y, double lift) {
                // Smooth return across the clipped corner, from the back
                // face to the side. The brake lens and reflector stay flush.
                double z = mix(end, 1.882, u);
                V point = flank(s, z, y, .007 + lift);
                if (u >= .312)
                    return point;
                V edge = flank(s, mix(end, 1.882, .312), y, .007 + lift);
                double t = u / .312;
                return blend(blend({s * .712, y, 2.025 + lift}, {s * (.777 + lift), y, 2.025 + lift}, t),
                             blend({s * (.777 + lift), y, 2.025 + lift}, edge, t), t);
            };
            auto wrap = [&](Color tint, double y0, double y1, double lift, double last) {
                shell.patch(trim, tint, 14, 3, X * s + Z,
                            [&](double u, double v) { return turn(u * last, mix(y0, y1, v), lift); });
            };
            wrap(rubberBlack, .568, .762, 0, 1);
            wrap(0xe17319, .695, .741, .004, .9);
            for (int j = 0; j < 2; j++)
                wrap(lens, .587 + j * .053, .632 + j * .053, .004, .9);
            // Fine vertical optics sit behind the long lines in the lens.
            for (double x : {.386, .603}) {
                shell.box(trim, 0x761015, {s * x, .635, 2.036}, X * .002, Y * .046, Z * .001);
            }
            shell.line(trim, 0x20242a, .005, X * s, 8,
                       [&](double t) { return flank(s, mix(1.755, 2.006, t), mix(.849, .782, t), .001); });
        }
        V pipe{-.489, .185, 2.087};
        shell.ring(trim, 0x353839, pipe - Z * .244, pipe - Z * .075, X, Y, .083, .077, 20);
        shell.ring(trim, chrome, pipe - Z * .093, pipe, X, Y, .050, .052, 24);
        shell.ring(trim, silver, pipe, pipe, X, Y, .052, .044, 24);
        shell.ring(trim, seal, pipe, pipe, X, Y, .044, 0, 24);
        shell.line(trim, rubberBlack, .008, Y, 22, [&](double u) { return deck(1.985, u * 2 - 1); });
        // Rolled end of the tailgate. The upper crease catches the sky
        // without turning the original delivery car into a winged racer.
        shell.patch(paint, white, 24, 6, Y, [&](double u, double v) {
            double t = u * 2 - 1;
            return deck(1.914 + .090 * v, .965 * t) + Y * ((.037 - .016 * t * t) * smooth(v) + .002);
        });
        shell.patch(trim, rubberBlack, 24, 1, Z, [&](double u, double v) {
            double t = u * 2 - 1;
            return deck(2.004, .965 * t) + Y * ((.037 - .016 * t * t) * v + .002) + Z * .003;
        });
    }
    void build() {
        demand(gear.spokes == 8 && gear.hub == 1.185 && gear.tyre == .297, "classic wheel layout");
        for (int s : {-1, 1}) {
            for (int i = 0; i <= 60; i++) {
                double angle = i * pi / 60;
                demand(belt(s * gear.hub + arch * std::cos(angle)) >
                           gear.tyre + arch * std::sin(angle) + .038,
                       "classic front fender folds through shoulder");
                double u = i / 60.;
                demand((side(s, u, 1) - roof(u, s)).len() < 1e-6, "classic roof rail");
            }
            panels(s);
            greenhouse(s);
            bumper(s);
        }
        upper();
        cabin();
        front();
        tail();
        demand(lamps.groups.size() == 3, "classic lamp mechanism cost");
        for (auto &vert : lamps.groups.at(head).verts) {
            V folded = rotateLamp(vert.p, -travel);
            demand(folded.z > -end && folded.y < .645, "lamp lens exposed while folded");
        }
    }

    Mesh shadow() const {
        Mesh m;
        for (int s : {-1, 1}) {
            m.patch(trim, white, 10, 3, X * s, [&](double u, double v) {
                double z = (2 * u - 1) * end;
                return flank(s, z, mix(.133, belt(z), v));
            });
            m.patch(trim, white, 8, 4, Y + Z * s,
                    [&](double u, double v) { return screen(s, 2 * u - 1, v); });
            m.patch(trim, white, 8, 3, X * s, [&](double u, double v) { return side(s, u, v); });
            m.patch(trim, white, 6, 2, Z * s,
                    [&](double u, double v) { return corner(s, 2 * u - 1, mix(.152, belt(s * end), v)); });
        }
        m.patch(trim, white, 10, 8, Y,
                [&](double u, double v) { return deck((2 * u - 1) * end, v * 2 - 1); });
        m.patch(trim, white, 4, 6, Y, [&](double u, double v) { return roof(u, 2 * v - 1); });
        return m;
    }
};
} // namespace touge
