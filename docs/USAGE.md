# `ansible-collection-containers` Usage

The collection `adnoctem.containers` installs and configures container engines on servers. Its one role, `docker`, installs Docker Engine on
Debian 13 and on Ubuntu 24.04 and 26.04. This guide covers installing the collection, applying the role, changing its configuration and taking
over a host that already runs Docker.

See the [README][readme] for an overview. Review the [security policy][security] before sharing diagnostics.

- [Get started][get_started]
- [Configure the roles][configure_the_roles]
- [Common tasks][common_tasks]
- [Advanced use][advanced_use]
- [Troubleshooting and recovery][troubleshooting_and_recovery]

## Get started

**On the machine that runs Ansible** you need ansible-core 2.21 or 2.22, the releases the roles are tested on, and SSH access to the hosts.

**On each host** you need one of the supported systems with systemd, Python 3 and a user that may become root:

| System       | Codename   |
| ------------ | ---------- |
| Debian 13    | `trixie`   |
| Ubuntu 24.04 | `noble`    |
| Ubuntu 26.04 | `resolute` |

The role reaches `download.docker.com` from the host, so the host needs outbound HTTPS.

Install the collection from its repository. It is not published on Ansible Galaxy:

```shell
ansible-galaxy collection install git+ssh://git@github.com/adnoctem/ansible-collection-containers.git,main
```

In a project, list it in `collections/requirements.yml` instead, pinned to a release tag once one exists:

```yaml
collections:
  - name: git@github.com:adnoctem/ansible-collection-containers.git
    type: git
    version: main
```

A playbook that installs Docker Engine with the defaults:

```yaml
- name: Install Docker Engine
  hosts: container_hosts
  become: true
  roles:
    - role: adnoctem.containers.docker
```

```shell
ansible-playbook --inventory inventory.yml docker.yml
```

The run ends without failed tasks. On the host, the daemon answers:

```shell
sudo docker info --format '{{ .ServerVersion }} {{ .LoggingDriver }} {{ .LiveRestoreEnabled }}'
```

It prints the Docker Engine version followed by `local true`. Running the playbook a second time reports no changes.

## Configure the roles

Each role checks its variables against its argument specification before it changes anything, and stops with the name of a variable that has the
wrong type or value. The specification is the reference for every variable, its default and what it does:

```shell
ansible-doc --type role adnoctem.containers.docker
```

Set the variables where Ansible's precedence puts them for your inventory, usually in `group_vars/` or in the play. The defaults are written in each
role's `defaults/main.yml`.

The `docker` role takes no secrets. A role that needs one declares it as required, without a default, and stops before its first change when it is
missing.

## Common tasks

### Install Docker Engine on a new host

Apply the role as shown in [Get started][get_started]. It:

1. stops unless the host runs a supported system with systemd, and unless every user in `docker_users` exists;
2. removes the distribution's own Docker packages, such as `docker.io`, `containerd` and `runc`, and the apt sources of an earlier install;
3. writes Docker's apt repository to `/etc/apt/sources.list.d/docker.sources`, with Docker's signing key inside the file;
4. installs `docker-ce`, `docker-ce-cli`, `containerd.io`, `docker-buildx-plugin` and `docker-compose-plugin`;
5. writes `/etc/docker/daemon.json` from `docker_daemon_options`, checked with `dockerd --validate` first;
6. starts Docker Engine, enables it at boot and adds the users in `docker_users` to the `docker` group.

Removing the distribution's packages keeps `/var/lib/docker`, so images, containers and volumes stay.

### Give a user access to Docker

> [!WARNING]
> Membership in the `docker` group is equivalent to root access on the host: a member can start a container that mounts `/`. Add only users who
> are trusted with root.

List existing users in `docker_users`; the role creates none:

```yaml
docker_users:
  - deploy
```

The membership applies to the user's next login. Check it with `id --name --groups deploy`. Removing a user from the list does not remove them
from the group.

