"""Compare the Core ML package with the PyTorch model and time one tile per compute unit.

Usage: .venv/bin/python verify.py <weights.pth> <model.mlpackage> <image>
"""

import sys
import time

import coremltools as ct
import numpy as np
import torch
from PIL import Image

from convert import TILE, ImageWrapper, RRDBNet


def main(weights_path, package_path, image_path):
    tile = Image.open(image_path).convert("RGB").crop((0, 0, TILE, TILE))
    state = torch.load(weights_path, map_location="cpu", weights_only=True)["params_ema"]
    net = RRDBNet()
    net.load_state_dict(state)
    x = torch.from_numpy(np.asarray(tile, dtype=np.float32) / 255).permute(2, 0, 1)[None]
    with torch.no_grad():
        reference = ImageWrapper(net.eval())(x)[0].permute(1, 2, 0).numpy()

    for unit in (ct.ComputeUnit.ALL, ct.ComputeUnit.CPU_AND_GPU, ct.ComputeUnit.CPU_AND_NE):
        model = ct.models.MLModel(package_path, compute_units=unit)
        model.predict({"input": tile})
        start = time.perf_counter()
        out = model.predict({"input": tile})["output"]
        elapsed = time.perf_counter() - start
        diff = np.abs(np.asarray(out.convert("RGB"), dtype=np.float32) - reference)
        print(f"{unit.name:12s} {elapsed:.2f}s per tile, mean diff {diff.mean():.2f}, max diff {diff.max():.0f} (0-255)")


if __name__ == "__main__":
    main(*sys.argv[1:4])
