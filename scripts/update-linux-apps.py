#!/usr/bin/env python3
"""Install or update Linux desktop apps into ~/.local/opt via mise.

Supported apps:
  - podman  : Podman Desktop (GitHub Releases .tar.gz)
  - claude  : Claude Desktop (Anthropic official APT repo .deb + SHA256)
  - chatgpt : ChatGPT Desktop (OpenAI official latest .deb + ETag)
"""

import argparse
import hashlib
import json
import os
import re
import shutil
import stat
import struct
import subprocess
import sys
import tempfile
import urllib.request
from pathlib import Path

HOME = Path.home()
OPT_DIR = HOME / ".local" / "opt"
BIN_DIR = HOME / ".local" / "bin"
APP_DIR = HOME / ".local" / "share" / "applications"
ICON_DIR = HOME / ".local" / "share" / "icons" / "hicolor"

CLAUDE_APT_BASE = "https://downloads.claude.ai/claude-desktop/apt/stable"
CHATGPT_DEB_URL = "https://persistent.oaistatic.com/codex-app-prod/linux/deb/latest/chatgpt_amd64.deb"
PODMAN_API_URL = "https://api.github.com/repos/podman-desktop/podman-desktop/releases/latest"
USER_AGENT = "dotfiles-update-linux-apps/1.0"


def http_get_bytes(url: str) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=30) as resp:
        return resp.read()


def http_head(url: str) -> dict[str, str]:
    req = urllib.request.Request(url, method="HEAD", headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=30) as resp:
        return {k.lower(): v for k, v in resp.headers.items()}


def download_file(url: str, dest: Path, expected_sha256: str | None = None) -> None:
    print(f"  downloading {url}")
    subprocess.run(["curl", "-fL", "--progress-bar", "-o", str(dest), url], check=True)
    if expected_sha256:
        h = hashlib.sha256()
        with dest.open("rb") as f:
            for chunk in iter(lambda: f.read(1024 * 1024), b""):
                h.update(chunk)
        actual = h.hexdigest()
        if actual.lower() != expected_sha256.lower():
            raise RuntimeError(f"SHA256 mismatch: expected {expected_sha256}, got {actual}")
        print(f"  verified sha256 ({actual[:12]}...)")


def read_version(app_dir: Path) -> str:
    vf = app_dir / ".version"
    return vf.read_text(encoding="utf-8").strip() if vf.is_file() else ""


def write_version(app_dir: Path, ver: str) -> None:
    (app_dir / ".version").write_text(ver + "\n", encoding="utf-8")


def atomic_replace_dir(src: Path, dest: Path) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    backup = dest.with_name(dest.name + ".old")
    if backup.exists():
        shutil.rmtree(backup)
    if dest.exists():
        dest.rename(backup)
    try:
        shutil.move(str(src), str(dest))
    except Exception:
        if backup.exists() and not dest.exists():
            backup.rename(dest)
        raise
    if backup.exists():
        shutil.rmtree(backup)


def extract_deb(deb_path: Path, out_dir: Path) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as ar_tmp:
        subprocess.run(["ar", "x", str(deb_path)], cwd=ar_tmp, check=True)
        data_tars = sorted(Path(ar_tmp).glob("data.tar*"))
        if not data_tars:
            raise RuntimeError(f"No data.tar.* found inside {deb_path}")
        subprocess.run(["bsdtar", "-xf", str(data_tars[0]), "-C", str(out_dir)], check=True)


def install_wrapper(bin_name: str, target_exec: Path, extra_args: list[str]) -> Path:
    BIN_DIR.mkdir(parents=True, exist_ok=True)
    wrapper = BIN_DIR / bin_name
    args_str = " ".join(extra_args)
    content = (
        "#!/usr/bin/env bash\n"
        f'exec "{target_exec}" {args_str} "$@"\n'
    )
    if wrapper.is_symlink() or wrapper.exists():
        wrapper.unlink()
    wrapper.write_text(content, encoding="utf-8")
    wrapper.chmod(wrapper.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)
    return wrapper