### Change the daemon configuration

`docker_daemon_options` is written to `/etc/docker/daemon.json` as JSON. The role owns that file: options set there by hand are replaced on the next
run. Give the complete set of options, because a value in the play replaces the default dictionary rather than merging with it:

```yaml
docker_daemon_options:
  log-driver: local
  live-restore: true
  default-address-pools:
    - base: 10.200.0.0/16
      size: 24
```

The defaults keep container logs rotated (`log-driver: local`) and containers running while the daemon restarts (`live-restore: true`). Swarm
mode cannot run with `live-restore`; set it to `false` before you enable Swarm.

A changed file is checked with `dockerd --validate` before it replaces the old one, and the daemon is restarted at the end of the play. A file
that fails the check fails the run and leaves the running configuration in place.

### Upgrade Docker Engine

With the default `docker_packages_state: present`, the role installs the packages once and leaves upgrades to the host's package updates, such as
`apt-get upgrade` or unattended upgrades. To upgrade with every run instead, set:

```yaml
docker_packages_state: latest
```

An upgrade restarts the daemon. With `live-restore: true`, running containers keep running through the restart.

### Take over a host that already runs Docker

Apply the role as for a new host. It removes the packages the distribution ships under other names, and the apt sources earlier installs left
behind: `docker.list` from Docker's earlier instructions, `download_docker_com_linux_debian.list` or `download_docker_com_linux_ubuntu.list` from
the 2023 version of this role, and the old key `/etc/apt/keyrings/docker.gpg`. Packages already installed from Docker's repository are kept.

Read `/etc/docker/daemon.json` first and copy every option you need into `docker_daemon_options`, because the role replaces the file.

## Advanced use

### Install from a mirror

Point `docker_apt_repository_url` at a mirror with the same layout as `https://download.docker.com/linux`. The role appends `debian` or `ubuntu`
and uses the host's codename as the suite. `docker_apt_signing_key` takes another ASCII-armored key if the mirror signs with its own.

### Choose the installed packages

`docker_packages` lists what is installed. Leave out a plugin you do not need, or add `docker-ce-rootless-extras`. The role sets up the root
daemon only; rootless mode is not configured.

### Keep containers behind the host's firewall

Docker writes its own packet filter rules. A port published with `--publish 8080:80` is reachable from outside even when ufw or firewalld blocks
it, because Docker's rules see the traffic first. Publish a port only on the loopback address, as `--publish 127.0.0.1:8080:80`, when a service
on the host, such as a tunnel or a reverse proxy, is the one that forwards to it.

## Troubleshooting and recovery

### The role stops on the first task

`Stop unless the host runs a supported release with systemd` names the system it found. The role supports only the systems in
[Get started][get_started]; on any other it stops before changing anything.

### The role stops because a user does not exist

`docker_users` names a user that the host does not know. Create the user first, for example with your user management role, or remove it from the
list. Nothing was changed.

### apt reports conflicting `Signed-By` values for download.docker.com

Another file in `/etc/apt/sources.list.d/` points at Docker's repository with another key. The role removes the files earlier installs are known to
leave; find the remaining one with `grep -rl download.docker.com /etc/apt/sources.list.d/`, remove it and apply the role again.

### Docker Engine does not start after a change

Check the daemon's log with `journalctl --unit docker.service --since -10min`. The role checks `daemon.json` before writing it, so a failure after
a valid configuration usually comes from the host, such as a full disk or a missing kernel feature. Fix the cause and start the service with
`systemctl start docker.service`, or apply the role again.

<!-- INTERNAL REFERENCES -->

<!-- File references -->

[get_started]: #get-started
[configure_the_roles]: #configure-the-roles
[common_tasks]: #common-tasks
[advanced_use]: #advanced-use
[troubleshooting_and_recovery]: #troubleshooting-and-recovery
[readme]: ../README.md
[security]: SECURITY.md
