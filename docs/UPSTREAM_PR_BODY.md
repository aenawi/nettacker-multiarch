<!-- markdownlint-disable MD041 MD040 MD032 -->
## Summary

Add `COPY LICENSE ./` to the runtime stage of the Dockerfile so the Apache-2.0 license text lands inside every built image at `/usr/src/owaspnettacker/LICENSE`. One line + one comment + one blank line; zero runtime behavior change; ~11KB image size increase.

## Why

Apache-2.0 section 4(c) requires distributions of the work or derivative works to retain the license text. The multi-stage runtime image produced by the current Dockerfile ships the virtualenv and the `nettacker` wheel — both clean — but no LICENSE file ends up at a visible path in the final image.

Verified by building `master` locally and inspecting:

```text
$ docker run --rm --entrypoint sh nettacker:master -c \
    'ls /usr/src/owaspnettacker/.venv/lib/python3.11/site-packages/nettacker-*.dist-info/'
INSTALLER  METADATA  RECORD  REQUESTED  WHEEL  direct_url.json  entry_points.txt
```

Seven files, no `LICENSE`. Every other package in the venv (Flask, SQLAlchemy, cryptography, etc.) ships its LICENSE inside its own `dist-info/` — only nettacker's own wheel doesn't. So when a downstream distributor rebuilds the image (e.g. to produce a native `linux/arm64` variant for Apple Silicon, since the official hub image is amd64-only today), the rebuilder has to add a separate `COPY LICENSE` layer on top to stay compliant. That's easy to forget and clumsy to explain.

## The change

```diff
@@ -47,6 +47,9 @@ ENV PATH=/usr/src/owaspnettacker/.venv/bin:$PATH
 RUN pip install --no-deps --no-cache-dir nettacker-*.whl && \
     rm -f nettacker-*.whl

+### Preserve Apache-2.0 license text in the final image for downstream attribution
+COPY LICENSE ./

 ### We now have Nettacker installed in the virtualenv with 'nettacker' command which is the new entrypoint
 ENV docker_env=true
 ENTRYPOINT [ "nettacker" ]
```

Placed in the runtime stage (not the builder) so it lands in the final image without affecting the wheel build or the builder-stage cache layers.

## Why Dockerfile and not pyproject.toml

Before writing this, I checked whether the cleaner fix would be to include LICENSE inside the wheel's `dist-info/` — benefitting `pip install nettacker` consumers too, not just Docker users. Tried two Poetry `include` syntaxes against current `poetry-core`:

```toml
# Attempt 1
include = ["LICENSE"]

# Attempt 2
include = [{ path = "LICENSE", format = ["sdist", "wheel"] }]
```

Neither placed `LICENSE` into `nettacker-*.dist-info/` in the built wheel. Poetry's `include` directive apparently copies into the wheel's top-level (next to the package directory) but not into `dist-info/`. The canonical fix at the packaging layer would require either migrating from legacy `[tool.poetry]` to PEP 621 `[project]` + `license-files = ["LICENSE"]`, or switching the build backend — a larger refactor than a compliance fix warrants.

Happy to open a separate issue discussing the wheel-side fix if the maintainers would prefer that route long-term. This PR keeps scope to the minimum viable compliance improvement for the published Docker image.

## Compatibility

- **Zero** change to Nettacker runtime behavior. LICENSE file just exists in the image where a user might `docker cp` or `docker run --entrypoint sh` to inspect.
- **Zero** change to `docker-compose.yml`, CI workflows, or any user-facing documented command.
- **Zero** change to Python source or the published wheel.
- Image grows by ~11KB (LICENSE file size) — negligible vs. the venv and wheel already present.

## Test plan

- [x] `docker build .` succeeds on current master
- [x] `docker run --rm --entrypoint sh <image> -c 'ls -la /usr/src/owaspnettacker/LICENSE'` shows the file present (11357 bytes, mode 644)
- [x] `head -3 /usr/src/owaspnettacker/LICENSE` inside the image confirms it's the Apache-2.0 text
- [x] `docker run --rm <image>` (no args) and `docker run --rm <image> --help` both behave identically to before (the CMD/ENTRYPOINT pair added in the recent multi-stage refactor is preserved unchanged)

## Context

Found this while building native multi-arch rebuilds for Apple Silicon workstations. The ENTRYPOINT fix I was also going to offer is already in master (thank you!) — this PR is just the remaining LICENSE piece. No strong opinion on final form; happy to iterate if the maintainers want the fix approached differently.
