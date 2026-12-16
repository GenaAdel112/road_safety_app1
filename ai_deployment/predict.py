"""Inference script for Road Hazard Detection (Pothole & Speed_Bump) using last.pt."""

import argparse
from pathlib import Path
from ultralytics import YOLO


def run_inference(source: str, weights: str, conf: float, save_dir: str) -> None:
    model = YOLO(weights)
    results = model.predict(
        source=source,
        conf=conf,
        save=True,
        project=save_dir,
        name="predictions",
        exist_ok=True,
    )
    for r in results:
        boxes = r.boxes
        print(f"Image: {r.path} | Detections: {len(boxes)}")
        for box in boxes:
            cls_id = int(box.cls[0])
            cls_name = model.names[cls_id]
            score = float(box.conf[0])
            xyxy = [round(float(x), 1) for x in box.xyxy[0]]
            print(f"  - {cls_name}: {score:.3f} | bbox={xyxy}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Road Hazard Detection Inference")
    parser.add_argument("--source", required=True, help="Path to image, folder, video, or webcam (0)")
    parser.add_argument(
        "--weights",
        default=str(Path(__file__).parent / "model" / "last.pt"),
        help="Path to model weights (.pt or .onnx)",
    )
    parser.add_argument("--conf", type=float, default=0.25, help="Confidence threshold")
    parser.add_argument(
        "--save-dir",
        default=str(Path(__file__).parent / "outputs"),
        help="Directory to save annotated predictions",
    )
    args = parser.parse_args()
    run_inference(args.source, args.weights, args.conf, args.save_dir)


if __name__ == "__main__":
    main()
