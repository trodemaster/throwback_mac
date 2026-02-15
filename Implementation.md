# Throwback VM Implementation Summary

## Current State (February 2026)

The throwback Lima VM runs **jrouter as the AppleTalk seed on lima1** and **atalkd as a seed router on lima0**. Both interfaces are bridged to en0 via socket_vmnet. Netatalk (AFP) is installed but disabled by default. This document lets a new agent resume work.

**CRITICAL DISCOVERY (Feb 9, 2026):** macOS vmnet.framework in bridged mode does NOT forward non-IP multicast packets (like AppleTalk) FROM the physical network TO guest VMs. See "vmnet.framework AppleTalk Limitation" section below.

### Accessing the VM

```bash
limactl shell throwback
# Or from repo: make shell
# VM SSH: port 6207 (e.g. 127.0.0.1:6207)
# Inside VM, project is mounted at: /Users/blake/Developer/throwback_mac
```

### Current Architecture

- **jrouter** – Seed mode on **lima1** (MAC 08:00:07:fe:dc:ba). Config defines network 650, zone netjibbing, address 650.1. Uses libpcap for packet capture/injection. AURP on 0.0.0.0:387, peerlist from kalleboo.com. Monitoring: http://localhost:9459/status (port 9459 forwarded to host).
- **atalkd** – Seed mode on **lima0**. Config defines network 650, zone netjibbing, address 650.37. Uses Linux kernel AppleTalk stack. Successfully broadcasts RTMP and responds to `getzones`.
- **netatalk (AFP)** – Installed but **disabled**. Enable when needed: `sudo systemctl enable --now netatalk`.

Both lima0 and lima1 are bridged to the host's **en0** via socket_vmnet.

### Bridge vs port forwarding

With **socket_vmnet bridge**, the VM’s interfaces (lima0, lima1) are on the same L2 segment as the host’s en0. So:

- **Bridged traffic does not use Lima’s port forwarder.** AppleTalk (EtherTalk) and direct IP to the VM go over the bridge; the VM is just another host on the LAN. jrouter’s AURP (UDP 387) and monitoring (TCP 9459) are reachable at the **VM’s IP** on that bridged network — no host port forward needed.
- **portForwards** in `throwback.yaml` are optional conveniences (e.g. access jrouter monitoring as `http://localhost:9459` on the host). They are not required for the bridge or for peers to reach the VM.

---

## Configuration (Current)

| File | Purpose |
|------|--------|
| `config/jrouter.yaml` | jrouter **seed** mode on lima1; zone netjibbing, net 650, addr 650.1; ethernet_addr 08:00:07:fe:dc:ba. |
| `config/atalkd.conf` | atalkd **seed** mode on lima0: `lima0 -router -phase 2 -net 650 -addr 650.37 -zone "netjibbing"`. |
| `config/atalkd.debug.conf` | Debug/test copy of atalkd config; use with `atalkd -d -f config/atalkd.debug.conf` or symlink for verbose runs. |
| `config/atalkd.service` | atalkd with `-P /var/run/atalkd.pid`, `TimeoutStartSec=60`. |
| `config/jrouter.service` | No dependency on atalkd; `After=network-online.target`. |
| `config/enable-promisc-lima1` | Puts lima1 in promiscuous mode for jrouter (required for libpcap). |

Install scripts and build scripts are unchanged; they install to the VM and use paths under `/Users/blake/Developer/throwback_mac` (mounted from host).

---

## Makefile

- Uses `$(CURDIR)` so targets work from any directory.
- **Core:** `make` (create+start), `make create`, `make start`, `make stop`, `make clean`, `make rebuild`.
- **socket_vmnet:** `make install-socket-vmnet`, `make uninstall-socket-vmnet`.
- **Utils:** `make status`, `make services-status` (atalkd + jrouter in VM), `make logs` (atalkd + jrouter), `make shell`, `make help`.

`make start` checks for both socket_vmnet sockets before starting the VM.

---

## vmnet.framework AppleTalk Limitation (CRITICAL)

**Discovered: February 9, 2026**

macOS vmnet.framework in bridged mode has a **fundamental limitation** that prevents AppleTalk from working properly between the VM and physical network devices.

### The Problem

vmnet.framework bridged mode **filters non-IP multicast packets** and does NOT forward them from the physical network to guest VMs:

