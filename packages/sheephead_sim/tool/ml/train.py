import json, sys, numpy as np, torch, torch.nn as nn
torch.manual_seed(0); torch.set_num_threads(4)
def load(files):
    a = np.concatenate([np.fromfile(f, dtype=np.uint8).reshape(-1, 281) for f in files])
    return torch.from_numpy(np.ascontiguousarray(a[:, 1:])), torch.from_numpy(a[:, 0].astype(np.int64))
def fl(X): return X.float() / 255
Xt, yt = load([f"data_{i}.bin" for i in range(7)]); Xv, yv = load(["data_7.bin"])
H = int(sys.argv[1]) if len(sys.argv) > 1 else 256
net = nn.Sequential(nn.Linear(280, H), nn.ReLU(), nn.Linear(H, H), nn.ReLU(), nn.Linear(H, 26))
opt = torch.optim.Adam(net.parameters(), 1e-3)
def logits(X):
    X = fl(X); return net(X).masked_fill(X[:, 26:52] < 0.5, -1e9)
def acc(X, y):
    with torch.no_grad():
        return sum((logits(X[i:i+65536]).argmax(1) == y[i:i+65536]).sum().item() for i in range(0, len(X), 65536)) / len(X)
EP = 8; sched = torch.optim.lr_scheduler.CosineAnnealingLR(opt, EP)
for ep in range(EP):
    perm = torch.randperm(len(Xt))
    for i in range(0, len(Xt), 1024):
        b = perm[i:i+1024]
        loss = nn.functional.cross_entropy(logits(Xt[b]), yt[b])
        opt.zero_grad(); loss.backward(); opt.step()
    sched.step()
    print(f"epoch {ep} loss {loss.item():.3f} val acc {acc(Xv, yv):.4f}", flush=True)
print("train acc", acc(Xt[:300000], yt[:300000]))
json.dump([{"w": l.weight.tolist(), "b": l.bias.tolist()} for l in net if isinstance(l, nn.Linear)], open(f"weights_{H}.json", "w"))
