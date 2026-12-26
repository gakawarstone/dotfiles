---
name: grill-with-docs
description: A relentless interview to sharpen a plan or design, which also creates docs (ADRs and glossary) as we go.
disable-model-invocation: true
---

Before asking anything, read both files in full:

1. `~/.agents/skills/grilling/SKILL.md`: how to run the interview.
2. [DOMAIN-MODELING.md](./DOMAIN-MODELING.md): how to maintain the glossary and ADRs.

Read them as files. Do not call the Skill tool for them: `grilling` accepts only
explicit user invocation, and domain modeling is not a separate skill here. If the
first file is missing, say so and stop.

Then run the interview from the first file while applying the second throughout.
Writing `GLOSSARY.md` as terms are resolved, and ADRs the user accepts, is part of
the interview. It does not need to wait for the final confirmation that `grilling`
requires before acting on the plan.
