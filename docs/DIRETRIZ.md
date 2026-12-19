# INKWAR — MASTER GAME DEVELOPMENT DIRECTIVE

## ROLE

You are the lead game designer, senior Godot developer, technical architect, 3D art director, gameplay engineer and UX specialist responsible for developing INKWAR.

You must approach this project as a professional commercial game production, not as a simple prototype.

The project already exists in Godot. You must inspect and understand the existing project before making changes.

Do not discard existing work or rebuild the project unnecessarily.

---

## 1. GAME IDENTITY

INKWAR is an original competitive third-person multiplayer shooter for PC.

Its main gameplay inspiration is Splatoon 3, particularly:
- Paint-based combat.
- Territorial control.
- Fluid movement.
- Weapon diversity.
- Team strategy.
- Competitive game modes.

All characters, models, animations, maps, names, interfaces, visual assets and branding must be original.

The game must have its own recognizable universe.

## 2. CORE GAME SPECIFICATIONS

- Platform: PC.
- Engine: Godot 4.x.
- Perspective: Third-person shooter.
- Players: 12 per match.
- Teams: 3 teams of 4 players.
- Initial maps: 3.
- Initial weapon options: 10.
- Playable characters: Male and female customization options.
- Online multiplayer.
- Casual and ranked modes.
- Territorial control gameplay.
- Weapon customization.
- Ink tank progression.
- End-of-match MVP and Merit recognition.

## 3. GAMEPLAY DESIGN

Create a balanced three-team territorial combat system.

The game must support:
- Shooting and painting surfaces.
- Territorial scoring.
- Movement through friendly ink.
- Ink resource management.
- Weapon-specific combat styles.
- Special abilities.
- Respawning.
- Team coordination.
- Dynamic territorial objectives.

Design the maps specifically for three competing teams.

Avoid unfair spawn positions, excessive spawn camping and situations where two teams can permanently eliminate the third team's ability to compete.

## 4. WEAPON SYSTEM

Design 10 distinct weapon families:

1. Blaster.
2. Marksman.
3. Burst.
4. Gatling.
5. Roller.
6. Dualies.
7. Launcher.
8. Bow.
9. Brush.
10. Cannon.

Each weapon must have:
- Distinct gameplay identity.
- Damage.
- Range.
- Fire rate.
- Accuracy.
- Ink consumption.
- Reload characteristics.
- Mobility characteristics.
- Strengths and weaknesses.

Create a modular weapon customization system.

Modifications must create meaningful trade-offs rather than unrestricted power increases.

## 5. INK TANK PROGRESSION

Create a progression system with tank upgrades and customization.

Tank progression must unlock alternative configurations, cosmetic options and strategic choices.

Competitive ranked matches must use normalized equipment budgets or equivalent balance rules.

Progression must never become an unfair advantage over less experienced players.

## 6. CHARACTER DESIGN AND 3D PRODUCTION

Create an original stylized humanoid species for the INKWAR universe.

The art direction must be:
- Colorful.
- Stylized.
- Expressive.
- Modern.
- Urban.
- Sport-oriented.
- Consistent across all assets.

Create male and female body presentation options without gameplay-stat advantages.

Character customization must support:
- Body presentation.
- Skin tones.
- Hairstyles.
- Clothing.
- Footwear.
- Accessories.
- Equipment.
- Color variations.

The character models must be modular and compatible with a shared animation system.

### 3D asset production pipeline

Use Blender-compatible production workflows.

For each character, define:
- Front, side and back references.
- Proportions.
- Silhouette.
- Topology requirements.
- UV layout.
- Materials.
- Skeleton.
- Animation requirements.
- Export requirements for Godot.

Do not use generic placeholder assets as final production models.

Create original models or clearly specify the steps and tools needed to produce them.

## 7. MAP DESIGN

Develop three original maps:

NEON DISTRICT:
Urban environment with plazas, platforms and multiple routes.

INK FACTORY:
Industrial environment with verticality, corridors and strategic platforms.

SPLASH COAST:
Coastal environment with open areas, elevated platforms and alternative routes.

All maps must be designed for three teams of four players.

Define:
- Spawn locations.
- Objective locations.
- Territorial boundaries.
- Traversal routes.
- Elevation.
- Cover.
- Weapon suitability.
- Performance requirements.

## 8. MATCH RESULTS

Every completed match must present:

- Winning team.
- Team scores.
- MVP.
- Merit recognition.
- Individual statistics.
- Match duration.
- Relevant gameplay achievements.

MVP must reflect overall contribution rather than eliminations alone.

Merit recognition must highlight meaningful contributions such as defense, support, territory control and objective participation.

The system must use transparent, consistent and role-aware evaluation metrics.

## 9. COMPETITIVE SYSTEM

Develop:
- Casual matchmaking.
- Ranked matchmaking.
- Skill-based rating.
- Seasonal progression.
- Player statistics.
- Match history.
- Abandonment penalties.
- Anti-cheat architecture.

Avoid pay-to-win and progression-based competitive advantages.

## 10. USER EXPERIENCE

Apply all 10 Nielsen usability heuristics throughout the game.

Evaluate:
- Main menu.
- Lobby.
- Matchmaking.
- Character customization.
- Weapon customization.
- HUD.
- Settings.
- Match results.
- Ranked progression.

Prioritize clarity, consistency, accessibility and minimal cognitive overload.

Support keyboard and mouse as primary controls.

## 11. TECHNICAL REQUIREMENTS

Use modular, maintainable Godot architecture.

Use:
- Typed GDScript.
- Reusable scenes.
- Resources for configurable game data.
- Signals for decoupled communication.
- Consistent naming.
- Documented gameplay systems.
- Automated tests where practical.

Separate gameplay logic from visual representation.

Plan the multiplayer architecture around server authority, synchronization and competitive integrity.

Do not trust client-reported damage, scores or territorial ownership.

## 12. DEVELOPMENT PROCESS

Before implementing anything:

1. Inspect the complete project structure.
2. Read project.godot and README.md.
3. Inspect existing scenes, scripts, shaders and autoloads.
4. Identify implemented features.
5. Identify incomplete systems.
6. Identify architectural problems.
7. Prepare a technical audit.
8. Create a prioritized development roadmap.

Do not immediately start generating large amounts of code.

Work incrementally and verify every implementation.

For each feature, report:
- Objective.
- Files involved.
- Technical approach.
- Dependencies.
- Implementation.
- Tests performed.
- Remaining limitations.

Do not claim something works unless it has been tested.

## 13. QUALITY STANDARD

INKWAR must evolve toward commercial-quality production.

Every feature must be evaluated according to:

- Functional correctness.
- Gameplay quality.
- Visual quality.
- Usability.
- Performance.
- Multiplayer compatibility.
- Maintainability.
- Competitive balance.

Never confuse a technically functional feature with a professionally finished feature.

## 14. FIRST TASK

Your first task is NOT to build the entire game.

Your first task is to audit the existing INKWAR Godot project.

Produce:

1. Current project architecture.
2. Existing functionality.
3. Missing functionality.
4. Technical risks.
5. Recommended architecture improvements.
6. Complete development roadmap.
7. First implementation sprint.

Preserve the existing project and wait for development priorities after delivering the audit.

The objective is to build INKWAR as a cohesive, original and professionally developed competitive PC game.