# Ern Monorepo

## Skill routing

When the user's request matches an available skill, ALWAYS invoke it using the Skill
tool as your FIRST action. Do NOT answer directly, do NOT use other tools first.
The skill has specialized workflows that produce better results than ad-hoc answers.

Key routing rules:
- Product ideas, "is this worth building", brainstorming → invoke office-hours
- Bugs, errors, "why is this broken", 500 errors → invoke investigate
- Ship, deploy, push, create PR → invoke ship
- QA, test the site, find bugs → invoke qa
- Code review, check my diff → invoke review
- Update docs after shipping → invoke document-release
- Weekly retro → invoke retro
- Design system, brand → invoke design-consultation
- Visual audit, design polish → invoke design-review
- Architecture review → invoke plan-eng-review

## Design Context

See `.impeccable.md` for the full design context. Key principles for all agents:

- **Brand personality**: Calm, precise, trustworthy — like a Swiss private bank
- **Primary reference**: Attio (data-rich but elegant, sharp grids, functional beauty)
- **Anti-references**: Generic DeFi dashboards (neon/dark), dense trading terminals (data overload)
- **Theme**: Light mode primary
- **Visual language**: Typography-driven, no photos/3D, sharp containers + rounded buttons, brand orange used surgically, no shadows, no borders for separation
- **Voice**: No crypto jargon — speak to normal people
- **Fonts**: Geist Variable (sans), Clash Grotesk (display), Geist Mono (mono)
- **Colors**: OKLCH format, brand primary `oklch(0.6562 0.1795 39.848)`
- **Accessibility**: WCAG AA
