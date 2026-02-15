# Packer throwback VM (vmware-vmx from packer-ubuntu output + netatalk)
# Requires: source VM from packer-ubuntu (e.g. make -C ../packer-ubuntu first).

VM_OUTPUT := output/throwback
VMRUN     := "/Applications/VMware Fusion.app/Contents/Library/vmrun"

.PHONY: all clean help

all:
	packer init .
	@if [ -f throwback.auto.pkrvars.hcl ]; then \
		packer build -var "github_deploy_token=$$GITHUB_DEPLOY_TOKEN" -var-file=throwback.auto.pkrvars.hcl .; \
	else \
		packer build -var "github_deploy_token=$$GITHUB_DEPLOY_TOKEN" .; \
	fi

help:
	@echo "Packer throwback VM (vmware-vmx + netatalk)"
	@echo ""
	@echo "Builds a VMware VM from packer-ubuntu output and installs netatalk (trodemaster/netatalk@aurp)."
	@echo ""
	@echo "Targets:"
	@echo "  make          - run packer init and build (uses throwback.auto.pkrvars.hcl if present)"
	@echo "  make clean    - stop any running VM under output/ via vmrun, then delete output/"
	@echo "  make help     - show this help"
	@echo ""
	@echo "Prerequisite: Build the source VM first: make -C ../packer-ubuntu"
	@echo ""
	@echo "Token for private netatalk clone: pass via env, e.g. export GITHUB_DEPLOY_TOKEN=\$$(gh auth token)"
	@echo ""

clean:
	@echo "==> Stopping any running VMs under output/..."
	@$(VMRUN) list 2>/dev/null | tail -n +2 | while read vmx; do \
		vmx="$$(echo "$$vmx" | tr -d '\r')"; \
		if [ -n "$$vmx" ] && [ -f "$$vmx" ] && echo "$$vmx" | grep -q "$(CURDIR)/output/"; then \
			echo "==> Stopping $$vmx"; \
			$(VMRUN) stop "$$vmx" hard || true; \
			sleep 2; \
		fi; \
	done
	@echo "==> Removing output/..."
	@rm -rf output
	@echo "==> Done."