def copy_icons_from_root(root: Path, fallback_icon_name: str) -> None:
    # Copy any standard hicolor icons from usr/share/icons/hicolor
    src_hicolor = root / "usr" / "share" / "icons" / "hicolor"
    copied = False
    if src_hicolor.is_dir():
        for icon in src_hicolor.rglob("*"):
            if icon.is_file():
                rel = icon.relative_to(src_hicolor)
                dst = ICON_DIR / rel
                dst.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(icon, dst)
                copied = True
    # Also copy pixmaps if present
    src_pixmaps = root / "usr" / "share" / "pixmaps"
    if src_pixmaps.is_dir():
        for icon in src_pixmaps.iterdir():
            if icon.is_file() and icon.suffix.lower() in {".png", ".svg"}:
                dst = ICON_DIR / "256x256" / "apps" / icon.name
                dst.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(icon, dst)
                copied = True
    if not copied:
        # Fallback: look for a large PNG icon anywhere inside the unpacked package
        candidates = sorted(
            [p for p in root.rglob("*.png") if "icon" in p.name.lower() or fallback_icon_name in p.name.lower()],
            key=lambda p: p.stat().st_size,
            reverse=True,
        )
        if candidates:
            dst = ICON_DIR / "256x256" / "apps" / f"{fallback_icon_name}.png"
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(candidates[0], dst)


def find_main_binary(root: Path, preferred_names: list[str]) -> Path:
    # 1. Check usr/bin symlinks or binaries
    usr_bin = root / "usr" / "bin"
    if usr_bin.is_dir():
        for name in preferred_names:
            cand = usr_bin / name
            if cand.exists() or cand.is_symlink():
                if cand.is_symlink():
                    link = os.readlink(cand)
                    if link.startswith("/"):
                        resolved = root / link.lstrip("/")
                    else:
                        resolved = (cand.parent / link).resolve()
                    if resolved.is_file():
                        return resolved
                elif cand.is_file():
                    return cand
    # 2. Search common app directories (opt/, usr/lib/, usr/share/)
    for base in (root / "opt", root / "usr" / "lib", root / "usr" / "share"):
        if not base.is_dir():
            continue
        for name in preferred_names:
            for p in base.rglob(name):
                if p.is_file() and os.access(p, os.X_OK):
                    return p
    raise RuntimeError(f"Could not find executable {preferred_names} under {root}")


def install_desktop_from_deb(
    root: Path,
    desktop_filename: str,
    wrapper_path: Path,
    default_name: str,
    default_comment: str,
    default_icon: str,
    default_wmclass: str,
    default_categories: str,
) -> None:
    APP_DIR.mkdir(parents=True, exist_ok=True)
    src_apps = root / "usr" / "share" / "applications"
    src_desktop = None
    if src_apps.is_dir():
        found = sorted(src_apps.glob("*.desktop"))
        if found:
            src_desktop = found[0]

    if src_desktop:
        lines = src_desktop.read_text(encoding="utf-8", errors="replace").splitlines()
        out = []
        has_startup = False
        for line in lines:
            if line.startswith("Exec="):
                rest = line[len("Exec="):].strip()
                parts = rest.split(None, 1)
                trailing = f" {parts[1]}" if len(parts) > 1 else ""
                out.append(f"Exec={wrapper_path}{trailing}")
            elif line.startswith("TryExec="):
                out.append(f"TryExec={wrapper_path}")
            elif line.startswith("MimeType="):
                cleaned = re.sub(r"x-scheme-handler/https?;?", "", line)
                out.append(cleaned)
            else:
                if line.startswith("StartupWMClass="):
                    has_startup = True
                out.append(line)
        if not has_startup:
            out.append(f"StartupWMClass={default_wmclass}")
        content = "\n".join(out) + "\n"
    else:
        content = (
            "[Desktop Entry]\n"
            f"Name={default_name}\n"
            f"Comment={default_comment}\n"
            f"Exec={wrapper_path} %U\n"
            f"Icon={default_icon}\n"
            "Terminal=false\n"
            "Type=Application\n"
            f"Categories={default_categories}\n"
            f"StartupWMClass={default_wmclass}\n"
        )

    (APP_DIR / desktop_filename).write_text(content, encoding="utf-8")


