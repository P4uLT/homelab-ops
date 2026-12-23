# Install the Restic backup server on the Gen8

This runbook covers the first deployment and acceptance checks for the optional `restic-rest-server` catalog app. The TrueNAS storage root manages the app and its repository dataset.

## Prepare the inputs

Get owner approval before each live plan, apply, firewall change, or live check. Mock tests verify the OpenTofu payload, not TrueNAS behavior.

1. Confirm the provisioning identity has the app roles. Set
   `provision_apps = true` in
   `terraform/bootstrap/truenas/gen8/gen8.local.auto.tfvars`. Follow steps 1
   and 2 in [the RustFS runbook](truenas-install-rustfs-app.md#prepare-the-inputs).
2. If `terraform/truenas/gen8/gen8.local.auto.tfvars` doesn't exist, copy
   `gen8.local.auto.tfvars.example` to it. If it exists, keep its values and
   add only entries that are missing. Restrict it to your user with
   `chmod 600 terraform/truenas/gen8/gen8.local.auto.tfvars`.
3. Add a `restic` entry to `datasets` with `share_type = "APPS"`. Set its
   name to `tank/restic` or to the value selected by `rest_server_app_dataset`.
4. If the dataset doesn't exist, keep `rest_server_app_enabled = false` and
   leave the `restic` entry in `datasets`. Review a dataset-only plan and
   apply it after approval. Confirm user and group ID `568` can write to
   the dataset before enabling the app.
5. Check the local inputs and encrypted state protections. The HTTP
   password enters sensitive chart values and encrypted state. Keep it
   separate from the Restic repository password.
6. Set `rest_server_app_enabled = true` and keep the chart version pinned
   to `1.1.17`. Replace both placeholders in `rest_server_app_users`.
   Use a lowercase username and a password of at least eight characters.
   Mint the password outside OpenTofu.
7. Set `rest_server_app_certificate_id` to the numeric ID from the
   bootstrap's `acme_certificate_ids` map. Choose a certificate that covers
   the Restic DNS name. See [the certificate issuance runbook](truenas-acme-ovh.md#choose-certificate-entries).
   Its `shared` key is an example, not a requirement.
8. Confirm the Restic DNS name resolves to the NAS and each client trusts
   its certificate chain.
9. Restrict `rest_server_app_port` to approved clients in the NAS firewall
   before enabling the app. It binds to every interface and defaults to `30248`.

## Install the application

Get approval before the live plan. Review the plan and stop if it includes unexpected changes, deletion, or replacement.

```sh
task tf:truenas-gen8-plan
```

The plan masks sensitive application values. After separate approval,
run the apply. Review its fresh plan against the same criteria before
confirming:

```sh
task tf:truenas-gen8-apply
```

## Verify the service and restore a test backup

Get owner approval before each live check. Don't bypass TLS verification.

1. Confirm the application is healthy in TrueNAS Apps.
2. Send a request without credentials to the published HTTPS endpoint. Curl verifies the certificate chain and prints the HTTP status. Expect an authorization failure.

   ```sh
   curl --silent --show-error --output /dev/null --write-out '%{http_code}\n' 'https://RESTIC_DNS_NAME:30248/'
   ```

   Replace `RESTIC_DNS_NAME` and `30248` when the deployment uses different values.
3. Use two disposable users and separate repositories. Confirm one user can't access the other user's repository.
4. Initialize a test repository and back up disposable data. Restore it to a new directory and compare the restored data with the original.
5. Keep the HTTP Basic-auth password separate from the repository encryption password. Remove temporary users and test data after acceptance.
