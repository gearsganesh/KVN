# Header

The top of every list view: a 4px cyan edge bar, the system's full name in uppercase, and a 3px rule whose cyan segment marks the start of the screen.

- Name: `system-name` (Lato Bold 29px, `forceUppercase`), `ink`, at (0.03, 0.035), 0.7 wide; it clips on one line.
- Rule: baked into `bg.png`, x 22 to 698 at y 91; first 139px `cyan`, the rest `track`.
- The consumer supplies only the name (`${system.fullName}` in theme.xml).
