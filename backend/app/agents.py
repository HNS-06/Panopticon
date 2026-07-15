import asyncio
import os
import subprocess
import socket
import re
import hashlib
from datetime import datetime
from typing import List, Dict, Callable, Any
from .database import save_device, get_all_devices, save_scan
from .mac_lookup import lookup_mac_vendor
from .cve_lookup import lookup_cves

# Global flag to abort ongoing scans
scan_in_progress = False
abort_scan = False
simulation_mode = False


def is_scan_active() -> bool:
    """Returns the current scan state (safe accessor for the FastAPI layer)."""
    return scan_in_progress

class PanopticonAgent:
    def __init__(self, agent_id: str, orchestrator: "Orchestrator"):
        self.agent_id = agent_id
        self.orchestrator = orchestrator

    async def log(self, message: str, event_type: str = "log", payload: Any = None):
        """Sends agent telemetry logs via the orchestrator to WebSocket clients"""
        await self.orchestrator.broadcast_event(
            agent_id=self.agent_id,
            event_type=event_type,
            message=message,
            payload=payload
        )


class DiscoveryAgent(PanopticonAgent):
    """
    Scans the local network for active hosts and extracts IP/MAC addresses.
    Uses a hybrid approach:
    1. Fast asynchronous ping sweep to populate the OS ARP cache.
    2. Parsing of the local ARP table ('arp -a') to map IP -> MAC.
    3. Handles stop-signals immediately to avoid network disruption.
    """
    def __init__(self, orchestrator: "Orchestrator"):
        super().__init__("discovery_agent", orchestrator)

    def get_local_subnet(self) -> str:
        """Finds the primary local IP and returns the /24 subnet"""
        try:
            # Connect to a public address to find the local IP interface used
            s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            s.connect(("8.8.8.8", 80))
            local_ip = s.getsockname()[0]
            s.close()
            parts = local_ip.split(".")
            if len(parts) == 4:
                return f"{parts[0]}.{parts[1]}.{parts[2]}.0/24"
        except Exception:
            pass
        return "192.168.1.0/24"

    async def ping_ip(self, ip: str, sem: asyncio.Semaphore) -> bool:
        """Sends a single ICMP ping to populate the local ARP table"""
        global abort_scan
        if abort_scan:
            return False

        async with sem:
            # Windows: ping -n 1 -w 1000 IP
            # Linux/macOS: ping -c 1 -W 1 IP
            cmd = ["ping", "-n", "1", "-w", "800", ip] if os.name == "nt" else ["ping", "-c", "1", "-W", "1", ip]
            try:
                proc = await asyncio.create_subprocess_exec(
                    *cmd,
                    stdout=asyncio.subprocess.PIPE,
                    stderr=asyncio.subprocess.PIPE
                )
                await proc.wait()
                return proc.returncode == 0
            except Exception:
                return False

    async def parse_arp_table(self) -> List[Dict[str, str]]:
        """Parses OS-native ARP table to find IP-MAC mappings"""
        devices = []
        try:
            cmd = ["arp", "-a"]
            proc = await asyncio.create_subprocess_exec(
                *cmd,
                stdout=asyncio.subprocess.PIPE,
                stderr=asyncio.subprocess.PIPE
            )
            stdout, _ = await proc.communicate()
            output = stdout.decode("utf-8", errors="ignore")
            
            # Regex patterns for matching IP and MAC
            # Windows: 192.168.1.1      00-11-22-33-44-55     dynamic
            # Linux: ? (192.168.1.1) at 00:11:22:33:44:55 [ether]
            ip_pattern = r"(\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3})"
            mac_pattern = r"([0-9a-fA-F]{2}[:-][0-9a-fA-F]{2}[:-][0-9a-fA-F]{2}[:-][0-9a-fA-F]{2}[:-][0-9a-fA-F]{2}[:-][0-9a-fA-F]{2})"
            
            for line in output.splitlines():
                ip_match = re.search(ip_pattern, line)
                mac_match = re.search(mac_pattern, line)
                
                if ip_match and mac_match:
                    ip = ip_match.group(1)
                    mac = mac_match.group(1).replace("-", ":").upper()
                    
                    # Ignore broadcast/multicast MACs
                    if mac.startswith("FF:FF:FF") or mac.startswith("01:00:5E"):
                        continue
                        
                    devices.append({"ip": ip, "mac": mac})
        except Exception as e:
            await self.log(f"Error parsing ARP table: {e}", "error")
        return devices

    async def run_discovery(self) -> List[Dict[str, str]]:
        global abort_scan
        subnet = self.get_local_subnet()
        await self.log(f"Starting discovery sweep on subnet {subnet}...")
        await self.orchestrator.broadcast_event(
            "orchestrator", "scan_progress", "Discovery phase started",
            {"phase": "discovery", "progress": 0}
        )

        # Extrapolate hosts in the /24 subnet (excluding network and broadcast addresses)
        subnet_prefix = ".".join(subnet.split(".")[:3])
        ips_to_scan = [f"{subnet_prefix}.{i}" for i in range(1, 255)]

        # Concurrency throttle
        sem = asyncio.Semaphore(50)
        await self.log("Triggering active ping sweeps to update host mappings...")

        tasks = [self.ping_ip(ip, sem) for ip in ips_to_scan]

        # Run pings incrementally so we can abort early
        batch_size = 50
        total = len(tasks)
        for i in range(0, total, batch_size):
            if abort_scan:
                await self.log("Ping sweep aborted by user.")
                return []
            await asyncio.gather(*tasks[i:i+batch_size])
            progress = min(i + batch_size, total) / total * 100
            await self.orchestrator.broadcast_event(
                "orchestrator", "scan_progress", f"Discovery sweep {progress:.0f}% complete",
                {"phase": "discovery", "progress": round(progress)}
            )

        if abort_scan:
            await self.log("Discovery aborted before completion.")
            return []

        await self.log("Extracting local device profiles from network ARP tables...")
        discovered = await self.parse_arp_table()

        # Keep only targets in the scanned subnet to filter external connections
        local_hosts = [d for d in discovered if d["ip"].startswith(subnet_prefix)]

        await self.log(f"Found {len(local_hosts)} active devices on network.", "topography", local_hosts)
        return local_hosts


