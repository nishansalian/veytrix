#include <stdio.h>
#include <stdlib.h>
#include <dirent.h>
#include <ctype.h>
#include <string.h>
#include <unistd.h>

static int read_cpu_times(unsigned long long *total, unsigned long long *idle_all)
{
    FILE *file = fopen("/proc/stat", "r");
    unsigned long long user, nice, system, idle, iowait;
    unsigned long long irq, softirq, steal;

    if (!file)
        return -1;

    if (fscanf(file, "cpu %llu %llu %llu %llu %llu %llu %llu %llu",
               &user, &nice, &system, &idle,
               &iowait, &irq, &softirq, &steal) != 8) {
        fclose(file);
        return -1;
    }

    fclose(file);

    *idle_all = idle + iowait;
    *total = user + nice + system + idle + iowait + irq + softirq + steal;
    return 0;
}

static char read_proc_state(const char *pid)
{
    char path[256];
    char buf[512];
    FILE *file;
    char state = '?';

    snprintf(path, sizeof(path), "/proc/%s/stat", pid);
    file = fopen(path, "r");
    if (!file)
        return state;

    if (fgets(buf, sizeof(buf), file)) {
        char *rparen = strrchr(buf, ')');
        if (rparen && rparen[1] == ' ' && rparen[2] != '\0')
            state = rparen[2];
    }

    fclose(file);
    return state;
}

static void print_bar(const char *label, double percent)
{
    int width = 20;
    int filled = (int)((percent / 100.0) * width + 0.5);
    int i;

    if (filled < 0) filled = 0;
    if (filled > width) filled = width;

    printf("%-7s [", label);
    for (i = 0; i < width; i++)
        putchar(i < filled ? '#' : '-');
    printf("] %5.1f%%\n", percent);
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
        unsigned long used = total >= available ? (total - available) : 0;
        double mem_pct = 100.0 * ((double)used / (double)total);

        print_bar("Memory", mem_pct);
        printf("        %lu / %lu MB\n", used / 1024, total / 1024);
    }
}

int main(void)
{
    DIR *proc;
    struct dirent *entry;
    int count = 0;

    unsigned long long cpu1 = 0, idle1 = 0;
    unsigned long long cpu2 = 0, idle2 = 0;
    double cpu_usage = 0.0;

    if (read_cpu_times(&cpu1, &idle1) == 0) {
        sleep(1);
        if (read_cpu_times(&cpu2, &idle2) == 0 && cpu2 > cpu1) {
            unsigned long long total_delta = cpu2 - cpu1;
            unsigned long long idle_delta = idle2 >= idle1 ? (idle2 - idle1) : 0;
            cpu_usage = 100.0 * (1.0 - ((double)idle_delta / (double)total_delta));
        }
    }

    printf("\033[2J\033[H");

    printf("========================================\n");
    printf("        VEYTOP - PROCESS MONITOR\n");
    printf("========================================\n\n");

    print_bar("CPU", cpu_usage);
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

            char state = read_proc_state(entry->d_name);
            char state_str[2] = { state, '\0' };

            printf("%-8s %-8s %s\n",
                   entry->d_name,
                   state_str,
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
