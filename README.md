# Throwback Mac – VMware Fusion VM with Netatalk

Build a **VMware Fusion** VM (throwback) from a packer-ubuntu base image, with [Netatalk](https://github.com/trodemaster/netatalk) (branch `aurp`) built and installed.

## Prerequisites

- **macOS** with [VMware Fusion](https://www.vmware.com/products/fusion.html)
- [Packer](https://www.packer.io/) >= 1.7.0
- A **source VM** from [packer-ubuntu](https://github.com/trodemaster/packer-ubuntu): build it first with `make -C ../packer-ubuntu`

## Quick start

```bash
cd ~/Developer/throwback_mac

# 1. Build source VM (once, in packer-ubuntu repo)
make -C ../packer-ubuntu

# 2. Build throwback VM (Packer vmware-vmx)
make
```

For a **private** netatalk fork, pass a GitHub token via env so the VM can clone into `~/code/netatalk`:

```bash
export GITHUB_DEPLOY_TOKEN=$(gh auth token)
make
```

The VM is produced at **`output/throwback/`** (e.g. `output/throwback/ubuntu_25.10.vmx` or similar).

## Make targets

| Target   | Description                          |
|----------|--------------------------------------|
| `make`   | Build throwback VM (default)         |
| `make clean` | Stop VM (if running) and remove `output/` |
| `make help`  | Show help                            |

## What the build does

1. **Source**: Clones the VM from packer-ubuntu output (Ubuntu 25.10 with open-vm-tools and chezmoi).
2. **Provisioning** (`packer-throwback/scripts/configure.sh`): Installs build deps, clones [trodemaster/netatalk@aurp](https://github.com/trodemaster/netatalk/tree/aurp), builds with Meson, and installs Netatalk.

## Layout

```
throwback_mac/
├── Makefile              # make = Packer build, make clean
├── packer-throwback/     # Packer vmware-vmx template
│   ├── throwback.pkr.hcl
│   ├── scripts/configure.sh
│   └── throwback.auto.EXAMPLE.hcl
├── output/               # Built VM (make; ignored by git)
│   └── throwback/
├── config/               # Optional config (atalkd, afp, jrouter)
└── README.md
```

## Overriding the source VM path

If your packer-ubuntu output uses a different path or name, copy the example vars and set `source_vmx_path`:

```bash
cd packer-throwback
cp throwback.auto.EXAMPLE.hcl throwback.auto.pkrvars.hcl
# Edit throwback.auto.pkrvars.hcl: set source_vmx_path to your .vmx path
```

Then from repo root: `make` (Packer will use the var file when run from `packer-throwback`).  
Or run from `packer-throwback`: `packer build -var-file=throwback.auto.pkrvars.hcl .`

## License

See LICENSE.
