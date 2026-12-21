// This process and the others it stands to, as the service package asks of
// the host: its id, its parent, its user, a signal to another, whether one
// runs, and a newer tide-xcode's service in its place (keeper.mbt). POSIX
// hosts answer through their calls; Windows, which has none of them, through
// its own, and there `tide_xcode_become` starts nothing, so the service runs
// on as it does when the newer one cannot start.
#include <stdint.h>

#ifdef _WIN32
#include <windows.h>
#include <tlhelp32.h>

int32_t tide_xcode_pid(void) { return (int32_t)GetCurrentProcessId(); }

int32_t tide_xcode_runs(int32_t pid) {
  HANDLE p = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, (DWORD)pid);
  if (p == NULL) return 0;
  DWORD code = 0;
  int32_t running = GetExitCodeProcess(p, &code) && code == STILL_ACTIVE;
  CloseHandle(p);
  return running;
}

// The parent's id while it runs, 1 once it has ended, as on POSIX.
int32_t tide_xcode_parent(void) {
  DWORD self = GetCurrentProcessId();
  DWORD parent = 0;
  HANDLE all = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if (all != INVALID_HANDLE_VALUE) {
    PROCESSENTRY32 entry;
    entry.dwSize = sizeof(entry);
    for (BOOL more = Process32First(all, &entry); more;
         more = Process32Next(all, &entry)) {
      if (entry.th32ProcessID == self) {
        parent = entry.th32ParentProcessID;
        break;
      }
    }
    CloseHandle(all);
  }
  return parent != 0 && tide_xcode_runs((int32_t)parent) ? (int32_t)parent : 1;
}

// No user ids: launchd's domain, which asks for one, is macOS's.
int32_t tide_xcode_uid(void) { return 0; }

// Signal 0 asks whether `pid` is there; any other ends it.
int32_t tide_xcode_kill(int32_t pid, int32_t sig) {
  if (sig == 0) return tide_xcode_runs(pid) ? 0 : -1;
  HANDLE p = OpenProcess(PROCESS_TERMINATE, FALSE, (DWORD)pid);
  if (p == NULL) return -1;
  BOOL ended = TerminateProcess(p, 1);
  CloseHandle(p);
  return ended ? 0 : -1;
}

void tide_xcode_become(const char *exe) { (void)exe; }

#else
#include <fcntl.h>
#include <signal.h>
#include <sys/wait.h>
#include <unistd.h>

int32_t tide_xcode_pid(void) { return (int32_t)getpid(); }

// The process that started this one; 1 once that has ended.
int32_t tide_xcode_parent(void) { return (int32_t)getppid(); }

int32_t tide_xcode_uid(void) { return (int32_t)getuid(); }

int32_t tide_xcode_kill(int32_t pid, int32_t sig) { return kill(pid, sig); }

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
#endif
