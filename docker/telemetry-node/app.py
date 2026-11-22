from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, HTTPServer
import hmac
import json
import os
from pathlib import Path
import sys


def load_runtime_secret() -> str:
    """Loads auth token at runtime from a mounted secret file or env var (never hardcoded)."""
    secret_file = os.getenv("PITWALL_TOKEN_FILE", "/run/secrets/pitwall_token")
    path = Path(secret_file)
    if path.is_file():
        return path.read_text(encoding="utf-8").strip()
    token = os.getenv("PITWALL_TOKEN", "").strip()
    if not token:
        print(
            json.dumps({
                "ts": datetime.now(timezone.utc).isoformat(),
                "level": "ERROR",
                "event": "MISSING_RUNTIME_SECRET",
                "detail": "No runtime secret injected via file or environment.",
            }),
            file=sys.stderr,
            flush=True,
        )
        sys.exit(1)
    return token


RUNTIME_TOKEN = load_runtime_secret()
NODE_ROLE = os.getenv("NODE_ROLE", "garage-telemetry-collector")


def emit_audit_log(event: str, client_ip: str, status: int, path: str) -> None:
    record = {
        "ts": datetime.now(timezone.utc).isoformat(),
        "node": NODE_ROLE,
        "event": event,
        "src_ip": client_ip,
        "path": path,
        "status": status,
    }
    print(json.dumps(record), flush=True)


class HardenedTelemetryHandler(BaseHTTPRequestHandler):
    server_version = "PitWallNode"
    sys_version = ""

    def log_message(self, format: str, *args) -> None:  # noqa: A002
        return  # Suppress default Apache logs in favor of structured JSON audit logs

    def _send_json(self, status: int, body: dict) -> None:
        encoded = json.dumps(body).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(encoded)))
        self.send_header("X-Content-Type-Options", "nosniff")
        self.end_headers()
        self.wfile.write(encoded)

    def do_GET(self) -> None:
        client_ip = self.client_address[0]

        if self.path == "/health":
            self._send_json(200, {"status": "ok", "node": NODE_ROLE})
            return

        if self.path == "/telemetry":
            provided = self.headers.get("X-PitWall-Token", "")
            if not provided or not hmac.compare_digest(provided, RUNTIME_TOKEN):
                emit_audit_log("UNAUTHORIZED_TELEMETRY_ACCESS", client_ip, 403, self.path)
                self._send_json(403, {"error": "forbidden"})
                return

            emit_audit_log("AUTHORIZED_TELEMETRY_READ", client_ip, 200, self.path)
            self._send_json(
                200,
                {
                    "node": NODE_ROLE,
                    "vlan": "garage-telemetry",
                    "rootfs_readonly": not os.access("/", os.W_OK),
                    "uid": os.getuid(),
                },
            )
            return

        emit_audit_log("NOT_FOUND_PROBE", client_ip, 404, self.path)
        self._send_json(404, {"error": "not_found"})


def main() -> None:
    # Default to loopback in code; Terraform overrides BIND_HOST at runtime inside isolated VLAN
    bind_host = os.getenv("BIND_HOST", "127.0.0.1")
    bind_port = int(os.getenv("BIND_PORT", "8080"))
    server = HTTPServer((bind_host, bind_port), HardenedTelemetryHandler)
    emit_audit_log("SERVICE_STARTED", bind_host, 200, f":{bind_port}")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == "__main__":
    main()