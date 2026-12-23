# Move Terraform code or state

A directory move doesn't move remote state.
Get owner approval before changing a backend location or contacting managed systems.

## Move code without moving state

1. Use `git mv` for the code move.
2. Keep the existing backend key.
   It can differ from the directory until an approved state migration.
3. Update relative module paths and partial backend paths.
4. Update the task root list.

## Migrate a backend location

1. Pause state writers. Don't let both roots manage the same resources.
2. Preserve the source state and any destination state. Keep the matching
   passphrase and encryption configuration available.
3. Retain the old backend metadata. In the affected root, prepare the
   destination's partial backend configuration.
4. After approval, run `tofu init -migrate-state` for that root with the
   destination's backend settings. Review the migration prompt before
   accepting the copy. Don't use `-force-copy` to bypass that review.
5. Compare the copied state with the preserved source. Review a plan
   before resuming infrastructure changes. Stop on unexpected changes.

`-reconfigure` selects a backend without copying state. It doesn't replace
a migration.
Resource `moved` blocks change addresses within state, not its bucket or object key.

## Related

- [Terraform state design](../../terraform/BACKEND.md#state-locations-and-code-moves)
- [Recover Terraform state](recover-tf-state.md)
