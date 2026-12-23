# Install the RustFS application on the Gen8

The storage root installs RustFS from the TrueNAS catalog and publishes its
S3 API. It can also install the optional Restic backup server. This runbook
covers RustFS. See the [Restic runbook](truenas-install-restic-rest-server.md).
The RustFS root owns the buckets, the users, and the policies.

## Prepare the inputs

Get owner approval before the plan, the apply, and every live check. Mock
tests don't prove the application's behavior.

1. Set `provision_apps = true` in
   `terraform/bootstrap/truenas/gen8/gen8.local.auto.tfvars`.
2. Run `task tf:truenas-gen8-bootstrap-plan`, review it, and apply. The
   provisioner needs the apps roles before the storage root plans the
   application.
3. Add a `rustfs` entry to `datasets` with `share_type = "APPS"`.
4. Mint the admin key pair outside OpenTofu and store it in a password
   manager. Use an access key of 3 to 20 characters and a secret key of 8 to
   40.
5. Enter the pair in both Gen8 tfvars files. The storage root and the RustFS
   root read the same values.
6. Fill the `rustfs_app_*` block in the storage tfvars. Set the version to
   the one the catalog offers, `1.1.47` at the last check. A missing version
   fails the apply with `Version ... not found`.
7. Select a TrueNAS certificate that covers the RustFS DNS name. To use a
   managed wildcard, [issue certificates with OVH DNS](truenas-acme-ovh.md).
   Set `rustfs_app_certificate_id` to the certificate ID.
8. Allow the API port only from the operator and Talos networks in the NAS
   firewall. The chart publishes the port on every interface and accepts only
   a wildcard bind address.
9. Copy `terraform/rustfs/gen8/gen8.local.auto.tfvars.example` to
   `gen8.local.auto.tfvars` in that root. Set `rustfs_endpoint` to the
   HTTPS URL for the certificate's DNS name and the API port.
   Set quotas and enter a separate key pair per bucket.
   Make the name resolve to the NAS for OpenTofu and every client.
10. Run `task tf:init` once. It downloads the RustFS provider.

The provider has no data source for the catalog version, so it stays a pinned
input. Read it from the TrueNAS Apps catalog before the first apply.

## Install the application

```sh
task tf:truenas-gen8-plan
```

Expect the Docker configuration, catalog configuration, and application.
Stop on any deletion or replacement. The plan masks application `values`
because they include both keys.

After approval, run the apply. Review its fresh plan against the same
criteria before confirming:

```sh
task tf:truenas-gen8-apply
```

After installation, setting `rustfs_app_enabled = false` plans removal.
Don't use it to stop the application temporarily.

## Create the buckets and users

Trust the issuing certificate authority on the OpenTofu machine and each
client. For a private authority, install its public CA certificate or set
`SSL_CERT_FILE` to the `PEM` bundle for the RustFS task. Keep `rustfs_ssl = true`
and `rustfs_insecure = false`.

Before planning the buckets, set `RUSTFS_URL` to the configured endpoint and
check the health route without credentials:

```sh
curl --fail --silent --show-error "$RUSTFS_URL/health"
```

If the issuing authority isn't in the system trust store, add `--cacert`
with the public CA bundle to the `curl` command.

If your local tfvars use `quota_bytes`, replace it with `quota_gib` and divide
the old value by `1073741824`. Keep the bucket names and access keys unchanged.
For `wal-g` and `loki`, carry over `s3:DeleteObject` in
`additional_object_actions` to keep their existing permissions.

Each bucket gets one user, one policy, and one quota. The default policy
allows bucket listing and object reads, writes, and multipart uploads.
Add actions only when the client needs them. The `k8s-backups` policy is
provisional until you choose its backup tool.

Before planning, set `PLAN` to an absolute path in a private directory.
Keep the plan out of Git:

```sh
task tf:rustfs-gen8-plan -- -out="$PLAN"
```

The plan checks cluster and disk health and fails when the cluster or a
disk is offline. It fails if a bucket's `location_constraint` differs
from the server region. Omit the constraint in the server's own region.
`us-east-1` is the default and isn't an accepted value. Use `EU` for
`eu-west-1`. Review any warnings about buckets missing from the catalog.
The root exports no outputs, so the first plan may remove old state outputs.