class FingerprintAgent(PanopticonAgent):
    """
    Identifies device manufacturers, hostnames, and services without active port intrusions.
    Uses OUI vendor mapping and basic network queries.
    """
    def __init__(self, orchestrator: "Orchestrator"):
        super().__init__("fingerprint_agent", orchestrator)

    async def fingerprint_devices(self, devices: List[Dict[str, str]]) -> List[Dict[str, Any]]:
        fingerprinted = []
        total = len(devices)
        for idx, dev in enumerate(devices):
            global abort_scan
            if abort_scan:
                break

            ip = dev["ip"]
            mac = dev["mac"]

            await self.log(f"Fingerprinting device {idx+1}/{len(devices)}: {ip} ({mac})")
            if total:
                progress = (idx + 1) / total * 100
                await self.orchestrator.broadcast_event(
                    "orchestrator", "scan_progress", f"Fingerprinting {progress:.0f}% complete",
                    {"phase": "fingerprint", "progress": round(progress)}
                )
            
            # Resolve vendor OUI
            vendor = await lookup_mac_vendor(mac)
            
            # Try reverse DNS hostname lookup (non-intrusive)
            hostname = "Unknown Hostname"
            try:
                loop = asyncio.get_event_loop()
                # Run blocking socket lookup in executor
                host_info = await loop.run_in_executor(None, socket.gethostbyaddr, ip)
                if host_info and host_info[0]:
                    hostname = host_info[0]
            except Exception:
                pass
                
            # Perform basic OS detection guesses based on common vendor signatures
            os_guess = "Generic OS"
            vendor_lower = vendor.lower()
            if "apple" in vendor_lower:
                os_guess = "Apple iOS/macOS"
            elif "samsung" in vendor_lower or "google" in vendor_lower or "xiaomi" in vendor_lower:
                os_guess = "Android OS"
            elif "microsoft" in vendor_lower:
                os_guess = "Windows OS"
            elif "raspberry" in vendor_lower:
                os_guess = "Linux (Raspbian)"
            elif "cisco" in vendor_lower or "netgear" in vendor_lower or "tp-link" in vendor_lower:
                os_guess = "Network Device (Firmware)"
                
            device_profile = {
                "ip": ip,
                "mac": mac,
                "vendor": vendor,
                "hostname": hostname,
                "os": os_guess,
                "trust_status": "unknown", # evaluated by baseline agent
                "last_seen": datetime.now().isoformat()
            }
            
            fingerprinted.append(device_profile)
            
        return fingerprinted


