# Chess Companion — Game and App Specification

## Purpose

An offline Android companion for a chess game played with a physical board and pieces. Players share one phone placed horizontally beside the board. The app tracks turns and special rules; players move the pieces and enforce the rules themselves.

## Turns

- A turn is one individual move by one player.
- White moves first. Players alternate between White and Black.
- After making a move on the physical board, the player taps the large **Siguiente turno** button.
- The heading identifies the player whose turn it is, for example **Turno de las Blancas** or **Turno de las Negras**.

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
- In the middle, show only active rule cards, each with an image, description, and remaining duration. Do not show empty card slots alongside active rules.
- When no rules are active, show one empty-state placeholder instead of rule cards.
- Place a large **Siguiente turno** button at the bottom of the screen.
- When a rule choice is due, present three rule options for the player who just moved to choose from before continuing to the next turn.

## Scope and technology

- Android app distributed as an installable APK.
- Flutter and Dart are the proposed technology stack.
- No accounts, online features, digital chessboard, or chess engine are needed.

## Details still to decide

- The actual rule catalog, descriptions, images, and exact effects.
- How the three offered rules are selected and whether repeats are allowed.
- How instant effects are acknowledged and how rule choices are presented visually.
- Whether a game can be reset or resumed after the app is closed.
