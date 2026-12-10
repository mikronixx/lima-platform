# Networks in Lima VMs

> **Ephemeral, localhost only.** Everything described here is a throwaway environment on a single Mac. Not hardened; not for shared, long-lived, or production use.

Every VM in this repo uses `vmType: vz` (Apple's [Virtualization.framework](https://developer.apple.com/documentation/virtualization)) and is attached to a shared network provided by [socket_vmnet](https://github.com/lima-vm/socket_vmnet). This page explains how VMs get predictable IPs and names.

______________________________________________________________________

## Two interfaces per VM

Each VM has two network interfaces:

| Interface | Network | Used for |
|-----------|---------|----------|
| `eth0` | Lima's default network | Outbound internet access. `limactl shell` and port forwarding are handled by Lima and don't depend on the shared network. |
| `lima0` | socket_vmnet shared network, `192.168.105.0/24` | Node-to-node traffic and `ssh` from your Mac. This is the IP every host below is known by. |

The shared network comes from this line in the VM template (`ansible/roles/create_lima_vm/templates/lima.yml.j2`):

```yaml
networks:
  - lima: shared
    macAddress: {{ lima_mac }}  # must match /etc/bootptab
```

______________________________________________________________________

## DHCP and MAC addresses

- IPs on the shared network are handed out by **macOS's own DHCP server, `bootpd`**, not by Lima.
- `bootpd` reads reservations from **`/etc/bootptab`** on your Mac. `make vm` and `make k8s` write that file and restart `bootpd`.
- Each VM is created with a **fixed MAC address** (`de:ad:be:ef:00:0x`). The reservation in `/etc/bootptab` maps that MAC to a fixed IP, so a VM always comes up at the same address.

______________________________________________________________________

## Hosts

| Host | IP | MAC | Created by |
|------|----|-----|------------|
| `mydev00` | 192.168.105.105 | de:ad:be:ef:00:05 | `make vm` |
| `k8scp000` | 192.168.105.101 | de:ad:be:ef:00:01 | `make k8s` (control plane) |
| `k8sw000` | 192.168.105.102 | de:ad:be:ef:00:02 | `make k8s` (worker) |
| `k8sw001` | 192.168.105.103 | de:ad:be:ef:00:03 | `make k8s` (worker) |

These are defined in `ansible/inventory/inventory.ini`.

______________________________________________________________________

## Name resolution

There is no DNS server; names resolve through `/etc/hosts`:

- **On your Mac:** `make vm` / `make k8s` add the hosts above to `/etc/hosts`. `make vm-clean` / `make k8s-clean` remove them.
- **Inside the VMs:** on first boot, each VM adds its own entry (and, for the cluster, the other nodes' entries) to its `/etc/hosts`.

______________________________________________________________________

## Kubernetes pod network

The cluster's pod network is `10.168.0.0/16` (set in `ansible/group_vars/all.yml`). It is chosen so it does not overlap the `192.168.105.0/24` node network. Calico is the CNI.

______________________________________________________________________

## Summary

- VMs use `vz` and attach to socket_vmnet's shared network (`192.168.105.0/24`) alongside Lima's default network.
- macOS `bootpd` assigns shared-network IPs from `/etc/bootptab`, keyed on each VM's fixed MAC address, so IPs are predictable.
- Hostnames resolve through `/etc/hosts`, on the Mac and inside each VM.
- Pods use `10.168.0.0/16`, separate from the node network.