Stop on any deletion or replacement. Removing or renaming an entry plans
bucket destruction. Changes to Object Lock, the namespace, or creation
options such as tags plan replacement. Keep `force_destroy` off to protect
non-empty buckets. Removing a configured `versioning` value suspends
versioning.

After separate approval, apply this exact plan and remove the private
plan file after use:

```sh
task tf:rustfs-gen8-apply -- "$PLAN"
```

## Check the result

After the TrueNAS apply:

- The installed chart version matches the pin, and the application is healthy.
- The API answers over verified HTTPS at the configured DNS name and port.
- The console port isn't published unless `rustfs_app_web_published = true`.
- User `568` can write to `/mnt/tank/rustfs`.

After the RustFS apply, test each key with throwaway objects:

- Each key performs its required actions on its own bucket.
- Each key fails to reach the other buckets.
- No key can administer its own bucket.
- Every quota is positive and leaves headroom on `tank` for snapshots and the
  other datasets.

## Test the console

Get owner approval before each firewall change, live plan, apply, or live
check. The toggle can redeploy RustFS. Don't apply the RustFS buckets root.

1. Restrict the console port to the authorized operator host or network in the
   NAS firewall before publishing it. The port defaults to `30293`. The chart
   binds it to all interfaces. Keep Talos on the API port only.
2. Set `rustfs_app_web_published = true` in
   `terraform/truenas/gen8/gen8.local.auto.tfvars`.
3. Run `task tf:truenas-gen8-plan`. Stop on app replacement or unrelated changes.
4. After approval, run `task tf:truenas-gen8-apply`. Review the fresh plan
   against the same criteria before confirming.
5. From an authorized browser, open `https://<certificate-covered-name>:30293`.
   Use the configured port if it differs. Don't bypass certificate errors.
6. Confirm that a client outside the allowed network can't reach the port.
7. Select **Key Login**. Enter the existing RustFS admin access key and secret
   key from the password manager, not a TrueNAS login or a bucket key.

### Close the console

1. Block operator access to the console port while keeping other clients blocked.
2. Set `rustfs_app_web_published = false` or remove the override. Keep
   `rustfs_app_enabled = true`.
3. Repeat the approved TrueNAS plan and apply steps. Stop on app replacement
   or unrelated changes.
4. In TrueNAS Apps, check the RustFS network settings. Confirm the console port
   is exposed to the container only, not published on the NAS. A failed browser
   connection alone doesn't prove the port is unpublished.
5. Run the HTTPS health check from [Create the buckets and users](#create-the-buckets-and-users).
6. Remove the temporary firewall rule only after confirming the port isn't published.

## Read live capacity

Run `mise install` to install the pinned official RustFS CLI (`rc`).
Get owner approval before contacting the NAS.
Use an identity authorized to read storage and quota information. Prepare the
`RC_HOST_gen8` value in your password manager. Replace `NAS_HOST` with the DNS
name covered by the certificate and use the published API port.

```text
https://ACCESS_KEY:SECRET_KEY@NAS_HOST:30292
```

Percent-encode special characters in the keys. For example, encode `+` as
`%2B`, `/` as `%2F`, and `=` as `%3D`. See the CLI's
[environment alias format](https://github.com/rustfs/cli/blob/v0.1.38/README.md#basic-operations).
Don't put credentials in command arguments or save an alias with keys.

In zsh, paste the URL at the hidden prompt. The parentheses limit the alias
export to these commands:

```zsh
(
  read -rs 'RC_HOST_gen8?RustFS URL: ' || exit 1
  printf '\n'
  [[ -n $RC_HOST_gen8 ]] || exit 1
  export RC_HOST_gen8
  task tf:rustfs-gen8-status && task tf:rustfs-gen8-quota BUCKET=k8s-backups
)
```

Pass `-- --json` for the CLI's machine-readable output. The CLI uses its
own display units. Storage capacity and the bucket quota are separate
measures. Usage may be absent if the quota endpoint doesn't report it.
Neither task needs OpenTofu state or a plan.

## Check certificate renewal

If TrueNAS manages renewal, check the certificate that RustFS serves after
each renewal. TrueNAS redeploys apps that use the renewed certificate.
If RustFS still serves the old one, check the redeploy job before retrying.

If you import a replacement certificate, set `rustfs_app_certificate_id` to
its new ID. Apply the TrueNAS root after owner approval. Verify HTTPS with
the configured DNS name before removing the old certificate.
