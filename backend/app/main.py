import asyncio
from fastapi import FastAPI, WebSocket, WebSocketDisconnect, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
from typing import List, Set, Dict, Any
import json
import uvicorn
from datetime import datetime, time

from .database import (
    get_all_devices,
    update_device_trust,
    update_device_name,
    get_scans,
    get_ctf_notes,
    add_ctf_note
)
from .agents import Orchestrator, scan_in_progress, is_scan_active

app = FastAPI(title="Panopticon C2 Core", description="Defensive Network Topography & Baseline Monitor")

# Enable CORS for frontend clients
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Connected WebSocket sessions
connected_clients: Set[WebSocket] = set()

# Orchestrator message dispatcher
async def send_to_websockets(event: Dict[str, Any]):
    """Broadcasts a telemetry event to all connected WebSocket interfaces"""
    if not connected_clients:
        return
    
    # Render JSON
    event_str = json.dumps(event)
    inactive_clients = []
    
    for client in connected_clients:
        try:
            await client.send_text(event_str)
        except Exception:
            inactive_clients.append(client)
            
    # Clean up stale connections
    for client in inactive_clients:
        connected_clients.remove(client)

# Instantiate Orchestrator
orchestrator = Orchestrator(broadcast_callback=send_to_websockets)

# Nightly scan scheduler task
async def run_nightly_scheduler():
    """Runs a nightly discovery scan at 03:00 AM every day"""
    while True:
        try:
            now = datetime.now()
            # Calculate duration until next 3:00 AM
            target_time = datetime.combine(now.date(), time(hour=3, minute=0))
            if now >= target_time:
                # Target is tomorrow
                target_time = datetime.combine(now.date(), time(hour=3, minute=0))
                # Add 1 day manually
                from datetime import timedelta
                target_time += timedelta(days=1)
                
            sleep_duration = (target_time - now).total_seconds()
            print(f"[Scheduler] Nightly scan scheduled in {sleep_duration/3600:.2f} hours (at 03:00 AM)")
            await asyncio.sleep(sleep_duration)
            
            print("[Scheduler] Starting scheduled nightly network audit...")
            await orchestrator.execute_scan()
        except asyncio.CancelledError:
            break
        except Exception as e:
            print(f"[Scheduler] Error: {e}")
            await asyncio.sleep(60) # Wait and retry

@app.on_event("startup")
async def startup_event():
    # Start the background scan scheduler
    asyncio.create_task(run_nightly_scheduler())

@app.on_event("shutdown")
async def shutdown_event():
    # Abort active scans on shutdown
    orchestrator.request_abort()
    # Close any remaining sockets
    for client in list(connected_clients):
        await client.close()

# WebSocket Route
@app.websocket("/ws/panopticon")
async def websocket_endpoint(websocket: WebSocket):
    await websocket.accept()
    connected_clients.add(websocket)
    print(f"[WS] Client connected. Total: {len(connected_clients)}")
    
    # Broadcast current network state to newly connected client immediately
    try:
        current_devices = get_all_devices()
        history = get_scans()
        await websocket.send_text(json.dumps({
            "timestamp": datetime.now().isoformat(),
            "agent_id": "orchestrator",
            "event_type": "handshake",
            "message": "Connected to Panopticon Core Daemon.",
                "payload": {
                    "devices": current_devices,
                    "history": history,
                    "scan_active": is_scan_active()
                }
        }))
        
        # Listen for client commands (Kill Switch or Manual Scan triggers)
        while True:
            data = await websocket.receive_text()
            try:
                command = json.loads(data)
                action = command.get("action")
                
                if action == "scan_now":
                    # Start asynchronous scan task
                    asyncio.create_task(orchestrator.execute_scan())
                elif action == "stop_scan":
                    aborted = orchestrator.request_abort()
                    if aborted:
                        await send_to_websockets({
                            "timestamp": datetime.now().isoformat(),
                            "agent_id": "orchestrator",
                            "event_type": "log",
                            "message": "KILL SWITCH TRIPPED: Network discovery halted."
                        })
                elif action == "set_trust":
                    mac = command.get("mac")
                    status = command.get("status")
                    if mac and status:
                        update_device_trust(mac, status)
                        await send_to_websockets({
                            "timestamp": datetime.now().isoformat(),
                            "agent_id": "orchestrator",
                            "event_type": "trust_update",
                            "message": f"Device {mac} trust level set to '{status}'",
                            "payload": {"mac": mac, "status": status}
                        })
                elif action == "set_name":
                    mac = command.get("mac")
                    name = command.get("name")
                    if mac is not None and name is not None:
                        update_device_name(mac, name)
                        await send_to_websockets({
                            "timestamp": datetime.now().isoformat(),
                            "agent_id": "orchestrator",
                            "event_type": "name_update",
                            "message": f"Device {mac} renamed to '{name}'",
                            "payload": {"mac": mac, "name": name}
                        })
            except json.JSONDecodeError:
                await websocket.send_text(json.dumps({"error": "Invalid JSON command structure"}))
                
    except WebSocketDisconnect:
        connected_clients.remove(websocket)
        print(f"[WS] Client disconnected. Total: {len(connected_clients)}")
    except Exception as e:
        if websocket in connected_clients:
            connected_clients.remove(websocket)
        print(f"[WS] Error: {e}")

# REST APIs

class TrustUpdateSchema(BaseModel):
    mac: str
    trust_status: str

class NameUpdateSchema(BaseModel):
    mac: str
    name: str

class CTFNoteSchema(BaseModel):
    target_name: str
    category: str
    title: str
    notes: str

@app.get("/api/devices")
def api_devices():
    return get_all_devices()

@app.get("/api/health")
def api_health():
    """Lightweight status probe used by the console for liveness/metrics."""
    return {
        "status": "online",
        "service": "Panopticon C2 Core",
        "scan_active": is_scan_active(),
        "known_devices": len(get_all_devices()),
        "scans_logged": len(get_scans()),
    }

@app.post("/api/devices/trust")
def api_update_trust(payload: TrustUpdateSchema):
    if payload.trust_status not in ["trusted", "unknown", "stale"]:
        raise HTTPException(status_code=400, detail="Invalid trust status")
    update_device_trust(payload.mac, payload.trust_status)
    return {"status": "success", "message": f"Trust updated for {payload.mac}"}

@app.post("/api/devices/name")
def api_update_name(payload: NameUpdateSchema):
    update_device_name(payload.mac, payload.name)
    return {"status": "success", "message": f"Renamed device {payload.mac} to '{payload.name}'"}

@app.get("/api/scans")
def api_scans():
    return get_scans()

@app.get("/api/ctf/notes")
def api_get_ctf_notes():
    return get_ctf_notes()

@app.post("/api/ctf/notes")
def api_create_ctf_note(note: CTFNoteSchema):
    add_ctf_note(note.target_name, note.category, note.title, note.notes)
    return {"status": "success", "message": "CTF note recorded."}

if __name__ == "__main__":
    uvicorn.run("backend.app.main:app", host="0.0.0.0", port=8000, reload=True)
