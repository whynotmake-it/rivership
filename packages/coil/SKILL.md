---
name: coil
description: Choose a workflow for building, theming, critiquing, animating, or ejecting Flutter UI with package:coil. Use for Coil screens, screenshots, interactions, and upgrades.
---

# Coil skills

From a Flutter app that depends on `coil`, install the skills for **the version your app uses**. Run again after upgrading Coil.

```sh
dart run skills@ get -p coil
```

Choose your agent and skills when prompted. For just one in `.agents/skills/`, use `dart run skills@ get -p coil --agent generic -s coil-ui`. No `coil_cli` dependency is needed to install skills.

Ask in plain language, or name the skill. Given a file, screenshot, or request, read only the matching guide:

| Skill | Try asking |
| --- | --- |
| [coil-ui](skills/coil-ui/SKILL.md) | Build an invite form. Keep my theme and show how to recover from a bad address. |
| [coil-critique](skills/coil-critique/SKILL.md) | Review this screenshot. What draws attention away from sending the invite? |
| [coil-motion](skills/coil-motion/SKILL.md) | Make these options open smoothly, even when I change my mind halfway. |
| [coil-eject](skills/coil-eject/SKILL.md) | Can a style do this? If not, show how to own the button and take upstream fixes. |

No installer? Find `coil` in the app or workspace's `.dart_tool/package_config.json`. Resolve its `rootUri` relative to that file and read the guide under `skills/` there. Use that package's [design spec](DESIGN.md) for intent and its public exports, dartdoc and [examples](example/lib/src/pages) for the actual API. Don't edit the package cache.
