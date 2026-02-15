.PHONY: all packer clean packer-clean help

REPO_DIR  := $(CURDIR)
VMRUN     := "/Applications/VMware Fusion.app/Contents/Library/vmrun"
OUTPUT_DIR := $(REPO_DIR)/output

# Default: build throwback VMware Fusion VM (Packer vmware-vmx) into output/
all: packer

packer:
	@echo "==> Building throwback VM (Packer vmware-vmx)..."
	@cd packer-throwback && packer init . && \
		if [ -f throwback.auto.pkrvars.hcl ]; then \
			packer build -var "github_deploy_token=$$GITHUB_DEPLOY_TOKEN" -var-file=throwback.auto.pkrvars.hcl .; \
		else \
			packer build -var "github_deploy_token=$$GITHUB_DEPLOY_TOKEN" .; \
		fi
	@echo "==> Done. VM is in $(OUTPUT_DIR)/throwback/"

packer-clean:
	@echo "==> Stopping any running VMs under output/..."
	@$(VMRUN) list 2>/dev/null | tail -n +2 | while read vmx; do \
		vmx="$$(echo "$$vmx" | tr -d '\r')"; \
		if [ -n "$$vmx" ] && [ -f "$$vmx" ] && echo "$$vmx" | grep -q "$(OUTPUT_DIR)/"; then \
			echo "==> Stopping $$vmx"; \
			$(VMRUN) stop "$$vmx" hard || true; \
			sleep 2; \
		fi; \
	done
	@echo "==> Removing output/..."
	@rm -rf "$(OUTPUT_DIR)"
	@echo "==> Done."

clean: packer-clean

help:
	@echo "Throwback VM (Packer + VMware Fusion)"
	@echo ""
	@echo "  make        Build throwback VM (output/throwback/)"
	@echo "  make clean  Stop VM and remove output/"
	@echo "  make help   Show this help"
	@echo ""
	@echo "Prerequisite: Build source VM first: make -C ../packer-ubuntu"
	@echo ""
	@echo "Private netatalk clone: set GITHUB_DEPLOY_TOKEN (e.g. from gh), then make:"
	@echo "  export GITHUB_DEPLOY_TOKEN=\$$(gh auth token)"
	@echo "  make"
	@echo ""
