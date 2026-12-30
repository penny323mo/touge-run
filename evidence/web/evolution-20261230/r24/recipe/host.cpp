// Aggregate host load only. No process names, arguments or user identifiers.
#include <chrono>
#include <cstdio>
#include <thread>
#include <mach/mach.h>

int main() {
    using namespace std::chrono;
    auto host=mach_host_self();
    host_cpu_load_info_data_t previous{};
    vm_statistics64_data_t last{};
    bool started=false;
    puts("utc_ms,idle_pct,free_pages,compressions,decompressions,swapins,swapouts,pageouts");
    for (;;) {
        host_cpu_load_info_data_t cpu{};
        mach_msg_type_number_t n=HOST_CPU_LOAD_INFO_COUNT;
        if (host_statistics(host,HOST_CPU_LOAD_INFO,reinterpret_cast<host_info_t>(&cpu),&n)!=KERN_SUCCESS) return 1;
        vm_statistics64_data_t vm{};
        n=HOST_VM_INFO64_COUNT;
        if (host_statistics64(host,HOST_VM_INFO64,reinterpret_cast<host_info64_t>(&vm),&n)!=KERN_SUCCESS) return 1;
        if (started) {
            unsigned ticks=0;
            for (int i=0;i<CPU_STATE_MAX;++i) ticks+=cpu.cpu_ticks[i]-previous.cpu_ticks[i];
            unsigned idle=cpu.cpu_ticks[CPU_STATE_IDLE]-previous.cpu_ticks[CPU_STATE_IDLE];
            printf("%lld,%.1f,%u,%llu,%llu,%llu,%llu,%llu\n",duration_cast<milliseconds>(system_clock::now().time_since_epoch()).count(),
                   100.0*idle/(ticks?ticks:1),vm.free_count,vm.compressions-last.compressions,vm.decompressions-last.decompressions,
                   vm.swapins-last.swapins,vm.swapouts-last.swapouts,vm.pageouts-last.pageouts);
            fflush(stdout);
        }
        started=true;
        previous=cpu;
        last=vm;
        std::this_thread::sleep_for(milliseconds(1000));
    }
}
