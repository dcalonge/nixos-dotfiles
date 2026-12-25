from __future__ import annotations

import array
import json
import os
import re
import select
import shutil
import signal
import socket
import stat
import struct
import subprocess
import sys
import tempfile

AUTH_OK_MARKER = "__QS_AUTH_OK__"
EXIT_CANCELLED = 126

ANSI_RE = re.compile(
    r"\x1b(?:\[[0-?]*[ -/]*[@-~]|\][^\x07\x1b]*(?:\x07|\x1b\\)|[()][A-Z0-9])"
)
UCRED_STRUCT = struct.Struct("iII")


def emit(line: str) -> None:
    try:
        sys.stdout.write(line + "\n")
        sys.stdout.flush()
    except BrokenPipeError:
        pass


def clean_line(raw: str) -> str:
    text = ANSI_RE.sub("", raw).rstrip("\r\n")
    if "\r" in text:
        parts = [p for p in text.split("\r") if p.strip()]
        text = parts[-1] if parts else ""
    return text.rstrip()


def stream_command(cmd: list[str], env: dict[str, str] | None = None) -> int:
    proc = subprocess.Popen(
        cmd,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        env=env,
    )
    assert proc.stdout is not None
    fd = proc.stdout.fileno()
    buf = b""
    try:
        while True:
            chunk = os.read(fd, 4096)
            if not chunk:
                break
            buf += chunk
            while b"\n" in buf:
                raw_line, buf = buf.split(b"\n", 1)
                emit(clean_line(raw_line.decode("utf-8", errors="replace")))
        if buf:
            emit(clean_line(buf.decode("utf-8", errors="replace")))
    except BaseException:
        if proc.poll() is None:
            proc.terminate()
            try:
                proc.wait(timeout=3)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait()
        raise
    finally:
        proc.stdout.close()
    return proc.wait()


def git_head(flake_dir: str) -> str | None:
    res = subprocess.run(
        ["git", "-C", flake_dir, "rev-parse", "HEAD"],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        check=False,
    )
    if res.returncode != 0:
        emit(f"error: {res.stderr.strip() or 'git rev-parse HEAD failed'}")
        return None
    return res.stdout.strip()


def recv_request(conn: socket.socket) -> tuple[dict, list[int]]:
    fds = array.array("i")
    chunks = []
    data, ancdata, _, _ = conn.recvmsg(
        65536, socket.CMSG_SPACE(3 * fds.itemsize)
    )
    for cmsg_level, cmsg_type, cmsg_data in ancdata:
        if cmsg_level == socket.SOL_SOCKET and cmsg_type == socket.SCM_RIGHTS:
            usable = len(cmsg_data) - (len(cmsg_data) % fds.itemsize)
            fds.frombytes(cmsg_data[:usable])
    if data:
        chunks.append(data)
        while part := conn.recv(65536):
            chunks.append(part)
    return json.loads(b"".join(chunks).decode("utf-8")), list(fds)


def parent_pid(pid: int) -> int | None:
    try:
        with open(f"/proc/{pid}/status", encoding="utf-8") as f:
            for line in f:
                if line.startswith("PPid:"):
                    return int(line.split()[1])
    except (OSError, ValueError):
        pass
    return None


def is_descendant(pid: int, ancestor: int) -> bool:
    seen = set()
    while pid > 1 and pid not in seen:
        if pid == ancestor:
            return True
        seen.add(pid)
        pid = parent_pid(pid) or 0
    return False


