#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>
#include <random>

int main() {
    constexpr uint64_t seed = 0xca7a1a2026ULL;
    constexpr unsigned count = 10000000;
    std::mt19937_64 next(seed);
    FILE *out = std::fopen("../cases.bin", "wb");
    if (!out) return 1;
    std::array<unsigned char, 65536 * 16> bytes;
    for (unsigned start = 0; start < count; start += 65536) {
        const unsigned size = std::min(65536u, count - start);
        for (unsigned i = 0; i < size; ++i) {
            const uint32_t gross = next() % 200000001;
            const uint32_t deductions = next() % 100000001;
            const uint16_t year = 1990 + next() % 41;
            const uint16_t due = year - 1 - next() % 25;
            unsigned char *row = bytes.data() + i * 16;
            for (int b = 0; b < 4; ++b) {
                row[b] = gross >> ((3 - b) * 8);
                row[4 + b] = deductions >> ((3 - b) * 8);
            }
            row[8] = year >> 8;
            row[9] = year;
            row[10] = due >> 8;
            row[11] = due;
            row[12] = next() % 2;
            row[13] = next() % 2;
            row[14] = next() % 12;
            row[15] = next() % 4;
        }
        if (std::fwrite(bytes.data(), 16, size, out) != size) return 2;
    }
    return std::fclose(out) != 0;
}
