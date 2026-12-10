# Lima Platform

**A bloat-free, open-source local platform for provisioning reproducible Linux VMs and Kubernetes clusters on Apple Silicon using Lima and Make.**

Lima Platform provides a simple, automation-first way to spin up Linux virtual machines and multi-node Kubernetes clusters locally on Apple Silicon. It is designed for engineers who want fast, reproducible environments for infrastructure experimentation, platform engineering practice, and cluster operations. The focus is on repeatability, low friction, and operator-friendly workflows.

> **Ephemeral, localhost only.** These VMs and clusters are throwaway environments for a single Mac. They are not hardened and not meant for shared, long-lived, or production use. When something breaks, delete and recreate (`make vm-clean` / `make k8s-clean`, then `make vm` / `make k8s`).

---

## What You Get

- One-command provisioning of Linux virtual machines
- Kubernetes clusters bootstrapped via kubeadm
- Consistent L2 networking using socket_vmnet
- Simple Makefile-driven lifecycle operations:
  - make vm
  - make vm-clean
  - make k8s
  - make k8s-clean

> **Tested on:** Apple M3 Pro (12 cores, 36 GB RAM)

## Requirements

- macOS 14+ on Apple Silicon
- Admin rights on the Mac (`make vm` / `make k8s` prompt for your sudo password)
- Homebrew
- Xcode Command Line Tools (`make`, `git`, compiler; used to build socket_vmnet)
- Lima ≥ 1.2.x
- Go: install with Homebrew (`brew install go`) or the installer from [go.dev/dl](https://go.dev/dl/)
- Python 3.15

socket_vmnet is not a prerequisite: `make vm` and `make k8s` build and install it for you.

```bash
xcode-select --install
brew install lima
brew install go  # or use the installer from https://go.dev/dl/
go version       # verify
```

## Setup

Clone this repo:

```bash
git clone git@github.com:mikronixx/lima-platform.git
# or
git clone https://github.com/mikronixx/lima-platform.git
```

## Make targets

Run `make help` to list them.

| Target | What it does |
|--------|--------------|
| `make vm` | Sets up socket_vmnet, DHCP and `/etc/hosts`, then creates `mydev00` |
| `make vm-clean` | Deletes `mydev00` and its `/etc/hosts` entry |
| `make k8s` | Sets up socket_vmnet, DHCP and `/etc/hosts`, creates the 3 nodes, and installs Kubernetes with kubeadm |
| `make k8s-clean` | Deletes the 3 nodes and their `/etc/hosts` entries |
| `make test` | Runs the pre-commit checks (lint, YAML, spelling, secrets) on the whole repo |
| `make clean` | Removes the Python virtualenv and caches; VMs are not touched |

## What this changes on your Mac

`make vm` and `make k8s` ask for your sudo password and change these files on your Mac:

| Path | What happens | Removed by `vm-clean` / `k8s-clean`? |
|------|--------------|--------------------------------------|
| `/opt/socket_vmnet` | socket_vmnet is built from source and installed here (reinstalled on every run) | No |
| `/etc/sudoers.d/lima` | Lima's sudoers file, so Lima can start socket_vmnet | No |
| `/etc/bootptab` | Overwritten with DHCP reservations for all four hosts (a timestamped backup is kept next to it) | No |
| `/etc/hosts` | Host entries added for the VMs you create | Yes |
| `/tmp/socket_vmnet` | Source checkout used for the build | No |
| `~/.lima/<vm name>` | Lima's own files for each VM | Yes |

## Resources

Each VM gets 2 CPUs, 4 GiB of RAM and a 20 GiB disk.

| What you run | VMs | RAM | Disk |
|--------------|-----|-----|------|
| `make vm` | 1 | 4 GiB | 20 GiB |
| `make k8s` | 3 | 12 GiB | 60 GiB |
| Both | 4 | 16 GiB | 80 GiB |

Disk images grow as they are used, so actual disk use starts lower.

## What gets installed

| Component | Version | Where to change it |
|-----------|---------|--------------------|
| Guest OS | Debian 13 (trixie), latest cloud image | `ansible/roles/create_lima_vm/templates/lima.yml.j2` |
| Kubernetes (kubeadm, kubelet, kubectl) | Latest v1.35.x | `k8s_repo_version` in `ansible/group_vars/all.yml` |
| Calico (CNI) | v3.33.1 | `calico_manifest_url` in `ansible/group_vars/all.yml` |
| Pod network | `10.168.0.0/16` | `pod_network_cidr` in `ansible/group_vars/all.yml` |
| containerd | Latest `containerd.io` from Docker's apt repo | `ansible/roles/install_kubeadm_prereqs/tasks/main.yml` |
| VM size (CPU, RAM, disk) | 2 CPUs, 4 GiB, 20 GiB | `ansible/roles/create_lima_vm/templates/lima.yml.j2` |

## Create a single VM
Creates a fully configured VM using Lima with networking, hostname setup, and package updates.
```bash
# make help for a full list of options
cd lima-platform/
make vm  # Installs socket_vmnet, adds vm hostname to /etc/hosts, adds a MAC address to bootptab for DHCP,  creates a single vm, updates packages and reboots
```

## Start, Stop, or Restart your VM
Basic lifecycle operations for the VM created above.
```bash
limactl start mydev00
limactl stop mydev00
limactl restart mydev00
limactl shell mydev00
make vm-clean  # deletes mydev00 and its /etc/hosts entry
```

## Create a 3 node kubeadm managed Kubernetes cluster
Creates a 3 node Kubernetes cluster using Lima with networking, hostname setup, and package updates.
```bash
# make help for a full list of options
cd lima-platform/
make k8s # Installs socket_vmnet, adds hostnames to /etc/hosts, adds a bootptab file for DHCP,  creates a 3 node cluster, updates packages, reboots, and installs Kubernetes with kubeadm
ssh k8scp000 # Welcome to your cluster!
watch "kubectl get pod -A" # it takes about 8 min for your cluster to be ready
```

## Start, Stop, or Restart your cluster
Basic lifecycle operations for the cluster created above.
```bash
for n in k8scp000 k8sw000 k8sw001; do limactl start $n; done
for n in k8scp000 k8sw000 k8sw001; do limactl stop $n; done
for n in k8scp000 k8sw000 k8sw001; do limactl restart $n; done
make k8s-clean  # deletes the 3 nodes and their /etc/hosts entries
```

## Using the poc code, if you must

```bash
# Run from repo root, or adjust path as needed

limactl create --name vm-dhcp-bootp ./legacy/poc/vm-dhcp-bootp.yml -y
# Remove -y if you want to edit the configuration interactively
limactl start vm-dhcp-bootp
limactl shell vm-dhcp-bootp
```

## Stop or delete a VM with limactl

```bash
# Examples
limactl stop vm-dhcp-bootp
limactl delete vm-dhcp-bootp
limactl delete vm-dhcp-bootp --force
```

## Docs

- [Networking](docs/network.md): how VMs get fixed IPs and names (socket_vmnet, bootpd, /etc/hosts)
- [Users](docs/users.md): the VM user account, how Ansible logs in, and security notes

## Roadmap

- Update README to include Makefile and Ansible refactor to move limactl commands into ansible

## References

- [Lima documentation](https://github.com/lima-vm/lima)
- [Lima configuration YAML example](https://github.com/lima-vm/lima/blob/master/templates/default.yaml)
- [socket_vmnet (network helper)](https://github.com/lima-vm/socket_vmnet)
- [Debian Cloud Images](https://cloud.debian.org/images/cloud/)
