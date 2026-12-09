#include "Vcatala_CalculRevenuQuotiente.h"
#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>
#include <cstdlib>

#ifndef BENCH_MODEL_THREADS
#define BENCH_MODEL_THREADS 1
#endif

static uint32_t u32(const unsigned char *p) {
    return (uint32_t(p[0]) << 24) | (uint32_t(p[1]) << 16) |
           (uint32_t(p[2]) << 8) | uint32_t(p[3]);
}

static uint16_t u16(const unsigned char *p) {
    return (uint16_t(p[0]) << 8) | uint16_t(p[1]);
}

template<unsigned offset, class Words>
static uint64_t low63(const Words &words) {
    constexpr unsigned index = offset / 32;
    constexpr unsigned shift = offset % 32;
    uint64_t value = words[index] | (uint64_t(words[index+1]) << 32);
    if constexpr (shift)
        value = (value >> shift) | (uint64_t(words[index+2]) << (64-shift));
    return value & 0x7FFFFFFFFFFFFFFFULL;
}

static uint64_t mix(uint64_t h, uint64_t v) {
    return h * 65521 + v;
}

int main(int argc, char **argv) {
    const unsigned count = argc > 1 ? std::strtoul(argv[1], nullptr, 10) : 10000000;
    constexpr unsigned chunk = 65536;
    std::array<unsigned char, chunk * 16> data;
    FILE *file = std::fopen("../cases.bin", "rb");
    if (!file) return 1;
    VerilatedContext context;
    context.threads(BENCH_MODEL_THREADS);
    Vcatala_CalculRevenuQuotiente dut{&context};
    if (dut.threads() != BENCH_MODEL_THREADS) return 4;
    for (unsigned i = 0; i < 9; i++) dut.in_revenu[i] = 0;
    for (unsigned i = 0; i < 4; i++) {
        dut.in_deduction[i] = 0;
        dut.in_annee_revenus[i] = 0;
    }
    uint64_t hash = 17;
    unsigned processed = 0;
    while (processed < count) {
        const unsigned rows = std::min(chunk, count - processed);
        if (std::fread(data.data(), 16, rows, file) != rows) return 2;
        for (unsigned i = 0; i < rows; ++i) {
            const unsigned char *row = data.data() + i * 16;
            const uint32_t category = (uint32_t(row[14]) << 17) |
                                      (row[14] == 1 ? uint32_t(row[15]) << 5 : 0);
            dut.in_revenu[0] = u32(row);
            dut.in_revenu[4] = (uint32_t(row[12]) << 2) |
                               (row[13] ? uint32_t(u16(row+10)) << 4 : 0);
            dut.in_revenu[8] = (uint32_t(row[13]) << 4) | (category << 5);
            dut.in_deduction[0] = u32(row+4);
            dut.in_annee_revenus[0] = u16(row+8);
            dut.eval();
            if (dut.fatal) {
                std::fprintf(stderr, "unexpected fatal at row %u\n", processed + i);
                return 3;
            }
            const auto &result = dut.out_revenu_quotiente;
            const uint32_t out_category = (result[12] >> 3) & 0x1fffff;
            hash = mix(mix(mix(mix(hash, low63<0>(result)), low63<129>(result)),
                           low63<257>(result)), out_category);
        }
        processed += rows;
    }
    dut.final();
    std::fclose(file);
    std::printf("rows=%u checksum=%016llx\n", processed,
                static_cast<unsigned long long>(hash & 0x7FFFFFFFFFFFFFFFULL));
}
