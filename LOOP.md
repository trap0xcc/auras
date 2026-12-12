# Loop

A standing review pass, run on an interval (`/loop 5m` with this file as the
prompt). Each pass picks whatever is most useful below; when nothing is left, it
spikes ideas.

## Code

- Look for cleanup, simpler code, reuse, better performance and smaller builds
  (both raw and compressed).
- Favour code a human can follow at first read.
- Pick a random line in the source tree. Understand it, then its lexical scope,
  each enclosing scope, the file, the directory and the tree. Ask:
  - Does it make sense that this line exists the way it does?
  - Would a refactor make it shorter, simpler, more general or more consistent?

## Documentation

- Cut repetition: link to the doc that owns a topic rather than restating it.
- Introductory docs are welcoming and patient, written for onboarding.
- Technical docs may use jargon to stay brief, but define any term that is not
  common in ordinary conversation, even for a technical reader.
- Review project docs (`docs/todo.md`, `docs/ideas.md`) for staleness:
  - Consider removing low-priority or low-value items.
  - Implement on a feature branch anything that could be done autonomously and
    is only waiting on approval or feedback.
- Think about features that would make the project better and more attractive to
  users, and add them to `docs/ideas.md` for later discussion.

## Tests

- Find redundant tests.
- Check every documented feature is covered, and general code coverage where it
  is useful.
- Run mutation tests now and then, to prove the tests assert the right things.

## When nothing else is left

Spike ideas from `docs/ideas.md`, each on its own branch.
