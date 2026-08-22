# `scripts/` — developer and CI automation

Not deployed to Fabric unless something explicitly invokes it (guide §7, §30).

| Folder | Contents |
|---|---|
| `python/` | reusable Python utilities — including logic factored *out* of Fabric notebooks |
| `powershell/` | Windows / deployment / operational scripts |
| `fabric-api/` | Fabric REST API automation, run by a developer or CI |
| `github/` | repository automation and CI helpers |

## Rules for anything that mutates Fabric

A script that changes a Fabric workspace must (guide §30):

- take an **explicit** target environment — never default to prod, never infer it
- support a dry-run where practical
- handle errors and exit non-zero on failure
- carry **no** embedded credentials
- be idempotent — running it twice must not double-apply

## Notebooks vs scripts

Reusable pure-Python logic should live here, not be copy-pasted across a dozen
Fabric notebooks (guide §21). A notebook is an execution surface; it is a poor
library.

If a function is used by more than one notebook, factor it into `python/` and
import it.
