# `ansible-collection-containers` Security Policy

## Reporting a Vulnerability

Report suspected vulnerabilities privately to [info+ansible-collection-containers@adnoctem.co][report_contact]. Do not open a public issue with exploit details, credentials
or private system information before maintainers have had an opportunity to assess the report.

Useful reports include the affected version, a minimal reproduction using synthetic data, the expected and the observed behavior, the likely impact and the
access it requires, and a contact address for follow-up.

Remove secrets, tokens and unrelated personal information from examples and logs. If a credential has already been exposed, revoke or rotate it at the service
that issued it; deleting a file or log does not invalidate it.

Maintainers will assess the report, discuss reproduction or mitigation as needed, and coordinate a fix and public disclosure when appropriate. This project is
maintained on a best-effort basis and does not promise a fixed response or remediation deadline.

## Versions and Fixes

`ansible-collection-containers` is in pre-1.0 development. Fixes target the current development line and are published in a new release; earlier releases do not receive
backports. Minor releases may contain breaking changes - read the release notes before upgrading, and pin a version for reproducible deployments.

## Verifying Releases

A release is a GitHub release of this repository with the collection archive, `adnoctem-containers-<version>.tar.gz`, attached. The archive is not
signed. Install from the release's tag through Git, or check the archive against one you build from the same tag with `make build`. The collection
is not published to Ansible Galaxy; a collection of that name there is not ours.

## Trust and Privilege Boundaries

- **The roles run as root** on the hosts they are applied to, through `become`. Whoever can run a playbook with this collection against a host
  controls that host.
- **The `docker` group is root-equivalent.** The `docker` role adds only the users listed in `docker_users`, and only users who already exist.
- **Package sources.** The `docker` role trusts Docker's apt repository through the signing key shipped in the role, fingerprint
  `9DC8 5822 9FC7 DD38 854A E2D8 8D81 803C 0EBF CD88`, which apt applies to that repository only. The host downloads no key.
- **Published container ports bypass the host's firewall**, because Docker writes its own packet filter rules ahead of ufw and firewalld. The usage
  guide describes how to keep a service reachable only from the host.
- **Tests run privileged containers** on the developer's Docker host and in CI. They share that host's kernel; the tests change nothing outside
  their containers on purpose, but a privileged container is not an isolation boundary.

## Secrets and Diagnostics

No secret is accepted as a command-line flag or written to a log. The roles read secrets from Ansible variables, which belong in Ansible Vault or the
credential store of AWX, never in an inventory in plain text. A role that needs a secret has no default for it and stops before its first change
when it is missing, and the tasks that handle it do not log their values. The `docker` role takes no secrets.

Before sharing the output of a failed run, check it for host names, addresses and user names you do not want to publish.

<!-- Contact links -->

[report_contact]: mailto:info+ansible-collection-containers@adnoctem.co
