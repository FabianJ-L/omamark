"""Fixed training workloads on made-up data. Prints one JSON line."""
import argparse
import json
import time

import torch
from torch import nn
import torch.nn.functional as F


def cnn():
    def block(a, b):
        return nn.Sequential(nn.Conv2d(a, b, 3, 2, 1, bias=False), nn.BatchNorm2d(b), nn.ReLU(),
                             nn.Conv2d(b, b, 3, 1, 1, bias=False), nn.BatchNorm2d(b), nn.ReLU())
    return nn.Sequential(block(3, 64), block(64, 128), block(128, 256), block(256, 512),
                         nn.AdaptiveAvgPool2d(1), nn.Flatten(), nn.Linear(512, 100))


class Transformer(nn.Module):
    def __init__(self, vocab=8192, dim=384, layers=6, heads=6, length=256):
        super().__init__()
        self.tok, self.pos = nn.Embedding(vocab, dim), nn.Parameter(torch.zeros(length, dim))
        layer = nn.TransformerEncoderLayer(dim, heads, 4 * dim, 0.0, "gelu", batch_first=True, norm_first=True)
        self.body = nn.TransformerEncoder(layer, layers, enable_nested_tensor=False)
        self.head = nn.Linear(dim, vocab)
        self.register_buffer("mask", nn.Transformer.generate_square_subsequent_mask(length))

    def forward(self, x):
        return self.head(self.body(self.tok(x) + self.pos, mask=self.mask, is_causal=True))


def measure(device, model, x, y, items, repeats, seconds):
    model = model.to(device).train()
    x, y = x.to(device), y.to(device)
    opt = torch.optim.AdamW(model.parameters(), lr=1e-4)
    gpu = device.type == "cuda"

    def step():
        opt.zero_grad(set_to_none=True)
        with torch.autocast(device.type, dtype=torch.bfloat16, enabled=gpu):
            loss = F.cross_entropy(model(x).flatten(0, -2), y.flatten())
        loss.backward()
        opt.step()
        # Reading the loss waits for the GPU, so the clock sees finished work.
        return loss.item()

    def run(limit):
        start, n = time.perf_counter(), 0
        while n < 2 or time.perf_counter() - start < limit:
            loss = step()
            n += 1
        assert loss == loss, "loss is NaN"
        return n * items / (time.perf_counter() - start)

    run(seconds / 2)  # warm up: kernels, clocks, allocator
    return [run(seconds) for _ in range(repeats)]


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--repeats", type=int, default=3)
    p.add_argument("--seconds", type=float, default=5)
    a = p.parse_args()
    devices = [torch.device("cuda", i) for i in range(torch.cuda.device_count())] or [torch.device("cpu")]
    out, errors = [], []
    for device in devices:
        name = torch.cuda.get_device_name(device) if device.type == "cuda" else "CPU"
        runs = {}
        for key in ("train_cnn", "train_transformer"):
            torch.manual_seed(0)
            try:
                if key == "train_cnn":
                    data = cnn(), torch.randn(64, 3, 128, 128), torch.randint(100, (64,)), 64
                else:
                    data = Transformer(), torch.randint(8192, (16, 256)), torch.randint(8192, (16, 256)), 16 * 256
                runs[key] = measure(device, *data, a.repeats, a.seconds)
            except (RuntimeError, AssertionError) as e:
                errors.append(f"{name}, {key}: {str(e).splitlines()[0][:160]}")
            if device.type == "cuda":
                torch.cuda.empty_cache()
        if runs:
            out.append({"name": name, "runs": runs})
    print(json.dumps({"devices": out, "errors": errors, "software": f"PyTorch {torch.__version__}"}))


main()