def parse_privileged_request(
    req: object, allowed_nh: str
) -> tuple[list[str], dict[str, str]] | None:
    if not isinstance(req, dict):
        return None
    argv = req.get("argv")
    if (
        not isinstance(argv, list)
        or not argv
        or not all(isinstance(a, str) for a in argv)
    ):
        return None
    if argv[0] != "env":
        return None

    envs: dict[str, str] = {}
    i = 1
    while i < len(argv) and argv[i] != allowed_nh:
        key, sep, value = argv[i].partition("=")
        if not sep or not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", key):
            return None
        envs[key] = value
        i += 1
    if len(argv) != i + 3 or argv[i] != allowed_nh:
        return None
    if argv[i + 1] != "__privileged":
        return None

    try:
        request = json.loads(argv[i + 2])
    except (TypeError, ValueError):
        return None
    if not isinstance(request, dict):
        return None
    if not isinstance(request.get("log_level"), str):
        return None
    if set(request) != {"log_level", "op"}:
        return None
    op = request.get("op")
    if not isinstance(op, dict) or set(op) != {"NixosActivate"}:
        return None
    activation = op["NixosActivate"]
    if not isinstance(activation, dict):
        return None
    if set(activation) != {
        "action",
        "switch_to_configuration",
        "system",
        "continue_on_activation_failure",
        "install_bootloader",
        "systemd_run",
        "nix_args",
    }:
        return None
    if activation.get("action") != "Switch":
        return None
    system = activation.get("system")
    switch = activation.get("switch_to_configuration")
    if not isinstance(system, str) or not isinstance(switch, str):
        return None
    expected_switch = os.path.join(system, "bin", "switch-to-configuration")
    if (
        not system.startswith("/nix/store/")
        or os.path.realpath(system) != system
        or "/../" in system
        or switch != expected_switch
        or not os.path.isdir(system)
        or not os.path.isfile(switch)
        or os.path.realpath(switch) != switch
        or not all(
            os.path.exists(os.path.join(system, p))
            for p in ("bin/switch-to-configuration", "nixos-version", "init", "sw/bin")
        )
    ):
        return None
    if not isinstance(activation.get("nix_args"), list):
        return None
    if activation["nix_args"]:
        return None
    for key in (
        "continue_on_activation_failure",
        "install_bootloader",
        "systemd_run",
    ):
        if not isinstance(activation.get(key), bool):
            return None

    child_argv = [
        allowed_nh,
        "__privileged",
        json.dumps(request, separators=(",", ":")),
    ]
    safe_env = {
        key: value
        for key, value in envs.items()
        if key in ("NIXOS_INSTALL_BOOTLOADER", "NIXOS_NO_CHECK")
    }
    return child_argv, safe_env


def run_root_broker(sock_path: str, updater_pid: int, allowed_nh: str) -> int:
    signal.signal(signal.SIGPIPE, signal.SIG_IGN)

    if os.geteuid() != 0:
        sys.stderr.write("updater-root must run as root\n")
        return 1

    pkexec_uid_raw = os.environ.get("PKEXEC_UID")
    if not pkexec_uid_raw or not pkexec_uid_raw.isdigit():
        sys.stderr.write("updater-root must be invoked via pkexec\n")
        return 1
    pkexec_uid = int(pkexec_uid_raw)

    if updater_pid <= 1:
        sys.stderr.write("invalid updater process\n")
        return 1
    try:
        proc_uid = os.stat(f"/proc/{updater_pid}").st_uid
    except OSError:
        proc_uid = None
    if proc_uid != pkexec_uid:
        sys.stderr.write("invalid updater process\n")
        return 1

    if (
        not allowed_nh.startswith("/nix/store/")
        or os.path.realpath(allowed_nh) != allowed_nh
        or not os.path.isfile(allowed_nh)
        or not os.access(allowed_nh, os.X_OK)
    ):
        sys.stderr.write("invalid nh executable\n")
        return 1

    parent_dir = os.path.dirname(os.path.abspath(sock_path))
    st = os.lstat(parent_dir)
    if (
        not stat.S_ISDIR(st.st_mode)
        or st.st_uid != pkexec_uid
        or stat.S_IMODE(st.st_mode) != 0o700
    ):
        sys.stderr.write("invalid socket directory permissions\n")
        return 1

    if os.path.lexists(sock_path):
        sys.stderr.write("socket path already exists\n")
        return 1

    srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    try:
        srv.bind(sock_path)
        os.chmod(sock_path, 0o600)
        os.chown(sock_path, pkexec_uid, -1)
        srv.listen(8)

        sys.stdout.write("READY\n")
        sys.stdout.flush()

        stdin_fd = sys.stdin.fileno()
        while True:
            rlist, _, _ = select.select([srv, stdin_fd], [], [])
            if stdin_fd in rlist and not os.read(stdin_fd, 64):
                break
            if srv in rlist:
                conn, _ = srv.accept()
                handle_elevation(conn, pkexec_uid, updater_pid, allowed_nh)
    finally:
        srv.close()
        try:
            os.unlink(sock_path)
        except OSError:
            pass
    return 0


