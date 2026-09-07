#include <stdio.h>
#include <stdlib.h>
#include <dirent.h>
#include <ctype.h>
#include <string.h>

int main(void)
{
    DIR *proc;
    struct dirent *entry;
    int count = 0;

    printf("\n");
    printf("========================================\n");
    printf("        VEYTOP - PROCESS MONITOR\n");
    printf("========================================\n\n");

    printf("%-8s %s\n", "PID", "COMMAND");
    printf("----------------------------------------\n");

    proc = opendir("/proc");

    if (!proc) {
        perror("veytop: cannot open /proc");
        return 1;
    }

    while ((entry = readdir(proc)) != NULL) {

        /* Only process directories with numeric names */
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

            /* Remove newline */
            command[strcspn(command, "\n")] = '\0';

            /*
             * Ignore kernel threads.
             * Kernel threads normally have names surrounded
             * by brackets in /proc/<pid>/stat, but /comm itself
             * doesn't show brackets. Instead, skip common
             * kernel-thread prefixes.
             */

            if (strncmp(command, "kworker", 7) == 0 ||
                strncmp(command, "rcu", 3) == 0 ||
                strncmp(command, "ksoftirqd", 9) == 0 ||
                strncmp(command, "migration", 9) == 0 ||
                strncmp(command, "cpuhp", 5) == 0 ||
                strncmp(command, "kdevtmpfs", 9) == 0 ||
                strncmp(command, "oom_reaper", 10) == 0 ||
                strncmp(command, "kswapd", 6) == 0 ||
                strncmp(command, "kcompactd", 9) == 0)
            {
                fclose(file);
                continue;
            }

            printf("%-8s %s\n", entry->d_name, command);
            count++;
        }

        fclose(file);
    }

    closedir(proc);

    printf("\n========================================\n");
    printf("Processes: %d\n", count);
    printf("========================================\n\n");

    return 0;
}
