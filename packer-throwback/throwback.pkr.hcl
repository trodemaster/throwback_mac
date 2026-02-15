packer {
  required_version = ">= 1.7.0"
  required_plugins {
    vmware = {
      version = ">= 1.0.0"
      source  = "github.com/hashicorp/vmware"
    }
  }
}

variable "source_vmx_path" {
  type    = string
  # From throwback_mac/packer-throwback, packer-ubuntu is at ../../packer-ubuntu. Override in throwback.auto.pkrvars.hcl.
  # Fresh packer-ubuntu build uses vmware-iso_25.10; some builds use ubuntu_25.10.
  default = "../../packer-ubuntu/output/ubuntu_25.10/ubuntu_25.10.vmx"
}

variable "ssh_username" {
  type    = string
  default = "ubuntu"
}

variable "ssh_password" {
  type    = string
  default = "ubuntu"
}

variable "fusion_app_path" {
  type    = string
  default = "/Applications/VMware Fusion.app"
}

variable "headless" {
  type    = bool
  default = false
}

variable "output_directory" {
  type    = string
  # Relative to packer-throwback dir: put VM in throwback_mac/output/throwback
  default = "../output/throwback"
}

variable "github_deploy_token" {
  type      = string
  default   = ""
  sensitive = true
  # GitHub deploy token (or PAT) with repo read; used to clone trodemaster/netatalk. Set in throwback.auto.pkrvars.hcl or -var.
}

# VM name and network: match output/throwback VMX (custom vmnet4 = bridge to 192.168.0.0/24)
source "vmware-vmx" "throwback" {
  source_path       = var.source_vmx_path
  ssh_username      = var.ssh_username
  ssh_password      = var.ssh_password
  shutdown_command  = "sudo shutdown -P now"
  shutdown_timeout  = "5m"
  output_directory  = var.output_directory
  fusion_app_path   = var.fusion_app_path
  headless          = var.headless

  vmx_data_post = {
    "displayname"                  = "throwback"
    "ethernet0.connectiontype"     = "custom"
    "ethernet0.vnet"               = "vmnet4"
    "ethernet0.displayname"        = "en0 192.168.0.0/24"
  }
}

build {
  name    = "vmware-vmx"
  sources = ["source.vmware-vmx.throwback"]

  provisioner "file" {
    source      = "../netatalk/afp.conf"
    destination = "/home/ubuntu/afp.conf"
  }
  provisioner "file" {
    source      = "../netatalk/atalkd.conf"
    destination = "/home/ubuntu/atalkd.conf"
  }
  provisioner "file" {
    source      = "../netatalk/netatalk.service"
    destination = "/home/ubuntu/netatalk.service"
  }
  provisioner "file" {
    source      = "../netatalk/atalkd.service"
    destination = "/home/ubuntu/atalkd.service"
  }

  provisioner "shell" {
    environment_vars = [
      "GITHUB_DEPLOY_TOKEN=${var.github_deploy_token}"
    ]
    script = "scripts/configure.sh"
  }
}
