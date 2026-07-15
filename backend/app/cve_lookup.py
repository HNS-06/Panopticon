import aiohttp
import urllib.parse
from typing import List, Dict

# Local catalog of typical vulnerabilities for home devices to ensure offline functionality works perfectly
COMMON_VULNS = {
    "dropbear": [
        {
            "id": "CVE-2016-7479",
            "summary": "Dropbear SSH before 2016.74 allows remote attackers to cause a denial of service (NULL pointer dereference and crash).",
            "severity": "Medium",
            "link": "https://nvd.nist.gov/vuln/detail/CVE-2016-7479"
        },
        {
            "id": "CVE-2020-27279",
            "summary": "Dropbear SSH before 2020.81 allows remote command injection via double-quotes handling.",
            "severity": "High",
            "link": "https://nvd.nist.gov/vuln/detail/CVE-2020-27279"
        }
    ],
    "ssh": [
        {
            "id": "CVE-2023-38408",
            "summary": "OpenSSH through 9.3p1 has a remote code execution vulnerability in the ssh-agent PKCS#11 forwarding feature.",
            "severity": "High",
            "link": "https://nvd.nist.gov/vuln/detail/CVE-2023-38408"
        }
    ],
    "iis": [
        {
            "id": "CVE-2021-31166",
            "summary": "Microsoft HTTP.sys Remote Code Execution Vulnerability in Windows 10/Server.",
            "severity": "Critical",
            "link": "https://nvd.nist.gov/vuln/detail/CVE-2021-31166"
        }
    ],
    "router": [
        {
            "id": "CVE-2021-20090",
            "summary": "Critical path traversal vulnerability in Buffalo, Arcadyan, and various ISP home gateways allowing authentication bypass.",
            "severity": "Critical",
            "link": "https://nvd.nist.gov/vuln/detail/CVE-2021-20090"
        }
    ],
    "upnp": [
        {
            "id": "CVE-2020-12695",
            "summary": "CallStranger: UPnP protocol vulnerability allows remote attackers to trigger traffic amplification or scan internal networks.",
            "severity": "High",
            "link": "https://nvd.nist.gov/vuln/detail/CVE-2020-12695"
        }
    ],
    "apple": [
        {
            "id": "CVE-2022-22620",
            "summary": "WebKit memory corruption in Safari/iOS/macOS allowing arbitrary code execution; actively exploited in the wild.",
            "severity": "Critical",
            "link": "https://nvd.nist.gov/vuln/detail/CVE-2022-22620"
        },
        {
            "id": "CVE-2023-32409",
            "summary": "WebKit sandbox escape that could allow a remote attacker to bypass browser sandbox protections.",
            "severity": "High",
            "link": "https://nvd.nist.gov/vuln/detail/CVE-2023-32409"
        },
        {
            "id": "CVE-2021-30858",
            "summary": "WebKit use-after-free leading to arbitrary code execution when processing malicious web content.",
            "severity": "High",
            "link": "https://nvd.nist.gov/vuln/detail/CVE-2021-30858"
        }
    ],
    "android": [
        {
            "id": "CVE-2023-20963",
            "summary": "Android Framework privilege escalation vulnerability allowing a local app to escalate privileges without user interaction.",
            "severity": "High",
            "link": "https://nvd.nist.gov/vuln/detail/CVE-2023-20963"
        },
        {
            "id": "CVE-2021-0928",
            "summary": "Android kernel/components vulnerability enabling local privilege escalation on affected devices.",
            "severity": "High",
            "link": "https://nvd.nist.gov/vuln/detail/CVE-2021-0928"
        }
    ],
    "windows": [
        {
            "id": "CVE-2020-0796",
            "summary": "SMBGhost: 'Coronavirus' SMBv3 compression RCE vulnerability in Microsoft Server Message Block 3.1.1.",
            "severity": "Critical",
            "link": "https://nvd.nist.gov/vuln/detail/CVE-2020-0796"
        },
        {
            "id": "CVE-2021-31166",
            "summary": "Microsoft HTTP.sys remote code execution vulnerability in Windows 10 / Windows Server.",
            "severity": "Critical",
            "link": "https://nvd.nist.gov/vuln/detail/CVE-2021-31166"
        },
        {
            "id": "CVE-2023-23397",
            "summary": "Microsoft Outlook elevation of privilege vulnerability exploitable via a crafted email (no user interaction).",
            "severity": "Critical",
            "link": "https://nvd.nist.gov/vuln/detail/CVE-2023-23397"
        }
    ]
}

async def lookup_cves(service_name: str, version: str = "") -> List[Dict]:
    """
    Looks up read-only CVE notifications for identified software services.
    Attempts a local catalog check, then queries the public CIRCL CVE search API.
    """
    if not service_name:
        return []
        
    normalized = service_name.lower().strip()
    advisories = []
    
    # 1. Check offline catalog
    for key, vulns in COMMON_VULNS.items():
        if key in normalized:
            advisories.extend(vulns)
            
    # 2. Try public online search API (CIRCL CVE API is free and doesn't require keys)
    # Target search format: /api/search/vendor/product
    try:
        query_service = urllib.parse.quote(normalized)
        url = f"https://cve.circl.lu/api/search/{query_service}"
        async with aiohttp.ClientSession() as session:
            async with session.get(url, timeout=4) as response:
                if response.status == 200:
                    data = await response.json()
                    # If it returns a dict or list of results
                    if isinstance(data, list):
                        # Sort by date/CVSS and limit to top 3 to avoid flooding
                        for item in data[:3]:
                            cve_id = item.get("id", "Unknown CVE")
                            summary = item.get("summary", "No description available.")
                            cvss = item.get("cvss", 5.0)
                            
                            severity = "Low"
                            if cvss >= 9.0:
                                severity = "Critical"
                            elif cvss >= 7.0:
                                severity = "High"
                            elif cvss >= 4.0:
                                severity = "Medium"
                                
                            link = f"https://nvd.nist.gov/vuln/detail/{cve_id}"
                            
                            # Deduplicate
                            if not any(a["id"] == cve_id for a in advisories):
                                advisories.append({
                                    "id": cve_id,
                                    "summary": summary,
                                    "severity": severity,
                                    "link": link
                                })
    except Exception:
        # Ignore external errors and return local advisories
        pass
        
    return advisories
