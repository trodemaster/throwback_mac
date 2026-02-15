# Copy to throwback.auto.pkrvars.hcl and set values.
# Used by: packer build -var-file=throwback.auto.pkrvars.hcl .
# Source VM must exist: build packer-ubuntu first (e.g. make -C ../packer-ubuntu).

source_vmx_path = "../../packer-ubuntu/output/vmware-iso_25.10/vmware-iso_25.10.vmx"
# If your packer-ubuntu output dir is ubuntu_25.10, use: ../../packer-ubuntu/output/ubuntu_25.10/ubuntu_25.10.vmx

# Prefer passing the token via env (no secret in file): export GITHUB_DEPLOY_TOKEN=$(gh auth token)
# Optional: set here instead (keep this file out of git via *.auto.pkrvars.hcl in .gitignore)
# github_deploy_token = ""

# Optional overrides (defaults in throwback.pkr.hcl)
# ssh_username     = "ubuntu"
# ssh_password     = "ubuntu"
# fusion_app_path  = "/Applications/VMware Fusion.app"
# output_directory = "../output/throwback"
