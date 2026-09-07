#include <stdio.h>
#include <string.h>
#include <sys/utsname.h>

int main(void)
{
    struct utsname system;

    if (uname(&system) != 0) {
        perror("uname");
        return 1;
    }

    printf("================================\n");
    printf("          VEYTRIX CORE\n");
    printf("================================\n\n");

    printf("OS       : Veytrix OS\n");
    printf("Kernel   : %s\n", system.release);
    printf("Arch     : %s\n", system.machine);
    printf("Hostname : %s\n", system.nodename);

    printf("\nVeytrix native C program is running.\n");
    printf("================================\n");

    return 0;
}
