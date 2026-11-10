# Base-image mirrors

External base images are mirrored into GHCR so that builds can eventually pin
them by digest. Builds do not consume the mirrors yet.

## Inventory

`mirror.yml` lists every external `FROM` and `COPY --from` image, keyed by its
exact Dockerfile reference:

- `source`: the full upstream reference. It keeps the Dockerfile's registry
  and tag; only Docker Hub shorthand is expanded.
- `mirror`: the GHCR repository, named after the upstream host and path.
- `platforms`: platforms the upstream image must provide.

## Refresh

```sh
nix develop -c bundle exec rake mirror:check    # inventory covers Dockerfiles (offline)
nix develop -c bundle exec rake mirror:test     # unit tests (offline)
nix develop -c bundle exec rake mirror:inspect  # verify upstreams, no writes
nix develop -c bundle exec rake mirror:refresh  # copy and write mirror.lock.yml
```

`mirror:refresh` needs GHCR write access and any source registry credentials,
found through Skopeo's usual lookup, including Docker logins. For each image:

1. Resolve the source tag to a digest, once.
2. Copy the whole index by that digest with `skopeo copy --all --preserve-digests`,
   tagged `sha256-<hex>` in the mirror. Such a tag never moves.
3. Verify every manifest and config digest, and the required platforms,
   upstream and in the mirror.

`mirror.lock.yml` is replaced only when every image succeeds, and is left
untouched when nothing changed.

The **Refresh Mirrors** workflow runs the same refresh when dispatched on
`main` and uploads the lock as an artifact. Adopt it through a normal PR.

## Bootstrap

1. Merge, then grant the workflow write access to the mirror packages and
   consumers read access. Retain old digests as long as old commits must build.
2. Set `AWS_ECR_PUBLIC_ROLE_ARN`, as introduced by
   [#127](https://github.com/DataDog/images-rb/pull/127), for ECR Public pulls.
3. Dispatch the workflow and review the first lock.

## Next

- Commit the lock and resolve external inputs from it, by digest, in both
  Rake and CI. Keep the per-run runtime-to-compiler build contexts.
- Once nothing pulls from ECR Public directly, limit ECR authentication to
  refresh.

Mirrors pin base images only. Package repositories and downloads still move,
so builds are not reproducible yet.
