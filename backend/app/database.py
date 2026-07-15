import sqlite3
import os
from datetime import datetime

DB_PATH = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "panopticon.db")

def get_db_connection():
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    return conn

def init_db():
    conn = get_db_connection()
    cursor = conn.cursor()
    
    # Create devices table
    cursor.execute("""
    CREATE TABLE IF NOT EXISTS devices (
        mac TEXT PRIMARY KEY,
        ip TEXT NOT NULL,
        vendor TEXT,
        hostname TEXT,
        os TEXT,
        trust_status TEXT DEFAULT 'unknown',
        last_seen TEXT NOT NULL,
        name TEXT
    )
    """)
    
    # Run migration in case table was created without name column
    try:
        cursor.execute("ALTER TABLE devices ADD COLUMN name TEXT")
    except sqlite3.OperationalError:
        pass # Column already exists
    
    # Create scans history table
    cursor.execute("""
    CREATE TABLE IF NOT EXISTS scans (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        timestamp TEXT NOT NULL,
        summary TEXT
    )
    """)
    
    # Create CTF/Lab notes table
    cursor.execute("""
    CREATE TABLE IF NOT EXISTS ctf_notes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        target_name TEXT NOT NULL,
        date_added TEXT NOT NULL,
        category TEXT NOT NULL,
        title TEXT NOT NULL,
        notes TEXT NOT NULL
    )
    """)
    
    conn.commit()
    conn.close()

def save_device(mac=None, ip=None, vendor=None, hostname=None, os_name=None, os=None,
                 trust_status='unknown', name=None, last_seen=None, **kwargs):
    """Persist a device. Accepts the canonical agent device dict (which uses the
    keys 'os' and 'last_seen') as well as explicit kwargs, so callers may pass
    ``save_device(**device_dict)`` directly without a key mismatch."""
    conn = get_db_connection()
    cursor = conn.cursor()
    now = datetime.now().isoformat()

    # Normalize the OS field regardless of which key the caller used
    os_value = os_name or os
    seen = last_seen or now

    # Check if device already exists to preserve trust_status if not explicitly updating it
    cursor.execute("SELECT trust_status, vendor, hostname, os, name FROM devices WHERE mac = ?", (mac,))
    existing = cursor.fetchone()

    if existing:
        # Preserve trust_status if it's default 'unknown' but existing is set
        final_trust = existing['trust_status'] if trust_status == 'unknown' else trust_status
        final_vendor = vendor if vendor else existing['vendor']
        final_hostname = hostname if hostname else existing['hostname']
        final_os = os_value if os_value else existing['os']
        final_name = name if name is not None else existing['name']

        cursor.execute("""
        UPDATE devices
        SET ip = ?, vendor = ?, hostname = ?, os = ?, trust_status = ?, last_seen = ?, name = ?
        WHERE mac = ?
        """, (ip, final_vendor, final_hostname, final_os, final_trust, seen, final_name, mac))
    else:
        cursor.execute("""
        INSERT INTO devices (mac, ip, vendor, hostname, os, trust_status, last_seen, name)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        """, (mac, ip, vendor, hostname, os_name, trust_status, now, name))
        
    conn.commit()
    conn.close()

def update_device_name(mac, name):
    conn = get_db_connection()
    cursor = conn.cursor()
    cursor.execute("UPDATE devices SET name = ? WHERE mac = ?", (name, mac))
    conn.commit()
    conn.close()

def update_device_trust(mac, trust_status):
    conn = get_db_connection()
    cursor = conn.cursor()
    cursor.execute("UPDATE devices SET trust_status = ? WHERE mac = ?", (trust_status, mac))
    conn.commit()
    conn.close()

def get_all_devices():
    conn = get_db_connection()
    cursor = conn.cursor()
    cursor.execute("SELECT * FROM devices")
    devices = [dict(row) for row in cursor.fetchall()]
    conn.close()
    return devices

def save_scan(summary):
    conn = get_db_connection()
    cursor = conn.cursor()
    now = datetime.now().isoformat()
    cursor.execute("INSERT INTO scans (timestamp, summary) VALUES (?, ?)", (now, summary))
    conn.commit()
    conn.close()

def get_scans():
    conn = get_db_connection()
    cursor = conn.cursor()
    cursor.execute("SELECT * FROM scans ORDER BY timestamp DESC LIMIT 50")
    scans = [dict(row) for row in cursor.fetchall()]
    conn.close()
    return scans

def add_ctf_note(target_name, category, title, notes):
    conn = get_db_connection()
    cursor = conn.cursor()
    now = datetime.now().isoformat()
    cursor.execute("""
    INSERT INTO ctf_notes (target_name, date_added, category, title, notes)
    VALUES (?, ?, ?, ?, ?)
    """, (target_name, now, category, title, notes))
    conn.commit()
    conn.close()

def get_ctf_notes():
    conn = get_db_connection()
    cursor = conn.cursor()
    cursor.execute("SELECT * FROM ctf_notes ORDER BY date_added DESC")
    notes = [dict(row) for row in cursor.fetchall()]
    conn.close()
    return notes

# Initialize DB on import
init_db()
