# ✅ TODOs - `ansible-collection-containers`

## ➕ Additions

- [ ] A logo in `adnoctem/artwork` for the Ansible collections, and the README header that shows it.

## ✏️ Planned Changes

- [ ] Remove the Release workflow's `bootstrap` input once `v0.1.0` exists, and narrow the Checkov `CKV_GHA_7` suppression in `.github/linters/.checkov.yaml`
      to the remaining `sha` input.
- [ ] Confirm on the first GitHub Actions run that the test systems boot on GitHub's runners as they do on Docker Desktop with WSL 2, and record the
      duration of a Molecule job.
- [ ] Apply the collection from AWX once it runs, with the collection listed in the project's `collections/requirements.yml`.
- [ ] Remove the `meta-runtime[unsupported-version]` skip in `.github/linters/.ansible-lint.yml` once ansible-lint knows ansible-core 2.21.
- [ ] Support the Red Hat family once it is needed and tested: its codenames, a repository task file for dnf and a test system.

## 💡 Ideas

- [ ] Rootless Docker Engine for hosts where no user should be root-equivalent. `docker-ce-rootless-extras` can be installed through
      `docker_packages`, but the role does not configure the per-user daemon.
- [ ] A test that reboots a host with Docker Engine installed, which containers cannot do: on a GitHub runner itself or in a local virtual
      machine.

## 🔗 Links
