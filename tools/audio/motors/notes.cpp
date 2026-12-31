// Bake a pressure track for each voiced car. The recordings of low
// and medium revs stay in the mix. No DSP, new audio channels or C++
// runtime are required on the phone.
#include <algorithm>
#include <array>
#include <cmath>
#include <complex>
#include <cstdint>
#include <fstream>
#include <iostream>
#include <numeric>
#include <stdexcept>
#include <string>
#include <vector>

namespace {
constexpr double tau = 6.2831853071795864769;
constexpr int rate = 24000;
constexpr int reference_rpm = 3000;
constexpr int cycles = 40;
constexpr int hz = reference_rpm / 120; // one four-stroke cycle per two turns
constexpr int frames = cycles * rate / hz;
using Buffer = std::array<double, frames>;

// At the collector, the pulses of the far bank (or longer runners)
// arrive later and at a different pressure. Keep the firing sequence
// locked to engine speed while giving each note its own cadence.
struct Pulse {
    double pressure;
    double delay_ms;
};
struct Motor {
    std::string car;
    std::vector<Pulse> firing;
    double chest, throat; // collector and inlet resonances at the reference speed, Hz
    double inlet, breath, flutter;
    double saturation;
};

const std::array<Motor, 6> motors = {
    {// Staggered four, unequal headers.
     {"coupe", {{1.0, 0.0}, {.88, 2.45}, {.96, .25}, {.82, 1.75}}, 100, 300, .82, .15, .76, 1.22},
     // Two four-cylinder banks, L R L L R L R R common exhaust.
     {"muscle",
      {{1, 0}, {.66, 2.25}, {.90, .10}, {1.06, .23}, {.62, 2.08}, {.94, .15}, {.72, 2.43}, {.58, 2.1}},
      79,
      174,
      .58,
      .105,
      1.24,
      1.63},
     // Short, even four, broad midrange and induction air.
     {"sedan", {{1, .10}, {.94, .26}, {1.02, .35}, {.88, .06}}, 180, 413, 1.19, .235, .57, 1.08},
     // Close-firing ten with two nearly equal collectors.
     {"hyper",
      {{1, 0},
       {.73, 1.14},
       {.97, .06},
       {.75, 1.2},
       {1, .18},
       {.83, 1.24},
       {.97, .13},
       {.81, 1.19},
       {.98, 0},
       {.74, 1.16}},
      198,
      471,
      .86,
      .14,
      .39,
      .92},
     // Triple, small separate runners.
     {"pod", {{1, .0}, {.84, .86}, {.92, .39}}, 132, 316, 1.16, .19, .92, 1.15},
     // Six, two three-cylinder collectors converge into a long silencer.
     {"liner",
      {{1, .03}, {.83, 1.08}, {.96, 0}, {.86, 1.00}, {1, .11}, {.82, 1.18}},
      146,
      293,
      .55,
      .10,
      .38,
      .81}}};

// The same 720-degree reference also fits a two-stroke single: fire
// once per revolution. Timing offsets include collector travel. The
// motorcycle has unequal firing intervals (270, 180, 90, 180 degrees).
const std::array<Motor, 8> competition = {
    {// Compact triple. Soft low pulses and a breathy inlet.
     {"sprint", {{1, .0}, {.74, 1.97}, {.91, .32}}, 82, 225, .70, .28, 1.13, 1.16},
     // 4-2-1 roadster, centre pair routed through longer runners.
     {"roadster", {{1, .06}, {.91, 1.4}, {.97, 1.36}, {.86, .21}}, 140, 328, 1.49, .17, .96, 1.11},
     // Front-engine GT: split, uneven banks and a deep collector.
     {"apex",
      {{1, .2}, {.48, 2.65}, {.9, .05}, {.49, 2.22}, {1, .31}, {.44, 2.61}, {.98, .32}, {.46, 2.58}},
      107, 221, .6, .14, .91, 1.11},
     // Short-tail GT: two offset three-into-one collectors, open intake.
     {"vector",
      {{1, 0}, {.84, 2.09}, {.94, .06}, {.86, 2.11}, {1, .13}, {.89, 2.04}},
      239, 478, 1.37, .14, .51, .94},
     // Expansion-chamber return pulse on the kart's single-cylinder pipe.
     {"kart", {{1, 0}, {.97, .08}}, 120, 260, 1.63, .23, 1.38, 1.71},
     // Close, even four, bark from the individual trumpets above the cockpit.
     {"formula", {{1, 0}, {.95, .58}, {.98, .09}, {.9, .66}}, 286, 610, 1.36, .145, .56, 1.12},
     // Ten narrow pulses at full speed, little silencing.
     {"grandprix",
      {{1, .08}, {.94, .36}, {.94, .05}, {.89, .28}, {1, .12},
       {.96, .31}, {.94, .04}, {.92, .32}, {.99, .07}, {.93, .26}},
      259, 739, 1.1, .12, .25, .92},
     {"moto", {{1, 0}, {.83, 5}, {.95, 5}, {.93, 0}}, 156, 389, 1.12, .12, .64, 1.18}}};

double rms(const Buffer &a) {
    return std::sqrt(std::inner_product(a.begin(), a.end(), a.begin(), 0.0) / frames);
}

void normalize(Buffer &a) {
    const double mean = std::accumulate(a.begin(), a.end(), 0.0) / frames;
    for (double &v : a)
        v -= mean;
    const double r = rms(a);
    if (!(r > 1.e-10))
        throw std::runtime_error("empty signal");
    for (double &v : a)
        v /= r;
}

// A periodic source with an exact number of cycles. Sparse harmonics are
// obtained by adding the complex pressure of every exhaust stroke. The
// very lowest orders are attenuated to avoid spending headroom on DC.
Buffer pressure(const Motor &m) {
    Buffer out{};
    for (int k = 1; k <= 104; k++) {
        std::complex<double> sum{};
        for (size_t i = 0; i < m.firing.size(); ++i) {
            const auto &p = m.firing[i];
            const double phase = static_cast<double>(i) / m.firing.size() + p.delay_ms * hz / 1000;
            sum += std::polar(p.pressure, -tau * k * phase);
        }
        const double f = k * hz;
        auto resonance = [f](double center, double width) {
            const double x = (f - center) / width;
            return 1 / (1 + x * x);
        };
        const double body = resonance(m.chest, .48 * m.chest);
        const double neck = resonance(m.throat, .38 * m.throat);
        const double spectrum =
            (.18 + 1.38 * body + m.inlet * neck + .32 * resonance(2 * m.throat, .48 * m.throat)) * f * f /
            (f * f + 55 * 55) / (1.0 + std::pow(f / 1020, 2.8));
        const double phase = std::arg(sum) - std::atan(f / m.throat);
        const double amplitude = std::abs(sum) * spectrum;
        for (int i = 0; i < frames; i++) {
            const double t = static_cast<double>(i) / frames;
            const double wobble =
                (.004 + .006 * m.flutter) *
                (std::sin(tau * 3 * t) + .45 * std::sin(tau * 11 * t) + .25 * std::sin(tau * 29 * t));
            out[i] += amplitude * std::sin(tau * k * (cycles * t + wobble) + phase);
        }
    }
    normalize(out);
    return out;
}

// The same periodic noise is filtered twice before returning the last
// pass so the resonators start and end in their steady state.
Buffer air(const Motor &m) {
    Buffer noise{}, band{};
    uint32_t state = 20261219u;
    for (double &v : noise) {
        state ^= state << 13;
        state ^= state >> 17;
        state ^= state << 5;
        v = static_cast<double>(state) / 2147483648.0 - 1;
    }
    auto filter = [&](double f, double q, double gain) {
        const double x = tau * f / rate;
        const double alpha = std::sin(x) / (2 * q);
        const double b = alpha / (1 + alpha), a1 = 2 * std::cos(x) / (1 + alpha),
                     a2 = (alpha - 1) / (1 + alpha);
        double prev = 0, older = 0;
        for (int i = 0; i < frames * 3; ++i) {
            const int k = i % frames;
            const double y = b * (noise[k] - noise[(k + frames - 2) % frames]) + a1 * prev + a2 * older;
            older = prev;
            prev = y;
            if (i >= frames * 2)
                band[k] += gain * y;
        }
    };
    filter(m.chest * 1.27, 1.85, 1.9);
    filter(m.throat * 1.53, 1.4, .76);
    filter(1620, .86, .175);
    normalize(band);
    return band;
}

// The fastest new engines play back at up to 14,500 / 3,000 speed.
// Remove the ultrasonic tail of the saturation offline, before resampling.
// The kernel wraps both ends of the loop so there is no start transient.
void band_limit(Buffer &signal) {
    constexpr int radius = 24;
    constexpr double cutoff = 3150.0 / rate;
    const Buffer source = signal;
    signal.fill(0.0);
    for (int k = -radius; k <= radius; ++k) {
        const double sinc = k == 0 ? 2 * cutoff : 2 * std::sin(tau * cutoff * k) / (tau * k);
        const double window = .5 + .5 * std::cos(tau * k / (2 * radius));
        for (int i = 0; i < frames; ++i)
            signal[i] += sinc * window * source[(i + frames + k) % frames];
    }
}

void bake(const Motor &m, const std::string &folder, bool high_speed = false) {
    auto signal = pressure(m);
    const auto rush = air(m);
    for (int i = 0; i < frames; i++) {
        const double t = static_cast<double>(i) / frames;
        const double tremolo = 1 + .061 * std::sin(tau * 7 * t) + .046 * std::sin(tau * 31 * t) +
                               .073 * std::sin(tau * cycles * t);
        signal[i] = std::tanh(m.saturation * (signal[i] * tremolo + (.145 + 1.24 * m.breath) * rush[i] *
                                                                        (.67 + .38 * std::abs(signal[i]))));
    }
    if (high_speed)
        band_limit(signal);
    normalize(signal);
    double peak = 0, step = 0;
    std::ofstream file(folder + "/" + m.car + ".s16", std::ios::binary);
    file.exceptions(std::ios::failbit | std::ios::badbit);
    for (int i = 0; i < frames; i++) {
        const double v = signal[i] * .315;
        if (!std::isfinite(v) || std::abs(v) > .90)
            throw std::runtime_error("invalid sample");
        peak = std::max(peak, std::abs(v));
        step = std::max(step, std::abs(v - .315 * signal[(i + 1) % frames]));
        const auto n = static_cast<uint16_t>(std::lround(v * 32767));
        file.put(static_cast<char>(n & 255));
        file.put(static_cast<char>(n >> 8));
    }
    file.close();
    const double join = std::abs(signal.back() - signal.front()) * .315;
    if (join > .18 || join > step * .92)
        throw std::runtime_error("loop boundary");
    std::cout << m.car << " " << frames << " samples, peak " << peak << ", seam " << join << ", max step "
              << step << "\n";
}
} // namespace

int main(int argc, char **argv) {
    if (argc != 2)
        return 2;
    try {
        for (const auto &m : motors)
            bake(m, argv[1]);
        for (const auto &m : competition)
            bake(m, argv[1], true);
    } catch (const std::exception &e) {
        std::cerr << e.what() << "\n";
        return 1;
    }
}