class BaselineAgent(PanopticonAgent):
    """
    Compares the newly fingerprinted devices against historical snapshots.
    Flags new, changed, trusted, or offline devices.
    """
    def __init__(self, orchestrator: "Orchestrator"):
        super().__init__("baseline_agent", orchestrator)

    async def calculate_drift(self, current_devices: List[Dict[str, Any]]) -> Dict[str, Any]:
        await self.log("Analyzing device status against network baseline database...")
        await self.orchestrator.broadcast_event(
            "orchestrator", "scan_progress", "Baseline analysis started",
            {"phase": "baseline", "progress": 0}
        )
        historical = get_all_devices()
        
        hist_dict = {d["mac"]: d for d in historical}
        curr_dict = {d["mac"]: d for d in current_devices}
        
        new_devices = []
        offline_devices = []
        updated_devices = []
        
        # Check for new or modified devices
        for mac, curr_dev in curr_dict.items():
            if mac not in hist_dict:
                # Totally new device discovered
                curr_dev["trust_status"] = "unknown" # Flag for review
                new_devices.append(curr_dev)
                save_device(**curr_dev) # Store new baseline entry
            else:
                # Existing device: preserve trust status
                hist_dev = hist_dict[mac]
                curr_dev["trust_status"] = hist_dev["trust_status"]
                
                # Check for IP change (drift)
                if hist_dev["ip"] != curr_dev["ip"]:
                    await self.log(f"Drift Detected: Device {mac} changed IP from {hist_dev['ip']} to {curr_dev['ip']}.")
                    updated_devices.append({
                        "mac": mac,
                        "old_ip": hist_dev["ip"],
                        "new_ip": curr_dev["ip"],
                        "vendor": curr_dev["vendor"]
                    })
                    
                # Update database stats
                save_device(
                    mac=mac,
                    ip=curr_dev["ip"],
                    vendor=curr_dev["vendor"],
                    hostname=curr_dev["hostname"],
                    os_name=curr_dev["os"],
                    trust_status=curr_dev["trust_status"]
                )
                
        # Check for offline devices (in historical baseline but not in current active scan)
        for mac, hist_dev in hist_dict.items():
            if mac not in curr_dict:
                # Mark as stale if offline
                offline_devices.append(hist_dev)
                # Check if it was already marked as stale, if not log it
                if hist_dev["trust_status"] != "stale":
                    hist_dev["trust_status"] = "stale"
                    save_device(**hist_dev)
                    
        drift_report = {
            "new_count": len(new_devices),
            "offline_count": len(offline_devices),
            "updated_count": len(updated_devices),
            "new_devices": new_devices,
            "offline_devices": offline_devices,
            "updated_devices": updated_devices
        }
        
        # Save scan summary log
        summary_str = f"Active devices: {len(current_devices)}, New: {len(new_devices)}, Offline: {len(offline_devices)}, Drift: {len(updated_devices)}"
        save_scan(summary_str)

        await self.orchestrator.broadcast_event(
            "orchestrator", "scan_progress", "Baseline analysis complete",
            {"phase": "baseline", "progress": 100}
        )

        await self.log(f"Baseline comparison finished. {summary_str}", "baseline_report", drift_report)
        return drift_report


