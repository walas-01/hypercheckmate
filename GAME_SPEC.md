# Chess Companion — Game and App Specification

## Purpose

An offline Android companion for a chess game played with a physical board and pieces. Players share one phone placed horizontally beside the board. The app tracks turns and special rules; players move the pieces and enforce the rules themselves.

## Turns

- A turn is one individual move by one player.
- White moves first. Players alternate between White and Black.
- After making a move on the physical board, the player taps the large **Siguiente turno** button.
- The heading identifies the player whose turn it is, for example **Turno de las Blancas** or **Turno de las Negras**.
- Each tap immediately switches the current player and rapidly moves the button from its current bottom corner to the opposite bottom corner. Subsequent taps alternate it between the two corners.

## Special rules

- Load the catalog from `hypercheckmate_rules.json`. Random squares and columns are revealed only after the rule is chosen, and multiple targets are distinct.
- Do not offer a rule that is still active or that was selected at the previous choice. Permanent rules cannot reappear, except Pozo sin fondo and Evolución, which can accumulate but are still excluded immediately after selection. `current` refers to the chooser; `opposite` refers to their opponent.
- Do not show a general confirmation after selection. Instant random-target effects show a reusable message and Continuar button to reveal their targets. Keep permanent effects visible as small reminders, including a chosen square when applicable.
- Suelo pegajoso uses ranks 2–7; Misil balístico, Cofre del tesoro, Cañón and Aguja de Dios use ranks 3–6. Rayo Láser and Terremoto can use any column.
- Show an alert when a rule with an end-of-countdown effect expires. Highlight active rules with one turn remaining using a red border.
- For Apuro, show a five-second timer bar at the bottom and automatically advance the turn when time runs out. Players handle 50% chance effects themselves.

## Choosing special rules

- After every three individual moves, the player who just moved chooses one of three offered rules. For example: White moves, Black moves, White moves, then White chooses a rule before Black's turn begins.
- A rule may have a temporary duration or an instant effect.
- An instant-effect rule takes effect when selected and does not remain in the active rules list.
- Temporary rules accumulate and remain active until their durations expire.

## Rule duration

- Durations are measured in individual player turns, not full rounds.
- A newly chosen temporary rule starts with the next player's turn, not the move that triggered its selection.
- For example, a seven-turn rule chosen after White's move displays **7 turnos restantes** when Black's turn begins. After Black moves and advances the turn, it displays **6 turnos restantes** for White's turn.
- The maximum temporary rule duration is seven turns. Once its final applicable move has been completed, the rule expires and is removed.
- Since a new rule can be chosen only after every third move, at most three temporary rules can be active at once. For example, a seven-turn rule chosen after move 3 applies to moves 4–10 and expires before the choice after move 12.

## Screen and visual design

- Lock the app to landscape orientation so the phone can sit beside the physical board.
- Use a modern, touch-friendly interface with Spanish text.
- Show the current player's turn prominently at the top.
- Use a light theme on White's turn and a dark theme on Black's turn.
- Place the **Siguiente turno** button in a bottom corner, not in the middle. Animate it rapidly to the opposite bottom corner whenever it is tapped.
- Show active rule cards and rule choices; permanent effects appear as small reminders.
- Center card titles and descriptions, show the affected player using the supplied circle assets, and show the remaining duration or Instantáneo in the lower-right corner. Permanent rules also display Permanente in the lower-left corner. Keep the chooser's theme until selection is complete.

## Scope and technology

- Android app distributed as an installable APK.
- Flutter and Dart are the proposed technology stack.
- Track special rules without enforcing physical-board moves.
- No accounts, online features, digital chessboard, or chess engine are needed.

## Details still to decide

- Rule images and any future catalog additions.
- Whether a game can be reset or resumed after the app is closed.
