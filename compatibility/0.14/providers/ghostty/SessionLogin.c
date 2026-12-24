/* Same-account terminal sessions for macOS Ghostty (login [-q] -flp user cmd...) AND PureDarwin console (login [-f] [user]). */
#include <pwd.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

int main(int argc, char *argv[])
{
    int index = 1;
    while (index < argc && argv[index][0] == '-' && argv[index][1] != '\0') {
        const char *opt = argv[index] + 1;
        int valid = 1;
        for (const char *p = opt; *p; ++p) {
            if (*p != 'q' && *p != 'f' && *p != 'l' && *p != 'p' && *p != 'h') { valid = 0; break; }
        }
        if (!valid) break;
        if (strcmp(argv[index], "-h") == 0 && index + 1 < argc) index += 2;
        else ++index;
    }

    uid_t user = getuid();
    char storage[16384];
    struct passwd record;
    struct passwd *entry = NULL;
    if (getpwuid_r(user, &record, storage, sizeof(storage), &entry) != 0 || entry == NULL) {
        fputs("login: unable to resolve current user\n", stderr);
        return 77;
    }

    const char *account = (index < argc) ? argv[index++] : entry->pw_name;
    if (user != geteuid() || getgid() != getegid()) {
        fputs("login: a same-account session is required\n", stderr);
        return 77;
    }
    if (strcmp(account, entry->pw_name) != 0) {
        struct passwd *named = NULL;
        if (getpwnam_r(account, &record, storage, sizeof(storage), &named) == 0 && named && named->pw_uid == user) {
            entry = named;
        } else {
            fputs("login: the account must match the current process\n", stderr);
            return 77;
        }
    }

    const char *home = (entry->pw_dir && entry->pw_dir[0] == '/') ? entry->pw_dir : "/var/root";
    const char *shell = (entry->pw_shell && entry->pw_shell[0] == '/') ? entry->pw_shell : "/bin/sh";
    if (setenv("LOGNAME", entry->pw_name, 1) != 0 || setenv("USER", entry->pw_name, 1) != 0 ||
        setenv("HOME", home, 1) != 0 || setenv("SHELL", shell, 1) != 0) {
        perror("login: setenv");
        return 71;
    }

    if (index < argc) {
        char **command = argv + index;
        execvp(command[0], command);
        perror(command[0]);
        return 126;
    }
    char *shell_argv[2] = { (char *)shell, NULL };
    execv(shell, shell_argv);
    perror(shell);
    return 126;
}
