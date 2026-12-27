---
name: blast-radius
description: Find and verify unintended consequences of a change beyond its diff.
disable-model-invocation: true
---

# Blast radius

1. Read the diff and identify behavioral changes, including
   implicit ones.

2. Trace consequences beyond direct callers. Check indirect
   consumers, external integrations, persisted data, shared
   state, configuration, version compatibility and deployment
   order where relevant. Follow dependencies across repos.

3. Identify the one or two assumptions that the safety of
   the change depends on. Try to disprove them.

4. Verify those assumptions by running real code against
   realistic inputs in isolation. Prefer a small reproducible
   test that fails if the assumption is wrong.
   If execution is impractical, inspect the exact dependency
   version and source. Mark anything unverified explicitly.

5. Report confirmed risks first, with evidence, impact and
   the cheapest mitigation. Briefly mention significant risks
   ruled out and remaining uncertainty.

Do not modify the implementation during review.
Do not invent hypothetical risks to fill the report.
