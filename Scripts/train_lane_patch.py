"""Train a tiny replay-only lane paint classifier on synthetic 5x9 patches.
CPU PyTorch 2.5.1. Run from repository root. No frames or downloads needed.
Each row follows the candidate line tangent. Unit spacing is two image pixels.
"""
import json
import torch as t
from torch import nn
from pathlib import Path

t.set_num_threads(1)
t.manual_seed(4145)
net = nn.Sequential(nn.Linear(45, 12), nn.ReLU(), nn.Linear(12, 1))
opt = t.optim.Adam(net.parameters(), lr=.008)


def batch(n):
    def u():
        return t.rand(n, 1, 1)
    x = t.arange(-4, 5)[None, None, :]
    y = t.arange(-2, 3)[None, :, None]
    # Bright line centered on the tangent versus an edge, a patch of glare,
    # offset paint, a crossbar or road texture.
    dx = x + (u()-.5)*.7 + y*(u()-.5)*.42
    w = .50 + u()*1.55
    blur = .10 + u()*.24
    shape = t.sigmoid((w-dx.abs())/blur)
    label = u() < .5
    kind = u()
    negative = t.where(kind < .2, t.sigmoid(dx/blur),
               t.where(kind < .4, shape*(y.abs() <= 1),
               t.where(kind < .6, t.sigmoid((w-(dx+3).abs())/blur),
               t.where(kind < .8, (y == 0).float(), t.rand(n,5,9)))))
    signal = t.where(label, shape, negative)
    raw = signal*(18+u()*120) + (u()-.5)*x*5 + t.randn(n,5,9)*(1+u()*7)
    raw = raw.flatten(1)
    return ((raw-raw.mean(1,keepdim=True))/48).clamp(-2,2), label.flatten(1).float()


for _ in range(900):
    features, labels = batch(384)
    loss = nn.functional.binary_cross_entropy_with_logits(net(features), labels)
    opt.zero_grad()
    loss.backward()
    opt.step()

# Separate random stream, same synthetic distribution. No road accuracy claim.
t.manual_seed(9912)
with t.no_grad():
    features, labels = batch(10000)
    predicted = net(features) > 3
    actual = labels.bool()
    print(json.dumps(dict(tp=int((predicted & actual).sum()), fp=int((predicted & ~actual).sum()),
                          fn=int((~predicted & actual).sum()), tn=int((~predicted & ~actual).sum()))))
    print("reference",float(net(t.tensor([[0.,0.,0.,1.,1.,1.,0.,0.,0.]*5])-1/3).item()))

with Path("RoadLens/Core/PaintWeights.swift").open("r+") as stream:
    original = stream.read().split("// Synthetic lane patch")[0].rstrip()
    stream.seek(0)
    stream.write(original+"\n\n// Synthetic lane patch weights from Scripts/train_lane_patch.py\nenum LanePatchWeights {\n")
    for key, tensor in net.named_parameters():
        layer, name = key.split(".")
        values = [f"{float(v):.8f}" for v in tensor.detach().flatten()]
        stream.write(f"    static let {name}{layer}: [Float] = [\n")
        for i in range(0,len(values),9):
            stream.write("        "+", ".join(values[i:i+9])+",\n")
        stream.write("    ]\n")
    stream.write("}\n")
    stream.truncate()
