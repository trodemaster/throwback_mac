# Throwback VM – Quick start

1. **Build the source VM** (once):

   ```bash
   make -C ../packer-ubuntu
   ```

2. **Build the throwback VM**:

   ```bash
   cd ~/Developer/throwback_mac
   make
   ```

3. **Result**: VMware Fusion VM in `output/throwback/`. Open the `.vmx` in Fusion or run it with `vmrun`.

**Clean**: `make clean` stops the VM (if running) and removes `output/`.

See [README.md](README.md) for details.
