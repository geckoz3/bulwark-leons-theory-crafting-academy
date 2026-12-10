---
name: grill-me
description: User-invoked (/grill-me). Interview the user about a plan until every design branch is decided, before any code is written.
---

# Grill me

Most bad builds come from building the wrong thing. Before work starts, interview the user.

1. Restate the request in one sentence. Ask if that's it.
2. Walk the decision tree one branch at a time: for each open choice, ask one question with 2-4 concrete options
   and your recommendation first. Prefer the question tool over prose questions.
3. Use the words in `GLOSSARY.md`. If a new term comes up, propose adding it.
4. Stop when nothing that changes the build is left open. Write the result as a short spec: goal, decisions,
   out of scope, how we'll know it works (tests, screenshot in game).
5. Ask for a go before building.
