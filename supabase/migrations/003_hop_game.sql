-- Accept results (and star chests) for the "Salto Urbano" lane-hopper.
create or replace function public.is_valid_game(p_game text)
returns boolean
language sql
immutable
as $$
  select p_game in (
    'tic_tac_toe', 'memory', 'slide_puzzle', 'pattern', 'sudoku',
    'color_match', '2048', 'breakout', 'minesweeper', 'hangman', 'tetris',
    'gems', 'space', 'snake', 'stack', 'hop'
  );
$$;
