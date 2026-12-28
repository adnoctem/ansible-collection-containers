# `ansible-collection-containers` Architecture

`adnoctem.containers` is an Ansible collection of roles that install and run container engines. Each role configures one piece of software on a host
and is tested on its own, in containers that boot systemd, by a Molecule scenario of the same name. The collection has no plugins or modules and no
runtime dependencies on other collections.

## Repository Layout

| Path                     | Holds                                                                                                               |
| ------------------------ | ------------------------------------------------------------------------------------------------------------------- |
| `roles/`                 | One directory per role                                                                                              |
| `extensions/molecule/`   | The Molecule configuration, the test systems and one scenario per role                                              |
| `tests/requirements.yml` | The collections the tests need and the roles do not                                                                 |
| `meta/runtime.yml`       | The oldest ansible-core release the collection supports                                                             |
| `galaxy.yml`             | The collection's name, version and what its archive leaves out                                                      |
| `scripts/`               | The libsh loader, `release-create.sh`, which writes the release version and builds the archive, and `keys-check.sh` |
| `pyproject.toml`         | The test tools and the tested ansible-core releases, locked in `uv.lock`                                            |
| `docs/`                  | Usage and upgrade guides, architecture, contributing guidelines, security policy, code of conduct and TODOs         |
| `.github/`               | Workflows, linter configuration and the Renovate configuration                                                      |

## Roles

Every role follows the same shape, so that the next one is written and reviewed the same way:

- **`meta/argument_specs.yml`** describes every variable, its type, default and meaning. Ansible checks a play's values against it before the
  role's first task, and `ansible-doc --type role adnoctem.containers.<role>` prints it. It is the only reference for the variables; READMEs link to
  it instead of repeating it.
- **`defaults/main.yml`** holds the defaults the specification describes. A secret has no default and is marked required, so a missing one stops the
  role before it changes anything.
- **`vars/main.yml`** holds the values a user does not change: supported releases, package names, file paths. Its variables start with `__<role>_`.
- **`tasks/main.yml`** imports one file per stage, starting with `preflight.yml`, which checks the host and whatever the argument specification cannot,
  and stops with a message naming what is wrong.
- **Handlers** restart a service once at the end of the play, however many tasks changed its configuration.

A role supports exactly the systems it is tested on and checks for them by release codename. Support for another family, such as Red Hat, would add
its codenames, a task file per stage that differs, such as the package repository, and a test system in the inventory; nothing in a role assumes
there is only one family beyond the stage files that call apt.

## `docker`

Installs Docker Engine from Docker's apt repository on Debian 13 and Ubuntu 24.04 and 26.04, the systems Docker supports with a repository per
codename.

- **Repository.** The repository is a deb822 file, `/etc/apt/sources.list.d/docker.sources`, written by `ansible.builtin.deb822_repository`. Docker's
  signing key is shipped with the role in `files/docker.asc` and written into that file as `Signed-By`, so apt trusts the key for Docker's
  repository only and the host never downloads a key it then has to trust. The shipped key has the fingerprint
  `9DC8 5822 9FC7 DD38 854A E2D8 8D81 803C 0EBF CD88`.
- **Conflicts.** Before installing, the role removes the packages Docker's installation guide lists as conflicting, and the apt source files that
  Docker's earlier guide and the 2023 version of this role created. Two sources for the same repository with different keys make every
  `apt-get update` fail.
- **Packages** are installed with `state: present` by default, so upgrades come from the host's package updates rather than from a role run.
- **Configuration.** The role owns `/etc/docker/daemon.json` and writes it from `docker_daemon_options`. The installed `dockerd --validate` checks a
  new file before it replaces the old one, so an invalid option fails the run instead of the daemon's next start. A change restarts the daemon once.
- **Access.** `docker_users` adds existing users to the `docker` group, which is root-equivalent. The role creates no users and stops if one is
  missing.
- **Not covered.** Rootless mode, Swarm, registry credentials and the packet filter rules Docker writes. Published ports bypass ufw and firewalld,
  which the usage guide describes.

## Tests

### Molecule scenarios

The tests use Molecule's ansible-native configuration in `extensions/molecule/`. There is no Molecule driver: the playbooks in `resources/` start
and remove the test systems with `community.docker.docker_container`, and Ansible reaches them with the `community.docker.docker` connection.

- **`config.yml`** is shared by every scenario. It names the inventory and the shared playbooks and sets the sequence: destroy, syntax, create,
  prepare, converge, idempotence, verify, destroy. Idempotence applies the role a second time and fails on any task that reports a change.
- **`inventory.yml`** lists the test systems and their images, pinned by digest. Every scenario starts its own containers, named
  `molecule-<scenario>-<system>`, so no role sees another's changes.