def handle_elevation(
    conn: socket.socket,
    expected_uid: int,
    expected_pid: int,
    allowed_nh: str,
) -> None:
    fds: list[int] = []
    try:
        creds = conn.getsockopt(
            socket.SOL_SOCKET, socket.SO_PEERCRED, UCRED_STRUCT.size
        )
        peer_pid, peer_uid, _ = UCRED_STRUCT.unpack(creds)
        if peer_uid != expected_uid or not is_descendant(peer_pid, expected_pid):
            conn.sendall(
                json.dumps(
                    {"returncode": 1, "error": "unauthorized elevation request"}
                ).encode("utf-8")
            )
            return

        req, fds = recv_request(conn)
        if not isinstance(req, dict) or len(fds) != 3:
            conn.sendall(
                json.dumps(
                    {"returncode": 1, "error": "unsupported elevation request"}
                ).encode("utf-8")
            )
            return

        parsed = parse_privileged_request(req, allowed_nh)
        if parsed is None:
            conn.sendall(
                json.dumps(
                    {"returncode": 1, "error": "unsupported elevation request"}
                ).encode("utf-8")
            )
            return
        child_argv, child_env_overrides = parsed
        env = {
            "PATH": "/run/current-system/sw/bin:/run/wrappers/bin",
            "HOME": "/root",
            "USER": "root",
            "LOGNAME": "root",
        }
        env.update(child_env_overrides)

        rc = subprocess.Popen(
            child_argv,
            cwd="/",
            env=env,
            stdin=fds[0],
            stdout=fds[1],
            stderr=fds[2],
            close_fds=True,
        ).wait()
        try:
            conn.sendall(json.dumps({"returncode": rc}).encode("utf-8"))
        except OSError:
            pass
    except Exception as exc:
        try:
            conn.sendall(
                json.dumps({"returncode": 1, "error": str(exc)}).encode("utf-8")
            )
        except OSError:
            pass
    finally:
        for fd in fds:
            try:
                os.close(fd)
            except OSError:
                pass
        conn.close()


def run_elevate_client(sock_path: str, argv: list[str]) -> int:
    if not argv:
        return 1
    body = json.dumps({"argv": argv}).encode("utf-8")
    fds = array.array("i", [0, 1, 2])

    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
        sock.connect(sock_path)
        sent = sock.sendmsg([body], [(socket.SOL_SOCKET, socket.SCM_RIGHTS, fds)])
        if sent < len(body):
            sock.sendall(body[sent:])
        sock.shutdown(socket.SHUT_WR)
        chunks = []
        while part := sock.recv(4096):
            chunks.append(part)
        if not chunks:
            return 1
        resp = json.loads(b"".join(chunks).decode("utf-8"))
        if resp.get("error"):
            sys.stderr.write(f"updater elevation error: {resp['error']}\n")
        return int(resp.get("returncode", 1))


