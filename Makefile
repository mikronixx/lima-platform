# Makefile: single dev VM and 3-node kubeadm cluster on Lima + socket_vmnet
# Day-to-day VM control (start/stop/restart/shell) is plain limactl; see README.
.DEFAULT_GOAL := help
SHELL := /bin/bash

VM          := mydev00
NODES       := k8scp000 k8sw000 k8sw001
ANSIBLE_DIR := ansible
VENV        := $(abspath $(ANSIBLE_DIR)/.venv)
PLAYBOOK     = cd "$(ANSIBLE_DIR)" && PATH="$(VENV)/bin:$$PATH" ansible-playbook

.PHONY: help test clean venv vm vm-clean k8s k8s-clean

help: ## show this help
	@awk -F':.*## ' '/^[a-z][a-z-]*:.*## /{printf "  make %-10s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

test: ## run pre-commit on the whole repo
	pre-commit run --all-files --show-diff-on-failure

clean: ## remove venv, Python/Ansible caches, pre-commit envs (VMs untouched)
	rm -rf "$(VENV)" .ansible ansible/.ansible
	find . -path ./.git -prune -o -name __pycache__ -type d -prune -exec rm -rf {} +
	find . -path ./.git -prune -o \( -name '*.py[co]' -o -name '*.retry' \) -type f -delete
	-pre-commit clean

venv:
	@test -x "$(VENV)/bin/ansible-playbook" || { \
	  python3 -m venv "$(VENV)" && \
	  "$(VENV)/bin/pip" install --quiet --upgrade pip -r "$(ANSIBLE_DIR)/requirements.txt"; }

vm: venv ## socket_vmnet + dhcp + dns, create mydev00
	$(PLAYBOOK) -K playbooks/create_vm.yml
	limactl start --name $(VM) single-vm/$(VM).yml -y
	limactl restart $(VM)

vm-clean: venv ## delete mydev00 and its /etc/hosts entries
	-limactl delete --force $(VM)
	$(PLAYBOOK) -K playbooks/delete_vm.yml

k8s: venv ## socket_vmnet + dhcp + dns, 3 nodes, kubeadm
	$(PLAYBOOK) -K playbooks/create_cluster.yml
	for n in $(NODES); do limactl start --name $$n k8snodes/$$n.yml -y; done
	for n in $(NODES); do limactl restart $$n; done
	$(PLAYBOOK) playbooks/create_kubeadm.yml

k8s-clean: venv ## delete the 3 nodes, their dhcp and /etc/hosts entries
	-for n in $(NODES); do limactl delete --force $$n; done
	$(PLAYBOOK) -K playbooks/delete_cluster.yml
