"""Simple Web GUI for Road Hazard Detection (Pothole & Speed_Bump) using Gradio."""

from pathlib import Path
import gradio as gr
from PIL import Image
from ultralytics import YOLO

WEIGHTS_PATH = Path(__file__).parent / "model" / "last.pt"
model = YOLO(str(WEIGHTS_PATH))


def detect_hazards(image: Image.Image):
    if image is None:
        return None, "Please upload an image."

    results = model.predict(source=image, conf=0.25, verbose=False)
    r = results[0]

    # Plot returns BGR numpy array; convert to RGB PIL Image
    annotated_bgr = r.plot()
    annotated_rgb = Image.fromarray(annotated_bgr[..., ::-1])

    lines = [f"Total Detections: {len(r.boxes)}"]
    for box in r.boxes:
        cls_name = model.names[int(box.cls[0])]
        score = float(box.conf[0])
        lines.append(f"- {cls_name}: {score:.2%}")

    return annotated_rgb, "\n".join(lines)


demo = gr.Interface(
    fn=detect_hazards,
    inputs=[
        gr.Image(type="pil", label="Upload Road Image"),
    ],
    outputs=[
        gr.Image(type="pil", label="Detection Result"),
        gr.Textbox(label="Detections Summary", lines=6),
    ],
    title="Road Hazard Detection (Pothole & Speed Bump)",
    description="Upload a road image to detect potholes and speed bumps using YOLO11n (last.pt).",
)

if __name__ == "__main__":
    demo.launch(inbrowser=True)
