"""Classify one local image with the exported MobileNetV2 model."""

import argparse
import json
from pathlib import Path

import torch
from PIL import Image
from torchvision.models import MobileNet_V2_Weights

MODEL = Path(__file__).resolve().parents[1] / "model" / "model.pt"


@torch.inference_mode()
def predict(image_path: Path) -> list[dict]:
    weights = MobileNet_V2_Weights.IMAGENET1K_V2
    with Image.open(image_path) as image:
        batch = weights.transforms()(image.convert("RGB")).unsqueeze(0)

    model = torch.jit.load(str(MODEL), map_location="cpu").eval()
    scores, indices = model(batch).softmax(dim=1)[0].topk(3)
    return [
        {
            "class_id": index,
            "label": weights.meta["categories"][index],
            "confidence": round(score, 8),
        }
        for index, score in zip(indices.tolist(), scores.tolist())
    ]


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("image", type=Path, help="Path to a JPEG or PNG file")
    args = parser.parse_args()
    if not MODEL.is_file():
        parser.error("Missing model/model.pt. Run python3 export_model.py first.")
    try:
        result = predict(args.image)
    except (OSError, RuntimeError, ValueError) as exc:
        parser.error(str(exc))
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
