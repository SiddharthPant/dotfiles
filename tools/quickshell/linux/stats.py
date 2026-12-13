"""Sample /proc once per request. Walk processes only while the popup is open."""

import json
import os
import sys
import time
from pathlib import Path


def default_route():
    # A VPN's split default (/1) takes precedence over a regular default.
    with open("/proc/net/route") as routes:
        best = min(((mask == "00000000", int(metric), iface)
                    for iface, dst, _, _, _, _, metric, mask, *_ in map(str.split, routes)
                    if dst == "00000000" and mask in ("00000080", "00000000")), default=None)
    if best:
        return best[2]
    try:
        with open("/proc/net/ipv6_route") as routes:
            return min(((int(r[5], 16), r[-1]) for r in map(str.split, routes)
                        if r[1] == "00" and r[-1] != "lo" and r[5] != "ffffffff"),
                       default=(0, ""))[1]
    except FileNotFoundError:
        return ""


def network():
    iface = default_route()
    with open("/proc/net/dev") as devices:
        for line in devices:
            name, _, data = line.partition(":")
            if iface and name.strip() == iface:
                counters = data.split()
                return iface, int(counters[0]), int(counters[8])
    return "", 0, 0


def process_usage(previous, delta, memory):
    current, rows = {}, []
    page_kb = os.sysconf("SC_PAGE_SIZE") // 1024
    mine = str(os.getpid())
    for pid in os.listdir("/proc"):
        if not pid.isdigit() or pid == mine:
            continue
        try:
            stat = Path("/proc", pid, "stat").read_text(errors="replace")
        except OSError:
            continue  # The process exited during the scan.
        name, _, data = stat.rpartition(")")
        fields = data.split()
        key = pid, fields[19]  # Start time distinguishes reused PIDs.
        ticks = current[key] = int(fields[11]) + int(fields[12])
        cpu = min(100, 100 * max(0, ticks - previous.get(key, ticks)) / max(1, delta))
        mem = 100 * int(fields[21]) * page_kb / memory
        rows.append((cpu, mem, name.split("(", 1)[1]))
    rows.sort(reverse=True)
    return current, [dict(name=name, cpu=f"{cpu:.1f}%" if previous else "—", mem=f"{mem:.1f}%")
                     for cpu, mem, name in rows[:5]]


def temperature():
    for name in Path("/sys/class/hwmon").glob("*/name"):
        try:
            if name.read_text().strip() == "k10temp":
                return f"{int(name.with_name('temp1_input').read_text()) // 1000}°C"
        except OSError:
            continue
    return ""


def capacity(used, total):
    return f"{used / 2**20:.1f} / {total / 2**20:.1f} GiB"


def samples(requests):
    previous = {}
    process_total = next_walk = 0
    last_iface, last_rx, last_tx, last_time = "", 0, 0, 0
    last_total = last_idle = 0
    for request in requests:
        with open("/proc/stat") as f:
            # Guest time is already in the user and nice counters.
            ticks = list(map(int, f.readline().split()[1:9]))
        total, idle = sum(ticks), sum(ticks[3:5])
        delta = total - last_total
        cpu = 100 * (1 - (idle - last_idle) / delta) if last_total and delta else 0
        last_total, last_idle = total, idle
        with open("/proc/meminfo") as f:
            mem = {k: int(v) for k, v, *_ in map(str.split, f)}
        ram = mem["MemTotal:"]
        used = ram - mem["MemAvailable:"]
        iface, rx, tx = network()
        now = time.monotonic()
        elapsed = now - last_time
        valid = iface == last_iface and 0.2 <= elapsed <= 10
        result = dict(cpu=round(max(0, min(cpu, 100))), mem=round(100 * used / ram), iface=iface,
                      rx=max(0, rx - last_rx) / elapsed if valid else 0,
                      tx=max(0, tx - last_tx) / elapsed if valid else 0)
        last_iface, last_rx, last_tx, last_time = iface, rx, tx, now
        if request.strip() == "details":
            swap = mem["SwapTotal:"]
            allocated = swap - mem["SwapFree:"]
            days, minutes = divmod(int(time.clock_gettime(time.CLOCK_BOOTTIME)) // 60, 1440)
            hours, minutes = divmod(minutes, 60)
            uptime = (f"{days}d " if days else "") + (f"{hours}h " if days or hours else "") + f"{minutes}m"
            if not previous or now >= next_walk:
                # Show RAM immediately, then sample CPU after one tick and every other tick.
                next_walk = now + (1.5 if previous else 0.5)
                previous, rows = process_usage(previous, total - process_total, ram)
                process_total = total
            result.update(uptime=uptime, load=" ".join(Path("/proc/loadavg").read_text().split()[:3]),
                          temp=temperature(), memory=capacity(used, ram), processes=rows,
                          swap=capacity(allocated, swap), swapPct=round(100 * allocated / max(1, swap)))
        else:
            previous = {}
        yield result


if __name__ == "__main__":
    for sample in samples(sys.stdin):
        print(json.dumps(sample), flush=True)
