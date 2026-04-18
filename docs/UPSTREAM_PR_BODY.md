## Summary

Two-line fix to the Dockerfile to make the published image more ergonomic and attribution-compliant:

1. Switch the final `CMD` to `ENTRYPOINT` so that `docker run owasp/nettacker <args>` appends arguments instead of replacing the command entirely.
2. Add `LICENSE` to the `COPY` layer so the Apache-2.0 license text is embedded in the image at `/usr/src/owaspnettacker/LICENSE`.

## Why

### Problem 1 — `docker run owasp/nettacker --help` fails

The current Dockerfile ends with:

```dockerfile
CMD [ "poetry", "run", "python", "./nettacker.py" ]
```

Because this is `CMD` (not `ENTRYPOINT`), any arguments passed to `docker run` **replace** it entirely. So the intuitive way to learn the CLI surface fails:

```
$ docker run --rm owasp/nettacker:latest --help
docker: Error response from daemon: failed to create task for container: failed to create shim task: OCI runtime create failed: runc create failed: unable to start container process: error during container init: exec: "--help": executable file not found in $PATH
```

Workaround today is either
- drop the `--` flags and pass the bare command (`docker run image -i http://...` — only works because `-i` happens to not collide with a `docker run` flag), or
- wrap the image: `docker run --entrypoint poetry owasp/nettacker ...`

Switching to `ENTRYPOINT` makes `docker run <image> <args>` behave the way every user would expect — arguments append, `--help` works, `--show-all-modules` works, and the container stops being surprising.

```dockerfile
ENTRYPOINT [ "poetry", "run", "python", "./nettacker.py" ]
```

Verified locally against Nettacker 0.4.0 on both `linux/amd64` (Rosetta) and `linux/arm64` (native):

```
$ docker run --rm <image> --help
<banner>
usage: Nettacker [-L LANGUAGE] [-v] [--verbose-event] [-V] ...
```

### Problem 2 — LICENSE not embedded in image

Apache-2.0 section 4(c) requires downstream distributions to preserve the license text. The current Dockerfile copies `README.md` but not `LICENSE`, so image rebuilds under third-party tags (for example, native `linux/arm64` republishes on Apple Silicon, which the official image doesn't yet serve) have to add a separate `COPY LICENSE` step as a layer on top, making compliance awkward.

Adding `LICENSE` to the existing `COPY` line puts the notice in the image alongside `README.md` without changing layer count:

```dockerfile
COPY nettacker.py poetry.lock pyproject.toml README.md LICENSE ./
```

After the fix, `/usr/src/owaspnettacker/LICENSE` exists in every image, and downstream rebuilds inherit the attribution automatically.

## Compatibility

- **Zero** runtime behavior change when invoked without arguments. Default container startup still runs `poetry run python ./nettacker.py` exactly as before.
- **Zero** change to the `docker-compose.yml` the repo ships — Compose passes `command:` which is compatible with `ENTRYPOINT`-based images.
- **Zero** source-code change. Only the Dockerfile differs.

The only behavior that changes is arguments being appended instead of replacing — which is the pre-existing but undocumented expectation set by `docker run owasp/nettacker -i <target> -m <modules>` in the repo README (it works by coincidence today and still works after this fix).

## Test plan

- [x] `docker buildx build` succeeds on `linux/amd64` and `linux/arm64`
- [x] `docker run --rm <image>` (no args) prints the banner + "Cannot specify the target(s)" error (same as before)
- [x] `docker run --rm <image> --help` prints full argparse help (previously failed with `exec: "--help": executable file not found`)
- [x] `docker run --rm <image> -i http://host --add-host=host:host-gateway -m port_scan,...` runs a real scan end-to-end (previously had to drop `--` prefixed flags)
- [x] Image contains `/usr/src/owaspnettacker/LICENSE` identical to the repo's `LICENSE` file
- [x] Existing `docker-compose up` still runs Nettacker with no compose changes

## References

- This change was surfaced while building native `linux/arm64` images for Apple Silicon. The downstream rebuild lives at [`ghcr.io/aenawi/nettacker-multiarch`](https://github.com/users/aenawi/packages/container/package/nettacker-multiarch) and [`docker.io/aldhaheri/nettacker-multiarch`](https://hub.docker.com/r/aldhaheri/nettacker-multiarch) for anyone who needs arm64-native today. The orchestrator and build patch live at a private side-projects repo; happy to share if the maintainers want to review the downstream build pipeline.
