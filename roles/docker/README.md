# Ansible Role: `adnoctem.containers.docker`

Installs Docker Engine from Docker's apt repository on Debian 13 and Ubuntu 24.04 and 26.04, writes `/etc/docker/daemon.json` and adds existing
users to the `docker` group. It stops before changing anything on any other system.

```yaml
- name: Install Docker Engine
  hosts: container_hosts
  become: true
  roles:
    - role: adnoctem.containers.docker
      vars:
        docker_users:
          - deploy
```

The [usage guide][usage] describes installing, configuring, upgrading and taking over an existing install, and its troubleshooting section the
messages the role stops with. Every variable is described in the role's argument specification, which `ansible-doc` prints:

```shell
ansible-doc --type role adnoctem.containers.docker
```

> [!WARNING]
> Membership in the `docker` group is equivalent to root access on the host.

<!-- File references -->

[usage]: ../../docs/USAGE.md#install-docker-engine-on-a-new-host
