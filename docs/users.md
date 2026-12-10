# Users in Lima VMs

> **Ephemeral, localhost only.** Everything described here is a throwaway environment on a single Mac. Not hardened; not for shared, long-lived, or production use.

When you launch a Lima VM with this configuration, the guest user account is created to **match the host user**:

- **Same username** as the person who runs `limactl start`.
- **Same UID** as on the host.
- **Home directory** is `/home/<username>.linux` (Lima's default), not the same path as on your Mac.
- **Passwordless sudo** is enabled for that user.

This is not custom to our setup — it is Lima’s **default behavior**.

______________________________________________________________________

## How it works

- At first boot, Lima builds a small ISO (`cidata.iso`) that contains [cloud-init](https://cloud-init.io/) configuration.

- Inside this, the `user-data` template from the Lima project tells cloud-init to:

  - Create a user with your **host username** and **UID**.
  - Allow that user to run `sudo` without being asked for a password.
  - Lock the account password (so login is only via key).
  - Copy your host SSH public keys into that user’s `~/.ssh/authorized_keys` if this condition is met:

  ```yaml
  ssh:
    loadDotSSHPubKeys: true
  ```

This ensures:

- File ownership lines up correctly between host and VM when you mount directories.
- You can SSH in right away with your existing keys.
- You don’t need to set or type a password.

______________________________________________________________________

## How Ansible logs in

The inventory (`ansible/inventory/inventory.ini`) sets no `ansible_user`, so Ansible connects to each VM over SSH as **your Mac username**, using the keys Lima copied into the VM. Tasks that need root use the passwordless sudo described above.

______________________________________________________________________

## Security note

Passwordless sudo, combined with SSH host-key checking being turned off in `ansible/ansible.cfg`, is fine for a throwaway local lab. Don't copy this pattern to shared or long-lived machines.

______________________________________________________________________

## Reference: Lima default `user-data`

Simplified from Lima’s [cidata template (v2.3.0)](https://github.com/lima-vm/lima/blob/v2.3.0/pkg/cidata/cidata.TEMPLATE.d/user-data), Linux guests with passwordless sudo:

```yaml
users:
- name: "{{.User}}"
  uid: "{{.UID}}"
  homedir: "{{.Home}}"
  shell: {{.Shell}}
  sudo: ALL=(ALL) NOPASSWD:ALL
  lock_passwd: true
  ssh-authorized-keys:
  - <each of your SSH public keys>
```
