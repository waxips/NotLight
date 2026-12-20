<!-- SPDX-License-Identifier: GPL-3.0-or-later -->

# NotLight

NotLight is a free, open-source, local-first workspace for learning, teaching and organizing information on visual boards. It brings notes, mathematical objects, diagrams and local resources together on a free-form canvas.

[Windows releases](https://github.com/waxips/NotLight/releases) · [Web Viewer](https://waxips.github.io/NotLight-Web-Viewer/) · [Example board](https://waxips.github.io/NotLight-Web-Viewer/?demo=welcome)

## What you can do

- Create visual study materials using text, images, drawings, formulas and tables.
- Explore function graphs, plane geometry, 3D geometry, charts, timelines and chess positions as native board objects.
- Organize notes, PDFs, audio, video and other local resources in a reusable library.
- Export boards and share them with other people, including those without the desktop application.
- Use optional AI tools to help create educational material, or work without AI entirely.

Native objects retain their underlying structure rather than being stored only as screenshots. This allows supported objects to be edited and explored directly.

## Getting started

The desktop application targets Windows 10 and 11 (64-bit).

1. Download a Windows package from [Releases](https://github.com/waxips/NotLight/releases), when available.
2. Extract the entire archive into a folder.
3. Run `START_NOTLIGHT.bat`.
4. Allow the first-run setup to download and verify the required runtime dependencies. An Internet connection is needed for this setup.

Keep the extracted application files together. The Windows build is unsigned, so SmartScreen may display a warning. Official release packages include checksum information.

## Sharing boards

Export a board as a `.notlight-board` file and send it to another person. They can open it in NotLight Desktop or use the [Web Viewer](https://waxips.github.io/NotLight-Web-Viewer/) in a browser, including on mobile devices.

The viewer is intended for reading and exploring boards, not editing them. Some desktop objects and interactions may behave differently or be unavailable in the browser.

## Local data and AI

NotLight stores its main workspace data locally and does not require an account. Portable packages include `.notlight-board`, `.notlight-library` and `.notlight-module` files.

AI is optional. When using an external AI service, consider that service's data handling policies before sending personal or educational material. External AI tools can also generate board content using the project's format documentation.

## Development

NotLight is built with Godot 4.4.1 and GDScript. The browser viewer is a separate TypeScript project: [NotLight-Web-Viewer](https://github.com/waxips/NotLight-Web-Viewer).

To open the desktop project from source:

```sh
git clone https://github.com/waxips/NotLight.git
```

On Windows, run `INSTALL_WINDOWS_DEPENDENCIES.bat` from the checkout to restore the required development runtimes, then open `project.godot` in Godot 4.4.1. See the `docs/` directory for technical documentation.

## About the project

NotLight began as a personal tool for explaining and studying mathematics. It grew into a broader experiment in visual learning and software development. Some features were built to explore technical ideas rather than address established user needs.

The project is developed independently, with extensive AI assistance in implementation. It is an early release: bugs, incomplete features and rendering differences are to be expected. Verify educational content before relying on it.

Feedback, bug reports, example boards and contributions are welcome through [GitHub Issues](https://github.com/waxips/NotLight/issues) or by email at notlight.official@gmail.com.

## License

NotLight is licensed under the GNU General Public License, version 3 or later (GPL-3.0-or-later). Third-party components retain their respective licenses and notices.
