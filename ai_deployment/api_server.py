"""HTTP Inference API Server for the RoadSafety Deployment YOLO11n Model.

Run locally with:
    python api_server.py
Or double-click start_ai_server.bat
"""

import base64
import io
import json
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

from PIL import Image
from ultralytics import YOLO

BASE_DIR = Path(__file__).resolve().parent
MODEL_PT = BASE_DIR / "model" / "last.pt"
MODEL_ONNX = BASE_DIR / "model" / "last.onnx"
MODEL_PATH = MODEL_PT if MODEL_PT.exists() else MODEL_ONNX
MODEL_NAME = f"YOLO11n ({MODEL_PATH.name})"

print(f"[RoadSafety AI] Loading model from {MODEL_PATH} ...")
_model = YOLO(str(MODEL_PATH), task="detect")
print(f"[RoadSafety AI] Model loaded: {MODEL_NAME}")


def _map_hazard_type(raw_name: str) -> str:
    low = raw_name.lower().strip()
    if "bump" in low:
        return "speed_bump"
    if "pothole" in low:
        return "pothole"
    return "road_damage"


def _estimate_severity(hazard_type: str, conf: float) -> str:
    if hazard_type == "pothole":
        return "high" if conf >= 0.65 else "medium"
    return "medium" if conf >= 0.55 else "low"


class PredictHandler(BaseHTTPRequestHandler):
    def _send_json(self, code: int, payload: dict) -> None:
        body = json.dumps(payload).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Headers", "Content-Type, Authorization")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_OPTIONS(self) -> None:
        self._send_json(204, {})

    def do_GET(self) -> None:
        if self.path in ("/", "/health"):
            self._send_json(
                200,
                {
                    "status": "ok",
                    "service": "RoadSafety Deployment AI Model",
                    "model_name": MODEL_NAME,
                    "classes": ["Pothole", "Speed_Bump"],
                },
            )
            return
        self._send_json(404, {"error": "Not found"})

    def do_POST(self) -> None:
        if self.path != "/predict":
            self._send_json(404, {"error": "Not found"})
            return

        try:
            length = int(self.headers.get("Content-Length", "0"))
            raw = self.rfile.read(length)
            data = json.loads(raw.decode("utf-8"))
            b64 = data.get("image_base64", "")
            if "," in b64:
                b64 = b64.split(",", 1)[1]
            conf_threshold = float(data.get("conf", 0.25))

            image_bytes = base64.b64decode(b64)
            image = Image.open(io.BytesIO(image_bytes)).convert("RGB")

            results = _model.predict(image, conf=conf_threshold, verbose=False)
            detections = []
            for r in results:
                names = r.names
                for box in r.boxes:
                    cls_id = int(box.cls[0])
                    cls_name = names.get(cls_id, str(cls_id))
                    conf = float(box.conf[0])
                    htype = _map_hazard_type(cls_name)
                    detections.append(
                        {
                            "class_name": cls_name,
                            "hazard_type": htype,
                            "confidence": round(conf, 4),
                            "confidence_percent": round(conf * 100),
                            "estimated_severity": _estimate_severity(htype, conf),
                            "bbox": [round(float(x), 2) for x in box.xyxy[0].tolist()],
                        }
                    )

            self._send_json(
                200,
                {
                    "model_name": MODEL_NAME,
                    "count": len(detections),
                    "detections": detections,
                },
            )
        except Exception as exc:
            self._send_json(400, {"error": str(exc)})

    def log_message(self, format: str, *args) -> None:
        return


def main() -> None:
    host = os.environ.get("AI_HOST", "0.0.0.0")
    port = int(os.environ.get("AI_PORT", "8000"))
    server = ThreadingHTTPServer((host, port), PredictHandler)
    print(f"[RoadSafety AI] Listening on http://{host}:{port}/predict")
    server.serve_forever()


if __name__ == "__main__":
    main()
