"""Run a Godot regression on a private Windows desktop, preserving real GPU output."""
import ctypes as c
from ctypes import wintypes as w
import msvcrt
import os
from pathlib import Path
import subprocess
from uuid import uuid4


class StartupInfo(c.Structure):
    _fields_ = [
        ("cb", w.DWORD), ("lpReserved", w.LPWSTR), ("lpDesktop", w.LPWSTR), ("lpTitle", w.LPWSTR),
        ("dwX", w.DWORD), ("dwY", w.DWORD), ("dwXSize", w.DWORD), ("dwYSize", w.DWORD),
        ("dwXCountChars", w.DWORD), ("dwYCountChars", w.DWORD), ("dwFillAttribute", w.DWORD),
        ("dwFlags", w.DWORD), ("wShowWindow", w.WORD), ("cbReserved2", w.WORD),
        ("lpReserved2", c.c_void_p), ("hStdInput", w.HANDLE), ("hStdOutput", w.HANDLE),
        ("hStdError", w.HANDLE),
    ]


class ProcessInfo(c.Structure):
    _fields_ = [("process", w.HANDLE), ("thread", w.HANDLE), ("pid", w.DWORD), ("tid", w.DWORD)]


def _api(dll, name, returns, *args):
    func = getattr(dll, name)
    func.restype, func.argtypes = returns, args
    return func


def _require(ok):
    if not ok:
        raise c.WinError(c.get_last_error())
    return ok


# subprocess.STARTUPINFO does not expose lpDesktop. Never switch desktops or
# substitute the interactive one when isolated creation fails.
user = c.WinDLL("user32", use_last_error=True)
kernel = c.WinDLL("kernel32", use_last_error=True)
create_desktop = _api(user, "CreateDesktopW", w.HANDLE, w.LPCWSTR, w.LPCWSTR, c.c_void_p,
                      w.DWORD, w.DWORD, c.c_void_p)
close_desktop = _api(user, "CloseDesktop", w.BOOL, w.HANDLE)
create_process = _api(kernel, "CreateProcessW", w.BOOL, w.LPCWSTR, w.LPWSTR, c.c_void_p, c.c_void_p,
                      w.BOOL, w.DWORD, c.c_void_p, w.LPCWSTR, c.POINTER(StartupInfo), c.POINTER(ProcessInfo))
close = _api(kernel, "CloseHandle", w.BOOL, w.HANDLE)
wait = _api(kernel, "WaitForSingleObject", w.DWORD, w.HANDLE, w.DWORD)
exit_code = _api(kernel, "GetExitCodeProcess", w.BOOL, w.HANDLE, c.POINTER(w.DWORD))
terminate = _api(kernel, "TerminateProcess", w.BOOL, w.HANDLE, w.UINT)


def run(cmd, cwd, log, timeout):
    exe = Path(cmd[0])
    if exe.name.lower().endswith("_console.exe"):
        # The console wrapper would start another executable. Direct output
        # from the engine is already routed to the normal per-test log file.
        exe = exe.with_name(exe.name[:-len("_console.exe")] + ".exe")
    args = [str(exe), "--audio-driver", "Dummy", *cmd[1:]]
    startup = StartupInfo()
    startup.cb = c.sizeof(startup)
    startup.lpDesktop = "DioramaQA_" + uuid4().hex
    startup.dwFlags = 0x100  # STARTF_USESTDHANDLES
    proc = ProcessInfo()
    desktop = _require(create_desktop(startup.lpDesktop, None, None, 0, 0x00C7, None))
    try:
        with open(os.devnull, "rb") as null:
            startup.hStdInput = msvcrt.get_osfhandle(null.fileno())
            startup.hStdOutput = startup.hStdError = msvcrt.get_osfhandle(log.fileno())
            os.set_handle_inheritable(startup.hStdInput, True)
            os.set_handle_inheritable(startup.hStdOutput, True)
            try:
                line = c.create_unicode_buffer(subprocess.list2cmdline(args))
                _require(create_process(None, line, None, None, True, subprocess.CREATE_NO_WINDOW,
                                        None, str(cwd), c.byref(startup), c.byref(proc)))
            finally:
                os.set_handle_inheritable(startup.hStdOutput, False)
        status = wait(proc.process, int(timeout * 1000))
        if status == 258:  # WAIT_TIMEOUT
            _require(terminate(proc.process, 1))
            wait(proc.process, 5000)
            raise subprocess.TimeoutExpired(args, timeout)
        _require(status == 0)
        code = w.DWORD()
        _require(exit_code(proc.process, c.byref(code)))
        return subprocess.CompletedProcess(args, code.value)
    finally:
        if proc.thread:
            close(proc.thread)
        if proc.process:
            close(proc.process)
        close_desktop(desktop)
