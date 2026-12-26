# Ansible collection: Containers

Ansible collection for container engines, published as `adnoctem.containers`.

> [!WARNING]
> The roles date from 2023 and have not been tested since. Do not use them on a server yet.

## Roles

| Role     | What it does                                                                                  |
| -------- | --------------------------------------------------------------------------------------------- |
| `docker` | Installs Docker Engine from its official package sources and adds users to the `docker` group |

The repository still contains older roles that will be removed: `helm`, `microk8s`.

## Installation

The collection is not on Ansible Galaxy yet. Install it from this repository:

```shell
ansible-galaxy collection install git+ssh://git@github.com/adnoctem/ansible-collection-containers.git,main
```

## Usage

```yaml
- hosts: all
  become: true
  roles:
    - role: adnoctem.containers.docker
```

The variables of a role and their default values are in its `defaults/main.yml`.

## Contributing

See [CONTRIBUTING.md](docs/CONTRIBUTING.md) for the commit message format.

## License

[MIT](LICENSE)
