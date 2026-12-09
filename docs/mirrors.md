# Base-image mirrors

External base images are mirrored into GHCR so that builds can eventually pin
them by digest. Builds do not consume the mirrors yet.

## Inventory

`mirror.yml` lists every external `FROM` and `COPY --from` image, keyed by its
exact Dockerfile reference, with the `platforms` it must provide.

The upstream source keeps the Dockerfile's registry and tag; only Docker Hub
shorthand is expanded. The GHCR mirror is named after the upstream host and
path. Both are derived, and recorded in `mirror.lock.yml`.

## Refresh

```sh
nix develop -c bundle exec rake mirror:check    # inventory covers Dockerfiles (offline)
nix develop -c bundle exec rake mirror:test     # unit tests (offline)
nix develop -c bundle exec rake mirror:inspect  # verify upstreams, no writes
nix develop -c bundle exec rake mirror:refresh  # copy and write mirror.lock.yml
```

`mirror:refresh` needs GHCR write access, found through Skopeo's usual
credential lookup, including Docker logins. Source registries need none.
For each image:

1. Resolve the source tag to a digest, once.
2. Copy the whole index by that digest with `skopeo copy --all --preserve-digests`,
   tagged `mirror-sha256-<hex>` in the mirror. Such a tag never moves.
3. Verify every manifest and config digest, and the required platforms,
   upstream and in the mirror.

`mirror.lock.yml` is replaced only when every image succeeds, and is left
untouched when nothing changed.

The **Refresh Mirrors** workflow runs the same refresh when dispatched on
`main`, and archives the lock as an artifact. When the lock changes, it opens
or refreshes a PR on `automation/update-mirrors` listing the changed digests.
It uses `dd-octo-sts` with the `self.update-mirrors` trust policy, so the PR
triggers CI. As for engine updates, manual commits on that branch stop
further updates until reconciled, and nothing is merged automatically.

Keep mirrored digests as long as old commits must build.

## Next

Commit the lock and resolve external inputs from it, by digest, in both Rake
and CI. Keep the per-run runtime-to-compiler build contexts. Builds then no
longer pull from ECR Public or Docker Hub directly.

Mirrors pin base images only. Package repositories and downloads still move,
so builds are not reproducible yet.