| Direction | Behavior |
|-----------|----------|
| **VM → Physical** (Egress) | ✅ ALL packets forwarded (IP, ARP, AppleTalk, etc.) |
| **Physical → VM** (Ingress) | ❌ Only IP and ARP forwarded; **AppleTalk BLOCKED** |

### Test Results

**Test 1: jrouter broadcasts reaching physical network**
```bash
# On macOS host en0:
sudo tcpdump -i en0 -e 'ether proto 0x809b'
```
**Result:** ✅ jrouter's RTMP broadcasts (08:00:07:fe:dc:ba → 09:00:07:ff:ff:ff) ARE visible on en0

**Test 2: Physical Mac broadcasts reaching VM**
```bash
# Inside VM on lima1:
sudo tcpdump -i lima1 -e 'ether src 00:30:65:db:f2:b2 and ether proto 0x809b'
```
**Result:** ❌ ZERO packets received (classic Mac's NBP lookups blocked by vmnet)

**Test 3: Non-IP traffic from physical network**
```bash
# Inside VM on lima1:
sudo tcpdump -i lima1 -e 'not ip and not ip6 and not arp'
```
**Result:** ❌ Only receives its own transmitted packets; NO external non-IP traffic

### Why Classic Macs Can't See jrouter

1. jrouter (in VM) sends RTMP broadcasts → packets reach en0 ✅
2. vmnet.framework forwards them to physical network ✅
3. Classic Mac receives broadcasts → but... ❌
4. Classic Mac replies with NBP lookup → reaches en0 ✅
5. **vmnet.framework BLOCKS non-IP multicast → packet never reaches VM** ❌
6. jrouter never sees the response → no bidirectional communication ❌

Classic Mac sees no seed router, self-assigns to network 65280 (startup range).

### Why This Matters

- **AppleTalk requires bidirectional multicast** for:
  - RTMP (Routing Table Maintenance Protocol) - seed router broadcasts
  - AARP (AppleTalk Address Resolution Protocol) - address discovery
  - NBP (Name Binding Protocol) - service discovery
  - ZIP (Zone Information Protocol) - zone queries

- **vmnet.framework breaks the handshake** because classic Macs can send but jrouter can't receive their responses.

### Configuration Status

| Component | Status | Notes |
|-----------|--------|-------|
| lima1 promiscuous mode | ✅ ENABLED | `ip link show lima1` confirms PROMISC flag |
| en0 promiscuous mode | ✅ ENABLED | `ifconfig en0` confirms PROMISC flag |
| socket_vmnet bridged | ✅ WORKING | Correctly configured for bridged mode to en0 |
| Packet egress (VM→physical) | ✅ WORKING | tcpdump on en0 sees jrouter's packets |
| Packet ingress (physical→VM) | ❌ **FILTERED** | vmnet.framework blocks non-IP multicasts |

### Workarounds / Solutions

The vmnet.framework limitation is **architectural and cannot be fixed** without changes to macOS itself. Alternative approaches:

1. **TAP interface (tuntaposx)**
   - Requires tuntaposx kernel extension (deprecated in modern macOS)
   - Proper full Layer 2 bridging without filtering
   - Complex setup, security implications

2. **USB Ethernet passthrough**
   - Pass physical USB Ethernet adapter directly to VM
   - Full hardware control, no filtering
   - Requires USB3 or Thunderbolt Ethernet adapter

3. **Physical Mac deployment**
   - Run jrouter directly on macOS (not in VM)
   - Build jrouter for macOS/darwin (requires BPF device access)
   - Most reliable for local network AppleTalk

4. **Linux host**
   - Run Lima/QEMU on Linux instead of macOS
   - Linux bridges properly forward all Layer 2 traffic
   - Best solution for production deployment

5. **Accept VM-only AppleTalk**
   - Current setup works for AURP tunneling over IP
   - Remote zones visible via http://localhost:9459/status
   - But local physical Macs cannot participate

### Current Working Configuration

- ✅ **AURP over IP**: jrouter connects to remote AURP peers successfully (23+ zones visible)
- ✅ **VM-internal AppleTalk**: atalkd on lima0 and jrouter on lima1 work within VM
- ✅ **Monitoring**: jrouter status page accessible via http://localhost:9459
- ❌ **Physical network AppleTalk**: Classic Macs on LAN cannot see/join the AppleTalk network

---

## Known Issues / Gaps

1. **Physical network AppleTalk broken (vmnet.framework limitation)**
   See "vmnet.framework AppleTalk Limitation" section above. Classic Macs on the physical LAN cannot see jrouter's seed router broadcasts due to macOS vmnet filtering. This is an unfixable architectural limitation. Workarounds: TAP interface, USB passthrough, run on Linux, or deploy jrouter directly on macOS host.

2. **getzones works locally, shows only VM zones**
   `getzones` command now works (returns "netjibbing") because atalkd is properly configured as seed on lima0. However, it only shows zones from atalkd (650.37), not remote AURP zones from jrouter (650.1). To see all zones including AURP peers, use **http://localhost:9459/status**.

3. **atalkd and jrouter isolated from each other**
   atalkd (lima0) and jrouter (lima1) are on separate interfaces. They cannot see each other's broadcasts even though both are bridged to en0. This is expected behavior - inter-VM traffic would need routing or both tools on same interface.

4. **AURP over IP works, EtherTalk does not**
   jrouter successfully tunnels AppleTalk over IP (AURP) to remote peers. UDP port 387 is reachable. But local EtherTalk to physical network devices is blocked by vmnet (see #1).

5. **Provision script assumes mount path**
   throwback.yaml provision scripts use `/Users/blake/Developer/throwback_mac`. If the virtiofs mount is different, update the paths in provision scripts.

---

## File Locations (Host vs VM)

**On host (Mac):**  
Repo root = e.g. `/Users/blake/Developer/throwback_mac`. Makefile, throwback.yaml, config/, scripts/, socket_vmnet/ live here.

**Inside VM:**  
Project mounted at `/Users/blake/Developer/throwback_mac` (virtiofs). So config and scripts are at that path.  
- Config: `/Users/blake/Developer/throwback_mac/config/`  
- Scripts: `/Users/blake/Developer/throwback_mac/scripts/`  
- Netatalk source (mounted): `/Users/blake/code/netatalk`  
- jrouter source (mounted): `/Users/blake/Developer/jrouter`  
- Installed: `/usr/local/bin/jrouter`, `/usr/local/sbin/atalkd`, etc.

---

## Suggested Next Steps (for a new agent)

1. **For physical network AppleTalk (requires workaround):**
   Due to vmnet.framework limitation, choose one of:
   - Deploy jrouter directly on macOS host (build native binary, use BPF)
   - Use USB Ethernet adapter with passthrough to VM
   - Run throwback VM on Linux host instead of macOS
   - Use TAP interface (tuntaposx) if willing to install kernel extension

2. **For AURP-only deployment (current):**
   Current config works for AURP tunneling. Remote zones accessible, monitoring works. Accept that local physical Macs cannot participate. Enable AFP in VM with: `sudo systemctl enable --now netatalk` (but only accessible from within VM or via IP from other hosts that can reach the VM's IP address).

3. **Test VM-internal AppleTalk:**
   - `limactl shell throwback /usr/local/bin/getzones` should return "netjibbing"
   - `curl http://localhost:9459/status` should show 20+ AURP zones
   - atalkd on lima0 (650.37) and jrouter on lima1 (650.1) both seeding same zone

4. **Verify configuration:**
   - Bridge status: `make status` confirms socket_vmnet services running
   - VM services: `make services-status` shows atalkd and jrouter active
   - Promiscuous mode: `limactl shell throwback ip link show lima1` has PROMISC flag
   - Egress works: `sudo tcpdump -i en0 ether proto 0x809b` on host shows jrouter broadcasts

---

## Quick Reference

| What | Command / Location |
|------|--------------------|
| Shell into VM | `limactl shell throwback` or `make shell` |
| Service status | `make services-status` or `sudo systemctl status atalkd jrouter` |
| jrouter config | `config/jrouter.yaml` (device: lima1, router_mode: seed, addr 650.1) |
| atalkd config | `config/atalkd.conf` (lima0 -router, seed mode, addr 650.37) |
| Test getzones | `limactl shell throwback /usr/local/bin/getzones` |
| jrouter status | http://localhost:9459/status (shows AURP zones) |
| Enable AFP | In VM: `sudo systemctl enable --now netatalk` |

---

## Date

- Original implementation: January 11, 2026
- Last updated: February 9, 2026
  - Fixed atalkd config (now seed on lima0, not client on lima1)
  - Documented vmnet.framework AppleTalk limitation (critical)
  - Confirmed promiscuous mode enabled and working
  - Identified one-way bridge behavior (egress works, ingress blocked for non-IP multicast)
