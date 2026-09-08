#include <stdio.h>
#include <stdlib.h>
#include <dirent.h>
#include <ctype.h>
#include <string.h>
#include <unistd.h>

static unsigned long long read_cpu_total(void)
{
    FILE *file = fopen("/proc/stat", "r");
    unsigned long long user, nice, system, idle, iowait;
    unsigned long long irq, softirq, steal;

    if (!file)
        return 0;

    if (fscanf(file, "cpu %llu %llu %llu %llu %llu %llu %llu %llu",
               &user, &nice, &system, &idle,
               &iowait, &irq, &softirq, &steal) != 8) {
        fclose(file);
        return 0;
    }

    fclose(file);

    return user + nice + system + idle +
           iowait + irq + softirq + steal;
}

static unsigned long long read_cpu_idle(void)
{
    FILE *file = fopen("/proc/stat", "r");
    unsigned long long user, nice, system, idle, iowait;
    unsigned long long irq, softirq, steal;

    if (!file)
        return 0;

    if (fscanf(file, "cpu %llu %llu %llu %llu %llu %llu %llu %llu",
               &user, &nice, &system, &idle,
               &iowait, &irq, &softirq, &steal) != 8) {
        fclose(file);
        return 0;
    }

    fclose(file);

    return idle + iowait;
}

static void read_memory(void)
{
    FILE *file = fopen("/proc/meminfo", "r");
    unsigned long total = 0;
    unsigned long available = 0;
    char name[64];
    unsigned long value;
    char unit[16];

    if (!file)
        return;

    while (fscanf(file, "%63s %lu %15s", name, &value, unit) == 3) {
        if (strcmp(name, "MemTotal:") == 0)
            total = value;

        if (strcmp(name, "MemAvailable:") == 0)
            available = value;
    }

    fclose(file);

    if (total > 0) {
        unsigned long used = total - available;

        printf("Memory: %lu / %lu MB\n",
               used / 1024,
               total / 1024);
    }
}

int main(void)
{
    DIR *proc;
    struct dirent *entry;
    int count = 0;

    unsigned long long cpu1;
    unsigned long long idle1;
    unsigned long long cpu2;
    unsigned long long idle2;

    cpu1 = read_cpu_total();
    idle1 = read_cpu_idle();

    sleep(1);

    cpu2 = read_cpu_total();
    idle2 = read_cpu_idle();

    double cpu_usage = 0.0;

    unsigned long long total_delta = cpu2 - cpu1;
    unsigned long long idle_delta = idle2 - idle1;

    if (total_delta > 0)
        cpu_usage = 100.0 *
                    (1.0 - ((double)idle_delta /
                            (double)total_delta));

    printf("\033[2J\033[H");

    printf("========================================\n");
    printf("        VEYTOP - PROCESS MONITOR\n");
    printf("========================================\n\n");

    printf("CPU Usage: %.1f%%\n", cpu_usage);
    read_memory();

    printf("\n%-8s %-8s %s\n", "PID", "STATE", "COMMAND");
    printf("----------------------------------------\n");

    proc = opendir("/proc");

    if (!proc) {
        perror("veytop: cannot open /proc");
        return 1;
    }

    while ((entry = readdir(proc)) != NULL) {

        if (!isdigit((unsigned char)entry->d_name[0]))
            continue;

        char path[256];
        char command[256];

        snprintf(path, sizeof(path),
                 "/proc/%s/comm", entry->d_name);

        FILE *file = fopen(path, "r");

        if (!file)
            continue;

        if (fgets(command, sizeof(command), file)) {

            command[strcspn(command, "\n")] = '\0';

            printf("%-8s %-8s %s\n",
                   entry->d_name,
                   "RUN",
                   command);

            count++;
        }

        fclose(file);
    }

    closedir(proc);

    printf("\n----------------------------------------\n");
    printf("Processes: %d\n", count);
    printf("========================================\n");

    return 0;
}
