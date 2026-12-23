---
name: identity-separation
description: Keep reusable layers free of this homelab's identity while deployment roots keep theirs. Use when adding a variable, a default, an example, a test value, or a doc that names a server, a pool, an account, or a domain, when an example reads like one specific installation, or when asked to make an element reusable or generic without losing the deployment.
---

# Identity separation

- **IS:** deciding which layer of this repository may carry deployment
  identity, and how to neutralize the layers that may not.
- **Out of scope:** secrets placement (`docs/sops.md` and the SOPS tasks),
  host terminology (AGENTS.md), prose style (`docs/writing.md`).

## The principle

A reusable element stays usable without taking on the identity of this
homelab. Another installation changes only its local inputs and the
element still works. A deployment root exists to describe one target, so
its identity is its job, not a leak.

## The layer table

| Layer | What belongs there |
| --- | --- |
| Modules, tests, examples, variable defaults | Neutral values: mocks in tests (`mockadmin`), placeholders in examples (`RUSTFS_ACCESS_KEY`), chart defaults, fictive names. No server name, pool, account, or domain chosen for this homelab. |
| Deployment roots (`truenas/gen8`, `bootstrap/truenas/gen8`) | Target identity: root names, pool names (`tank/`), app dataset paths. Precedent: `rustfs_app_dataset` defaults to `tank/rustfs`. |
| Local inputs (git-ignored tfvars, `*.sops.yaml`) | The real values: hostnames, usernames, passwords, certificate IDs. |
| Documentation | A generic page with fictive names (`docs/truenas-tls.md`) plus a runbook explicitly marked Gen8 (`docs/runbooks/truenas-acme-ovh.md`). |

## The test

Before adding a value or name, ask: can another installation use this
element by changing only its local inputs? If yes, the element carries no
identity of its own. If the element is the target itself, a root
named for a node or a dataset under the pool, identity is correct.
Moving it out adds inputs without adding reuse.

## Applied twice, as reference

- Certificate issuance: `acme.name_prefix` defaults to `truenas`, and
  the Gen8 prefix arrives by local tfvars. The privileged bootstrap
  creates the objects and publishes numeric IDs. The storage root consumes
  an ID (`rustfs_app_certificate_id`) instead of credentials or a data
  source. The generic TLS page and the Gen8 runbook split the audience.
- The `restic-rest-server` application: tests assert on `mockuser`, the
  tfvars example
  writes `BACKUP_USER` and `RESTIC_BACKUP_PASSWORD`, and
  `rest_server_app_dataset` keeps its deployment default `tank/restic`
  like the RustFS pattern.

## Gotchas

- A personal default inside reusable logic leaks into every consumer's
  plan even when the consumer overrides it. Neutralize the default or
  require the input when the feature turns on.
- A placeholder belongs in examples and docs, never in a default. A
  placeholder default breaks the first plan. A default is either
  neutral and sensible or absent.
- Prefer an ID over a credential: pass the numeric ID of an object the
  privileged root created. Never widen a provider's scope to read a
  reusable copy of a secret, and never read secrets back with a data
  source.
- Don't over-neutralize. The deployment root may keep its names. The
  fix for a smelly name is moving it one layer, not deleting it from
  the repository.