class AdvisoryAgent(PanopticonAgent):
    """
    Surfaces relevant safety CVEs for device categories in read-only form.
    Never suggests exploits; links directly to vendor patches.
    """
    def __init__(self, orchestrator: "Orchestrator"):
        super().__init__("advisory_agent", orchestrator)

    async def generate_advisories(self, current_devices: List[Dict[str, Any]]):
        await self.log("Correlating device vendors and services against known vulnerabilities...")
        await self.orchestrator.broadcast_event(
            "orchestrator", "scan_progress", "Advisory correlation started",
            {"phase": "advisory", "progress": 0}
        )
        
        advisories_count = 0
        for dev in current_devices:
            global abort_scan
            if abort_scan:
                break
                
            vendor = dev["vendor"]
            device_os = dev["os"]
            
            # Check OS and Vendor keywords
            cve_list = []
            if "Apple" in vendor:
                cve_list = await lookup_cves("apple")
            elif "Samsung" in vendor or "Android" in device_os:
                cve_list = await lookup_cves("android")
            elif "Raspberry" in vendor:
                cve_list = await lookup_cves("dropbear") # Typical lightweight router/IoT SSH
            elif "Microsoft" in vendor or "Windows" in device_os:
                cve_list = await lookup_cves("windows")
            elif "Cisco" in vendor or "Netgear" in vendor or "TP-Link" in vendor:
                cve_list = await lookup_cves("router")
                
            if cve_list:
                advisories_count += len(cve_list)
                await self.log(
                    f"Surfaced {len(cve_list)} advisories for device {dev['ip']} ({vendor})",
                    "advisories",
                    {"ip": dev["ip"], "mac": dev["mac"], "cves": cve_list}
                )
                
        await self.log(f"Vulnerability advisory processing finished. Surfaced {advisories_count} reference logs.")
        await self.orchestrator.broadcast_event(
            "orchestrator", "scan_progress", "Advisory correlation complete",
            {"phase": "advisory", "progress": 100}
        )


class Orchestrator:
    """
    Main state machine core. Schedules scans, coordinates agents, manages WS broadcast channels,
    and handles Stop command flags.
    """
    def __init__(self, broadcast_callback: Callable[[Dict], Any]):
        self.broadcast_callback = broadcast_callback
        
        # Instantiate agents
        self.discovery = DiscoveryAgent(self)
        self.fingerprint = FingerprintAgent(self)
        self.baseline = BaselineAgent(self)
        self.advisory = AdvisoryAgent(self)
        
    async def broadcast_event(self, agent_id: str, event_type: str, message: str, payload: Any = None):
        """Builds and dispatches telemetry events"""
        event = {
            "timestamp": datetime.now().isoformat(),
            "agent_id": agent_id,
            "event_type": event_type,
            "message": message,
            "payload": payload
        }
        await self.broadcast_callback(event)

    async def execute_scan(self):
        """Starts a full non-destructive, rate-limited audit sequence"""
        global scan_in_progress, abort_scan
        
        if scan_in_progress:
            await self.broadcast_event("orchestrator", "log", "Scan request ignored: A scan is already running.")
            return
            
        scan_in_progress = True
        abort_scan = False
        
        try:
            await self.broadcast_event("orchestrator", "scan_state", "SCAN_STARTED", {"status": "running"})
            await self.broadcast_event("orchestrator", "log", "Initiating network audit scan sequence.")
            
            # 1. Discovery Phase
            discovered = await self.discovery.run_discovery()
            
            if abort_scan:
                await self.broadcast_event("orchestrator", "log", "Scan sequence cancelled during Discovery phase.")
                return
                
            if not discovered:
                await self.broadcast_event("orchestrator", "log", "No devices found during discovery sweep.")
                return
                
            # 2. Fingerprint Phase
            fingerprinted = await self.fingerprint.fingerprint_devices(discovered)
            
            if abort_scan:
                await self.broadcast_event("orchestrator", "log", "Scan sequence cancelled during Fingerprint phase.")
                return
                
            # 3. Baseline Analysis Phase
            drift_report = await self.baseline.calculate_drift(fingerprinted)
            
            if abort_scan:
                await self.broadcast_event("orchestrator", "log", "Scan sequence cancelled during Baseline phase.")
                return
                
            # 4. Advisory Verification Phase
            # Pass all devices to advisory checks
            all_devices = get_all_devices()
            await self.advisory.generate_advisories(all_devices)
            
            await self.broadcast_event("orchestrator", "log", "Panopticon full network audit sequence complete.")
            
        except Exception as e:
            await self.broadcast_event("orchestrator", "log", f"Critical Orchestrator Error: {str(e)}")
        finally:
            scan_in_progress = False
            abort_scan = False
            await self.broadcast_event("orchestrator", "scan_state", "SCAN_COMPLETED", {"status": "idle"})

    def request_abort(self):
        """Immediately sets the abort flag to freeze scan execution"""
        global abort_scan
        if scan_in_progress:
            abort_scan = True
            return True
        return False
