// Original, non-musical vehicle effects for traffic. Bake offline at 24 kHz.
// One continuous wheel/wind texture, and the pressure release at clearance.
// No source samples, run-time synthesis or extra processing on the audio bus.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>

namespace {
constexpr int rate = 24000;
constexpr double tau = 6.283185307179586;
using Samples = std::vector<double>;

struct Noise {
    uint32_t state;
    double next() {
        state ^= state << 13;
        state ^= state >> 17;
        state ^= state << 5;
        return state / 2147483648.0 - 1.0;
    }
};

// A damped resonator. Two broad families cover the wheel arch and the
// slipstream around the window. Pitch motion is applied by the game.
struct Band {
    double gain, a, b, last = 0, older = 0;
    Band(double hz, double width) {
        const double r = std::exp(-0.5 * tau * width / rate);
        gain = std::sqrt(1 - r*r) * std::sin(tau * hz / rate);
        a = 2 * r * std::cos(tau * hz / rate);
        b = -r*r;
    }
    double next(double input) {
        const double y = gain * input + a * last + b * older;
        older = last;
        last = y;
        return y;
    }
};

Samples wake() {
    const int count = rate * 6 / 5, splice = rate / 10;
    Noise rough{0x6352d7b1}, air{0xbb239bc9};
    Band tyre(316, 133), tread(760, 380), lip(1590, 880), glass(2710, 1590);
    Samples x(count + splice);
    for (int i = 0; i < count + splice; ++i) {
        const double t = double(i) / rate;
        double road = rough.next(), wind = air.next();
        // Slight wheel flutter. The two sources aren't phase locked.
        double load = 1 + 0.12*std::sin(tau*8.7*t) + 0.048*std::sin(tau*17.9*t);
        x[i] = load*(0.56*tyre.next(road) + 0.80*tread.next(road)) +
               0.85*lip.next(wind) + 0.48*glass.next(wind);
    }
    // Continue out through sample 0. Equal-power splice, no retrigger seam.
    for (int i = 0; i < splice; ++i) {
        const double a = (tau/4) * i / (splice-1);
        x[i] = x[i+count]*std::cos(a) + x[i]*std::sin(a);
    }
    x.resize(count);
    return x;
}

Samples release() {
    Noise noise{0x342b97df};
    Band arch(365, 142), intake(1040, 490), valve(2420, 1270);
    Samples x(rate * 32 / 100);
    for (size_t i = 0; i < x.size(); ++i) {
        const double t = double(i) / rate, air = noise.next();
        const double seal = (1-std::exp(-t*240))*std::exp(-t*32);
        const double tail = (1-std::exp(-t*38))*std::exp(-t*17);
        const double latch = t < .078 ? 0 : (1-std::exp(-900*(t-.078)))*std::exp(-68*(t-.078));
        const double fade = std::clamp((.319-t)*37, 0., 1.);
        x[i] = fade * (arch.next(air)*(seal+.9*tail) + intake.next(air)*(1.45*tail+.63*latch)
                    + valve.next(air)*(.49*seal+.93*latch+.54*tail));
    }
    return x;
}

void write(const std::string& file, const Samples& samples, double gain) {
    std::ofstream out(file,std::ios::binary);
    double sum = 0;
    for (const double x : samples) {
        const double y = .89 * std::tanh(gain*x);
        const auto s = static_cast<uint16_t>(std::lround(y * 32767));
        out.put(static_cast<char>(s & 255)).put(static_cast<char>(s >> 8));
        sum += y*y;
    }
    out.close();
    if (!out) throw std::runtime_error("writing PCM failed");
    std::cout << samples.size() << " samples, RMS " << 10*std::log10(sum/samples.size()) << " dBFS\n";
}
}

int main(int argc, char** argv) {
    if (argc != 2) return 2;
    const std::string dir = argv[1];
    write(dir+"/wake.s16", wake(), .77);
    write(dir+"/clear.s16", release(), 1.16);
}