def extract_podman_icon_from_asar(asar_path: Path, out_png: Path) -> None:
    if not asar_path.is_file():
        return
    with asar_path.open("rb") as f:
        _pad, _hdr_size, _pad2, json_len = struct.unpack("<IIII", f.read(16))
        header = json.loads(f.read(json_len).decode("utf-8"))
        data_offset = 16 + ((json_len + 3) & ~3)

        def walk(node: dict, prefix: str = "") -> list[tuple[str, int, int]]:
            hits = []
            for k, v in node.get("files", {}).items():
                p = f"{prefix}/{k}" if prefix else k
                if "files" in v:
                    hits.extend(walk(v, p))
                elif p.endswith(".png") and "icon" in p.lower() and "offset" in v:
                    hits.append((p, int(v["offset"]), int(v["size"])))
            return hits

        hits = walk(header)
        preferred = [h for h in hits if "512x512" in h[0] or "256x256" in h[0] or h[0].endswith("icon.png")]
        pick = max(preferred or hits, key=lambda h: h[2], default=None)
        if pick:
            f.seek(data_offset + pick[1])
            out_png.parent.mkdir(parents=True, exist_ok=True)
            out_png.write_bytes(f.read(pick[2]))


def update_podman(force: bool) -> bool:
    print("==> Podman Desktop")
    dest = OPT_DIR / "podman-desktop"
    release = json.loads(http_get_bytes(PODMAN_API_URL).decode("utf-8"))
    tag = release["tag_name"]
    asset = next(
        (a for a in release.get("assets", []) if a["name"].endswith("-x64.tar.gz") or (a["name"].endswith(".tar.gz") and "arm" not in a["name"])),
        None,
    )
    if not asset:
        raise RuntimeError(f"No Linux x64 tar.gz found for Podman Desktop {tag}")

    current = read_version(dest)
    if not force and current == tag and (dest / "podman-desktop").is_file():
        print(f"  up to date ({tag})")
        return False

    print(f"  updating {current or 'none'} -> {tag}")
    with tempfile.TemporaryDirectory() as tmp:
        tmp_path = Path(tmp)
        tarball = tmp_path / asset["name"]
        download_file(asset["browser_download_url"], tarball)
        unpack = tmp_path / "unpack"
        unpack.mkdir()
        subprocess.run(["tar", "-xzf", str(tarball), "-C", str(unpack)], check=True)
        entries = list(unpack.iterdir())
        app_root = entries[0] if len(entries) == 1 and entries[0].is_dir() else unpack
        write_version(app_root, tag)
        atomic_replace_dir(app_root, dest)

    wrapper = install_wrapper("podman-desktop", dest / "podman-desktop", ["--ozone-platform-hint=auto", "--password-store=gnome-libsecret"])
    extract_podman_icon_from_asar(
        dest / "resources" / "app.asar",
        ICON_DIR / "256x256" / "apps" / "podman-desktop.png",
    )
    APP_DIR.mkdir(parents=True, exist_ok=True)
    (APP_DIR / "podman-desktop.desktop").write_text(
        "[Desktop Entry]\n"
        "Name=Podman Desktop\n"
        "Comment=Graphical tool for developing on containers and Kubernetes\n"
        f"Exec={wrapper} %U\n"
        "Icon=podman-desktop\n"
        "Terminal=false\n"
        "Type=Application\n"
        "Categories=Development;System;\n"
        "StartupWMClass=Podman Desktop\n",
        encoding="utf-8",
    )
    print(f"  installed Podman Desktop {tag}")
    return True


def parse_semver_key(ver: str) -> tuple[int, ...]:
    return tuple(int(x) for x in re.findall(r"\d+", ver))


