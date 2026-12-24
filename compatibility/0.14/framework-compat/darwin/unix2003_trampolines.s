/* PureDarwin libSystem exports unversioned POSIX names.
 * Clang still emits $UNIX2003 references for many libc calls.
 * Extra trampolines can be generated at link time from undefined symbols.
 */
.text
.macro UNIX2003 name
.globl "_\name\()$UNIX2003"
"_\name\()$UNIX2003":
    jmp _\name
.endm

UNIX2003 close
UNIX2003 confstr
UNIX2003 fchmod
UNIX2003 fcntl
UNIX2003 fsync
UNIX2003 mmap
UNIX2003 munmap
UNIX2003 nanosleep
UNIX2003 open
UNIX2003 pread
UNIX2003 pwrite
UNIX2003 read
UNIX2003 write
UNIX2003 pthread_join
UNIX2003 pthread_mutexattr_destroy
UNIX2003 pthread_mutexattr_init
UNIX2003 pthread_cond_timedwait
UNIX2003 chmod
UNIX2003 getcwd
UNIX2003 lseek
UNIX2003 select
UNIX2003 stat
UNIX2003 fstat
UNIX2003 lstat
UNIX2003 strerror
UNIX2003 strtod
UNIX2003 fopen
UNIX2003 fclose
UNIX2003 fread
UNIX2003 fwrite
UNIX2003 fflush
UNIX2003 fseek
UNIX2003 ftell
UNIX2003 getenv
UNIX2003 realpath
UNIX2003 socket
UNIX2003 connect
UNIX2003 send
UNIX2003 recv
UNIX2003 bind
UNIX2003 listen
UNIX2003 accept
UNIX2003 setsockopt
UNIX2003 getsockopt
UNIX2003 getaddrinfo
UNIX2003 freeaddrinfo
UNIX2003 poll
UNIX2003 unlink
UNIX2003 mkdir
UNIX2003 access
UNIX2003 rename
UNIX2003 gettimeofday
UNIX2003 dlopen
UNIX2003 dlsym
UNIX2003 dlclose
UNIX2003 dlerror