def run_update(flake_dir: str, updater_root: str, nh_exe: str) -> int:
    signal.signal(signal.SIGPIPE, signal.SIG_IGN)
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(143))

    nh_path = os.path.realpath(nh_exe)
    if (
        not nh_path.startswith("/nix/store/")
        or not os.path.isfile(nh_path)
        or not os.access(nh_path, os.X_OK)
    ):
        emit("error: invalid nh executable")
        return 1

    dirty = subprocess.run(
        ["git", "-C", flake_dir, "status", "--porcelain", "--untracked-files=no"],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        check=False,
    )
    if dirty.returncode != 0:
        emit(f"error: {dirty.stderr.strip() or 'git status failed'}")
        return 1
    if dirty.stdout.strip():
        emit("error: repository has uncommitted changes; commit or stash them first")
        return 1

    pkexec = (
        "/run/wrappers/bin/pkexec"
        if os.path.exists("/run/wrappers/bin/pkexec")
        else (shutil.which("pkexec") or "pkexec")
    )

    with tempfile.TemporaryDirectory(prefix="qs-updater-") as tmpdir:
        sock_path = os.path.join(tmpdir, "root.sock")
        shim_path = os.path.join(tmpdir, "elevate")
        root_proc = subprocess.Popen(
            [
                pkexec,
                updater_root,
                sock_path,
                str(os.getpid()),
            ],
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
        )
        assert root_proc.stdin is not None and root_proc.stdout is not None
        try:
            ready = root_proc.stdout.readline().decode("utf-8", errors="replace").strip()
            if ready != "READY":
                err = (
                    root_proc.stderr.read().decode("utf-8", errors="replace").strip()
                    if root_proc.stderr
                    else ""
                )
                rc = root_proc.wait()
                if rc in (126, 127):
                    return EXIT_CANCELLED
                if err:
                    emit(err)
                return rc or 1

            emit(AUTH_OK_MARKER)

            shim = (
                f"#!{sys.executable}\n"
                "import os, sys\n"
                f"os.execv({sys.executable!r}, "
                f"[{sys.executable!r}, '-u', {os.path.abspath(__file__)!r}, "
                f"'--elevate', {sock_path!r}, '--', *sys.argv[1:]])\n"
            )
            fd = os.open(shim_path, os.O_CREAT | os.O_WRONLY | os.O_EXCL, 0o700)
            try:
                os.write(fd, shim.encode("utf-8"))
            finally:
                os.close(fd)

            emit("==> Checking repository…")
            git_env = os.environ.copy()
            git_env["GIT_TERMINAL_PROMPT"] = "0"
            git_env.setdefault("GIT_SSH_COMMAND", "ssh -o BatchMode=yes")

            before = git_head(flake_dir)
            if before is None:
                return 1

            for step, args in (
                ("git fetch", ["fetch", "--quiet"]),
                (
                    "git merge --ff-only",
                    ["merge", "--ff-only", "--quiet", "@{upstream}"],
                ),
            ):
                rc = stream_command(["git", "-C", flake_dir, *args], env=git_env)
                if rc != 0:
                    if step == "git merge --ff-only":
                        emit(
                            "error: cannot fast-forward to upstream "
                            "(local branch diverged or files would be overwritten)"
                        )
                    else:
                        emit(f"error: {step} failed")
                    return rc

            after = git_head(flake_dir)
            if after is None:
                return 1

            if before != after:
                emit("==> Running nh os switch…")
                nh_env = os.environ.copy()
                nh_env["NO_COLOR"] = "1"
                nh_env["TERM"] = "dumb"
                rc = stream_command(
                    [
                        nh_path,
                        "--elevation-strategy",
                        shim_path,
                        "os",
                        "switch",
                        flake_dir,
                    ],
                    env=nh_env,
                )
                if rc != 0:
                    emit(f"error: nh os switch failed (exit {rc})")
                    return rc
            else:
                emit("Nothing new on GitHub.")

            if shutil.which("flatpak"):
                emit("==> Checking Flatpak updates…")
                res = subprocess.run(
                    ["flatpak", "remote-ls", "--updates", "--columns=application"],
                    stdout=subprocess.PIPE,
                    stderr=subprocess.DEVNULL,
                    text=True,
                    check=False,
                )
                if res.stdout.strip():
                    emit("==> Updating Flatpaks…")
                    rc = stream_command(["flatpak", "update", "-y"])
                    if rc != 0:
                        emit(f"error: flatpak update failed (exit {rc})")
                        return rc
                else:
                    emit("No Flatpak updates.")

            emit("==> Update complete")
            return 0
        finally:
            try:
                root_proc.stdin.close()
            except OSError:
                pass
            try:
                root_proc.wait(timeout=3)
            except subprocess.TimeoutExpired:
                try:
                    root_proc.terminate()
                    root_proc.wait(timeout=2)
                except (OSError, subprocess.TimeoutExpired):
                    try:
                        root_proc.kill()
                    except OSError:
                        pass


def main() -> int:
    args = sys.argv[1:]
    if len(args) == 4 and args[0] == "--root":
        nh_path = os.path.realpath(args[1])
        if (
            not nh_path.startswith("/nix/store/")
            or not os.path.isfile(nh_path)
            or not os.access(nh_path, os.X_OK)
        ):
            sys.stderr.write("invalid nh executable\n")
            return 1
        try:
            updater_pid = int(args[3])
        except ValueError:
            sys.stderr.write("invalid updater pid\n")
            return 1
        return run_root_broker(args[2], updater_pid, nh_path)
    if len(args) >= 3 and args[0] == "--elevate" and args[2] == "--":
        return run_elevate_client(args[1], args[3:])
    if len(args) == 3:
        return run_update(args[0], args[1], args[2])
    sys.stderr.write("usage: updater <flake_dir> <updater_root> <nh>\n")
    return 2


if __name__ == "__main__":
    sys.exit(main())