def update_claude(force: bool) -> bool:
    print("==> Claude Desktop")
    dest = OPT_DIR / "claude-desktop"
    packages_raw = http_get_bytes(f"{CLAUDE_APT_BASE}/dists/stable/main/binary-amd64/Packages").decode("utf-8")

    stanzas = []
    for block in packages_raw.strip().split("\n\n"):
        rec: dict[str, str] = {}
        for line in block.splitlines():
            if ": " in line:
                k, v = line.split(": ", 1)
                rec[k.strip()] = v.strip()
        if rec.get("Package") == "claude-desktop" and "Version" in rec and "Filename" in rec:
            stanzas.append(rec)

    if not stanzas:
        raise RuntimeError("No claude-desktop entries found in Anthropic APT Packages index")

    latest = max(stanzas, key=lambda r: parse_semver_key(r["Version"]))
    ver = latest["Version"]
    deb_url = f"{CLAUDE_APT_BASE}/{latest['Filename'].lstrip('/')}"
    sha256 = latest.get("SHA256")

    current = read_version(dest)
    if not force and current == ver and dest.is_dir():
        print(f"  up to date ({ver})")
        return False

    print(f"  updating {current or 'none'} -> {ver}")
    with tempfile.TemporaryDirectory() as tmp:
        tmp_path = Path(tmp)
        deb_file = tmp_path / Path(latest["Filename"]).name
        download_file(deb_url, deb_file, expected_sha256=sha256)
        unpacked = tmp_path / "root"
        extract_deb(deb_file, unpacked)
        write_version(unpacked, ver)
        atomic_replace_dir(unpacked, dest)

    binary = find_main_binary(dest, ["claude-desktop", "claude"])
    wrapper = install_wrapper("claude-desktop", binary, ["--ozone-platform-hint=auto", "--password-store=gnome-libsecret"])
    copy_icons_from_root(dest, "claude-desktop")
    install_desktop_from_deb(
        dest,
        "claude-desktop.desktop",
        wrapper,
        default_name="Claude",
        default_comment="Claude Desktop",
        default_icon="claude-desktop",
        default_wmclass="Claude",
        default_categories="Network;Utility;Development;",
    )
    print(f"  installed Claude Desktop {ver}")
    return True


def update_chatgpt(force: bool) -> bool:
    print("==> ChatGPT Desktop")
    dest = OPT_DIR / "chatgpt-desktop"
    headers = http_head(CHATGPT_DEB_URL)
    ver = headers.get("etag", "").strip('"') or f"{headers.get('last-modified', '')}:{headers.get('content-length', '')}"
    if not ver:
        raise RuntimeError("Could not determine remote ETag/version for ChatGPT Desktop")

    current = read_version(dest)
    if not force and current == ver and dest.is_dir():
        print(f"  up to date ({ver})")
        return False

    print(f"  updating {current or 'none'} -> {ver}")
    with tempfile.TemporaryDirectory() as tmp:
        tmp_path = Path(tmp)
        deb_file = tmp_path / "chatgpt_amd64.deb"
        download_file(CHATGPT_DEB_URL, deb_file)
        unpacked = tmp_path / "root"
        extract_deb(deb_file, unpacked)
        write_version(unpacked, ver)
        atomic_replace_dir(unpacked, dest)

    binary = find_main_binary(dest, ["chatgpt", "ChatGPT", "codex"])
    wrapper = install_wrapper("chatgpt-desktop", binary, ["--ozone-platform-hint=auto", "--password-store=gnome-libsecret"])
    copy_icons_from_root(dest, "chatgpt")
    install_desktop_from_deb(
        dest,
        "chatgpt-desktop.desktop",
        wrapper,
        default_name="ChatGPT",
        default_comment="ChatGPT Desktop",
        default_icon="chatgpt",
        default_wmclass="ChatGPT",
        default_categories="Network;Utility;Development;",
    )
    print(f"  installed ChatGPT Desktop ({ver})")
    return True


def refresh_desktop_caches() -> None:
    if shutil.which("update-desktop-database"):
        subprocess.run(["update-desktop-database", str(APP_DIR)], check=False)
    if shutil.which("gtk-update-icon-cache") and (ICON_DIR / "index.theme").is_file():
        subprocess.run(["gtk-update-icon-cache", "-f", "-t", str(ICON_DIR)], check=False)


def main() -> int:
    if sys.platform != "linux":
        print("Skipping Linux-only desktop apps task")
        return 0
    parser = argparse.ArgumentParser(description="Install/update Linux desktop apps in ~/.local/opt")
    parser.add_argument("apps", nargs="*", choices=["podman", "claude", "chatgpt"], help="Specific apps to update (default: all)")
    parser.add_argument("--force", action="store_true", help="Reinstall even if already up to date")
    args = parser.parse_args()

    targets = args.apps or ["podman", "claude", "chatgpt"]
    handlers = {
        "podman": update_podman,
        "claude": update_claude,
        "chatgpt": update_chatgpt,
    }

    changed = False
    for name in targets:
        if handlers[name](args.force):
            changed = True

    if changed:
        refresh_desktop_caches()
    return 0


if __name__ == "__main__":
    sys.exit(main())
