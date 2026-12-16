# Road Hazard Detection — Deployment (`last.pt`)

## Contents
- `model/last.pt` — PyTorch YOLO11n weights (25 epochs)
- `model/last.onnx` — Exported ONNX model
- `predict.py` — CLI inference script for images, folders, videos, or webcam
- `requirements.txt` — Python dependencies

## Usage
```bash
python predict.py --source path/to/image_or_folder --conf 0.25
```

To use the ONNX model:
```bash
python predict.py --source path/to/image.jpg --weights model/last.onnx
```
