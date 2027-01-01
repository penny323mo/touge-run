// Additional coachwork fitted to the wheel-aligned CONCEPT GT.
// Only new surfaces are emitted, in the same two draw calls as the old rear trim.
#include "concept_nose.hpp"
#include "concept_tail.hpp"
#include <filesystem>

int main(int argc, char **argv) {
    using namespace touge;
    try {
        demand(argc == 2, "usage: concept <mesh directory>");
        Mesh coach;
        concept_nose(coach);
        const int front = coach.count();
        concept_tail(coach);
        const int back = coach.count() - front;
        demand(front > 0 && back > 0 && coach.count() <= 1200, "GT trim outside mobile budget");
        demand(coach.groups.size() == 2 && coach.groups.count(trim) && coach.groups.count(stop), "bad GT surfaces");
        for (const auto &[name, surface] : coach.groups) {
            for (const auto &v : surface.verts) {
                demand(std::abs(v.p.x) <= .99 && v.p.y >= .09 && v.p.y < 1.0 && std::abs(v.p.z) < 2.16,
                       "outside GT shell envelope");
                if (name == stop)
                    demand(v.p.z > 1.4 && v.c == white, "brake glass must use the car's live lamp colour");
            }
        }
        std::ofstream file(std::filesystem::path(argv[1]) / "concept.meshbin", std::ios::binary);
        coach.emit(file, "RearTrim", {});
        file.flush();
        demand(file.good(), "short GT trim write");
        std::cout << "GT trim " << front << " front + " << back << " rear = " << coach.count() << " triangles\n";
    } catch (const std::exception &e) {
        std::cerr << e.what() << '\n';
        return 1;
    }
}
