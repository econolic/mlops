"""Export the pretrained ImageNet classifier once, outside the Docker build."""

from pathlib import Path

import torch
from torchvision.models import MobileNet_V2_Weights, mobilenet_v2


@torch.no_grad()
def main() -> None:
    weights = MobileNet_V2_Weights.IMAGENET1K_V2
    model = mobilenet_v2(weights=weights)
    model.eval()
    dummy = torch.zeros(1, 3, 224, 224)
    traced = torch.jit.trace(model, dummy)

    output = Path(__file__).resolve().parent / "model" / "model.pt"
    output.parent.mkdir(exist_ok=True)
    traced.save(str(output))
    restored = torch.jit.load(str(output), map_location="cpu").eval()
    torch.testing.assert_close(restored(dummy), model(dummy))
    print(f"Verified {output.name} ({output.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
