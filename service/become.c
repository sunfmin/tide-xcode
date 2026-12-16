// The service of a newer tide-xcode in this one's place (keeper.mbt): the
// same process, so its endpoints, whose parent it is, run on until the new
// one has its own.
#include <fcntl.h>
#include <signal.h>
#include <stdint.h>
#include <sys/wait.h>
#include <unistd.h>

// Runs `exe service run` as this process: returns only when it cannot. What
// this one had open is closed, and no signal it blocked stays so.
void tide_xcode_become(const char *exe) {
  int most = getdtablesize();
  for (int fd = 3; fd < most; fd++) {
    int flags = fcntl(fd, F_GETFD);
    if (flags >= 0) fcntl(fd, F_SETFD, flags | FD_CLOEXEC);
  }
  sigset_t none;
  sigemptyset(&none);
  sigprocmask(SIG_SETMASK, &none, NULL);
  char *args[] = {(char *)exe, "service", "run", NULL};
  execv(exe, args);
}

// Whether the process `pid` runs and is this user's. One that ended as a
// child of this process, which the tide-xcode before it started, is gone once
// waited for.
int32_t tide_xcode_runs(int32_t pid) {
  waitpid(pid, NULL, WNOHANG);
  return kill(pid, 0) == 0;
}