- **`default/`** tests the test systems themselves: systemd boots, cgroup v2 is mounted and `systemd-modules-load` is the only failed unit.
- **`<role>/`** holds a role's `converge.yml` and `verify.yml`, and a `prepare.yml` when the role needs a starting state. `verify.yml` checks the
  result on the system - services, files, the software working - and that the role refuses wrong input without changing anything.

The three systems of a scenario run side by side in one Ansible run. `make test` sets `ANSIBLE_HOME` to `.cache/ansible`, so the collection
Molecule installs for a run stays inside the repository and never reaches the collection path of the machine's own playbooks.

### Test systems

The images are Jeff Geerling's `docker-<system>-ansible` images, which boot systemd as PID 1. They run privileged, with a private cgroup namespace,
and with a command that makes systemd start on every Docker host:

```shell
[ "$(stat -fc %T /sys/fs/cgroup)" = cgroup2fs ] || umount /sys/fs/cgroup; exec /lib/systemd/systemd
```

The images declare `/sys/fs/cgroup` as a volume. In a private cgroup namespace Docker mounts the container's cgroup2 file system there, and the
empty volume then covers it: systemd finds no cgroup2, tries cgroup v1 and exits with 255. The command removes the volume's mount when it covers
the cgroup2 file system and does nothing otherwise. The images' own instructions bind the host's `/sys/fs/cgroup` with the host's cgroup namespace
instead, which fails on Docker Desktop, because its cgroup tree has no directory for the container. The private namespace also keeps the
container's cgroups out of the host's tree.

`/var/lib/docker` and `/var/lib/containerd` are volumes, so a Docker Engine under test keeps its data outside the container's overlay file system.

### What containers cannot test

A privileged container shares the kernel with every other container on the same Docker host, including Docker Desktop's other workloads. A test
must therefore not change kernel settings, load modules or write packet filter rules that reach beyond its container. Settings of the container's
own network namespace, such as its packet filter rules and forwarding, stay inside it; the kernel may still load a module a test asks for, such as
a netfilter module, and a loaded module is shared with the whole Docker host.

Containers do not test a reboot, real packet filtering on the host's interfaces, kernel parameters or a network outside the Docker host; the
runner tests below cover the second and third.

The Docker Engine under test creates its bridge, its packet filter rules and its forwarding setting in the container's network namespace. The
`docker` role needs nothing else to be proven: that the service is enabled is checked, that it starts after a reboot is not.

### Runner tests

What only a machine of its own can prove - kernel parameters, packet filter rules on the host's interfaces - is tested by the playbooks in
`tests/runner/`, when a repository has any. `make test-runner` builds and installs the collection, applies each playbook to the machine it runs
on, applies it a second time and fails if that run changes anything. The Testing workflow runs it in the `runner` job on a GitHub-hosted runner,
a virtual machine that is discarded after the job.

Both the target and `tests/runner/guard.yml`, which every playbook imports first, refuse to run anywhere else: the target unless
`GITHUB_ACTIONS` is `true` and `RUNNER_ENVIRONMENT` is `github-hosted`, the guard also in a container, in WSL and on a machine that hosts
virtual machines. A repository without such playbooks passes the job at once.

## Build and Distribution

`make build` builds `dist/adnoctem-containers-<version>.tar.gz` with `ansible-galaxy collection build`; `build_ignore` in `galaxy.yml` leaves out
the tests, the development tools and the contributor documents.

A release is a GitHub release with that archive and `CHECKSUMS_SHA256.txt` attached. Testing dispatches the Release workflow after a green
push. Release checks for an existing version first: with none it publishes nothing and says so, and the first version, 0.1.0, is published by
dispatching it by hand with `bootstrap`. After that, semantic-release works out the next version from the commits and hands it to
`scripts/release-create.sh`, which refuses any version outside `0.x`, writes it into `galaxy.yml`, builds the archive and lists its checksum;
semantic-release then commits `galaxy.yml` and `CHANGELOG.md`. The script reads the collection's namespace and name from `galaxy.yml` and is the
same in every `ansible-collection-*` repository. It is built on [libsh][libsh], which the workflows clone at the pinned tag and check against the
commit it points at. The collection is not published to Ansible Galaxy.

### Signing keys

`.github/signing-keys.txt` lists the apt signing keys the roles ship, with the vendor's `InRelease` file each has to verify and the URLs the vendor
publishes it at. Every week the Signing keys workflow runs `scripts/keys-check.sh`, which checks that each shipped key still verifies the current
`InRelease` file, as apt on a host does, compares its fingerprints and expiry dates with the published key, and warns when the signing key expires
within 60 days. A published key that differs and verifies the repository is proposed in a pull request with both sets of fingerprints, for a person
to review; a shipped key that no longer verifies fails the run. `make keys-check` runs the same check locally without changing anything.

<!-- Third-party -->

[libsh]: https://github.com/adnoctem/libsh
