"""Render the STEP parts (Simple_Simulation) to Report/figures/cad_parts.png with gmsh + matplotlib."""
import os, sys
import numpy as np, gmsh
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from mpl_toolkits.mplot3d.art3d import Poly3DCollection
here = os.path.dirname(os.path.abspath(__file__))
cad = os.path.join(os.path.dirname(here), "Simple_Simulation")
def mesh(step):
    gmsh.initialize(); gmsh.option.setNumber("General.Terminal", 0)
    gmsh.model.occ.importShapes(step); gmsh.model.occ.synchronize()
    lo = gmsh.model.getBoundingBox(-1, -1); size = max(lo[3]-lo[0], lo[4]-lo[1], lo[5]-lo[2])
    gmsh.option.setNumber("Mesh.MeshSizeMax", size/40); gmsh.option.setNumber("Mesh.MeshSizeMin", size/200)
    gmsh.option.setNumber("Mesh.MeshSizeFromCurvature", 8); gmsh.option.setNumber("Mesh.Algorithm", 6)
    gmsh.model.mesh.generate(2)
    tags, xyz, _ = gmsh.model.mesh.getNodes(); xyz = xyz.reshape(-1, 3)
    idx = {t: i for i, t in enumerate(tags)}
    tris = []
    for et, _, nodes in zip(*gmsh.model.mesh.getElements(2)):
        if et == 2: tris.append(np.vectorize(idx.get)(nodes.reshape(-1, 3)))
    gmsh.finalize()
    return xyz, np.vstack(tris)
fig = plt.figure(figsize=(15, 5.2))
for k, name in enumerate(["Base", "Arm", "Pendulum"]):
    xyz, tri = mesh(os.path.join(cad, name + ".STEP"))
    ax = fig.add_subplot(1, 3, k + 1, projection="3d")
    P = xyz[tri]
    n = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]); n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
    light = np.array([0.4, -0.5, 0.75]); light /= np.linalg.norm(light)
    sh = 0.35 + 0.65 * np.abs(n @ light)
    base = np.array([0.55, 0.62, 0.75])
    pc = Poly3DCollection(P, facecolors=np.clip(base[None] * sh[:, None], 0, 1), edgecolor="none")
    ax.add_collection3d(pc)
    lo, hi = xyz.min(0), xyz.max(0); c = (lo + hi) / 2; r = (hi - lo).max() / 2
    ax.set_xlim(c[0] - r, c[0] + r); ax.set_ylim(c[1] - r, c[1] + r); ax.set_zlim(c[2] - r, c[2] + r)
    ax.view_init(22, 35); ax.set_title(f"{name}.STEP  ({(hi-lo)[0]:.0f} x {(hi-lo)[1]:.0f} x {(hi-lo)[2]:.0f} mm)")
    ax.set_xlabel("x [mm]"); ax.set_ylabel("y [mm]"); ax.set_zlabel("z [mm]")
    print(name, len(tri), "triangles", flush=True)
plt.tight_layout(); plt.savefig(os.path.join(here, "figures", "cad_parts.png"), dpi=170, facecolor="white")
