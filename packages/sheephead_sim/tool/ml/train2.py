# Stage 2: fine-tune the clone toward look-ahead scores (soft targets),
# anchored by a little behaviour cloning on v6 data.
import json, sys, numpy as np, torch, torch.nn as nn
torch.manual_seed(0); torch.set_num_threads(int(sys.argv[4]) if len(sys.argv) > 4 else 8)
TAU = float(sys.argv[1]); LAM = float(sys.argv[2]); OUT = sys.argv[3]
import os
PRE = os.environ.get("PRE", "lab"); INIT = os.environ.get("INIT", "weights_256.json")
def labs(ids):
    x = np.concatenate([np.fromfile(f"{PRE}_{i}.x", np.uint8).reshape(-1, 281) for i in ids])
    q = np.concatenate([np.fromfile(f"{PRE}_{i}.q", np.float32).reshape(-1, 26) for i in ids])
    n = min(len(x), len(q)); x, q = x[:n], q[:n]
    return torch.from_numpy(np.ascontiguousarray(x[:, 1:])), torch.from_numpy(x[:, 0].astype(np.int64)), torch.from_numpy(np.nan_to_num(q, nan=-1e9))
Xl, yl, Ql = labs([0, 1, 2]); Xv, yv, Qv = labs([3])
c = np.concatenate([np.fromfile(f"data_{i}.bin", np.uint8).reshape(-1, 281) for i in range(4)])
Xc, yc = torch.from_numpy(np.ascontiguousarray(c[:, 1:])), torch.from_numpy(c[:, 0].astype(np.int64)); del c
print("label rows", len(Xl), "val", len(Xv), flush=True)
W = json.load(open(INIT))
net = nn.Sequential(nn.Linear(280, 256), nn.ReLU(), nn.Linear(256, 256), nn.ReLU(), nn.Linear(256, 26))
with torch.no_grad():
    for l, w in zip([m for m in net if isinstance(m, nn.Linear)], W):
        l.weight.copy_(torch.tensor(w["w"])); l.bias.copy_(torch.tensor(w["b"]))
def logits(X):
    X = X.float() / 255; return net(X).masked_fill(X[:, 26:52] < 0.5, -1e9)
def regret(X, Q, y=None):
    with torch.no_grad():
        a = logits(X).argmax(1) if y is None else y
        return (Q.max(1).values - Q.gather(1, a[:, None])[:, 0]).mean().item()
print(f"val regret: v6 {regret(Xv, Qv, yv):.4f}  clone {regret(Xv, Qv):.4f}", flush=True)
opt = torch.optim.Adam(net.parameters(), 3e-4); EP = 6
sched = torch.optim.lr_scheduler.CosineAnnealingLR(opt, EP)
for ep in range(EP):
    perm = torch.randperm(len(Xl))
    for i in range(0, len(Xl), 512):
        b = perm[i:i+512]
        target = torch.softmax(Ql[b] / TAU, 1)
        loss = -(target * torch.log_softmax(logits(Xl[b]), 1)).sum(1).mean()
        if LAM > 0:
            cb = torch.randint(len(Xc), (512,))
            loss = loss + LAM * nn.functional.cross_entropy(logits(Xc[cb]), yc[cb])
        opt.zero_grad(); loss.backward(); opt.step()
    sched.step()
    print(f"epoch {ep} val regret net {regret(Xv, Qv):.4f}", flush=True)
json.dump([{"w": l.weight.tolist(), "b": l.bias.tolist()} for l in net if isinstance(l, nn.Linear)], open(OUT, "w"))
