# Afterburn

A game project built with Godot.

## Project status

The repository currently contains the initial Godot project configuration and default icon. Gameplay, scenes, and scripts have not been added yet, and no main scene is configured.

## Requirements

- Godot **4.7**, as specified in `project.godot`.
- Git for version control.
- VS Code is optional for editing scripts and working with Codex.

The project uses the **Forward+** renderer and **Jolt Physics** for 3D physics.

## Getting started

1. Clone the repository:

   ```sh
   git clone https://github.com/canonicallychai/afterburn.git
   cd afterburn
   ```

2. Open Godot's Project Manager, choose **Import**, and select `project.godot`.
3. Open the project in the Godot editor.
4. Once a gameplay scene exists, use **F6** to run the current scene or **F5** to run the project. The first project run requires selecting a main scene.

If you already cloned the repository, import the existing folder instead of cloning it again.

## Development workflow

- Open the same project folder in Godot and VS Code.
- Use Godot to edit scenes, manage resources, and playtest.
- Use VS Code and Codex to edit scripts, investigate bugs, and review Git changes.
- Save a scene in Godot before asking Codex to modify its file, then reload it when Godot detects the external change.
- Work on focused features and playtest each change before committing.

When asking Codex for help, describe the intended behavior, steps to reproduce any bug, and relevant Godot errors. Include screenshots when appearance or layout matters.

## Repository layout

```text
project.godot   Godot project settings
icon.svg        Project icon
README.md       Setup and development guide
```

Godot generates a local `.godot/` directory for imported assets and editor data. Keep it out of version control; commit source assets, scenes, scripts, and their associated Godot metadata.
