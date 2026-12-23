defmodule Laveno.ClocksTest do
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Laveno.Board
  alias Laveno.Board.Utils
  alias Laveno.Fen
  alias Laveno.Finders.MinimaxABPruning
  alias Laveno.UCI
  alias Laveno.UCI.State

  # 1. e4 Nf6 2. e5 Nd5 3. Nf3 Nc6 4. Bc4 Nb6
  @opening [
    {"e2e4", 0, 1},
    {"g8f6", 1, 2},
    {"e4e5", 0, 2},
    {"f6d5", 1, 3},
    {"g1f3", 2, 3},
    {"b8c6", 3, 4},
    {"f1c4", 4, 4},
    {"d5b6", 5, 5}
  ]

  # Halfmove in the FEN is >= 2. Expected clocks are after the move.
  @from_fen [
    {"4k3/8/8/8/8/8/8/4K3 w - - 2 2", "e1e2", 3, 2},
    {"4k3/8/8/8/8/8/8/4K3 b - - 2 2", "e8e7", 3, 3},
    {"4k3/8/8/8/8/8/8/4K2R w K - 5 20", "h1h2", 6, 20},
    {"4k3/7r/8/8/8/8/8/4K3 b k - 8 20", "h7h6", 9, 21},
    {"4k3/8/8/8/8/8/4P3/4K3 w - - 12 30", "e2e4", 0, 30},
    {"4k3/4p3/8/8/8/8/8/4K3 b - - 15 9", "e7e5", 0, 10},
    {"4k3/8/8/3p4/8/2N5/8/4K3 w - - 9 15", "c3d5", 0, 15},
    {"4k3/8/8/3n4/8/2P5/8/4K3 b - - 11 6", "d5c3", 0, 7},
    {"4k3/8/8/3pP3/8/8/8/4K3 w - d6 4 9", "e5d6", 0, 9},
    {"4k3/8/8/8/3Pp3/8/8/4K3 b - d3 6 9", "e4d3", 0, 10},
    {"r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 6 8", "e1g1", 7, 8},
    {"r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 6 8", "e1c1", 7, 8},
    {"r3k2r/8/8/8/8/8/8/R3K2R b KQkq - 6 8", "e8g8", 7, 9},
    {"r3k2r/8/8/8/8/8/8/R3K2R b KQkq - 6 8", "e8c8", 7, 9},
    {"8/P7/8/8/8/8/8/4K2k w - - 14 22", "a7a8q", 0, 22},
    {"1n6/P7/8/8/8/8/8/4K2k w - - 8 12", "a7b8q", 0, 12},
    {"4K2k/8/8/8/8/8/p7/8 b - - 3 9", "a2a1q", 0, 10},
    {"4K2k/8/8/8/8/8/p7/1N6 b - - 4 6", "a2b1q", 0, 7}
  ]

  test "Board.new/0 starts at the standard FEN clocks" do
    assert_clocks(Board.new(), 0, 1, "new")
    assert_clocks(Board.new(:empty), 0, 1, "empty")

    {_s, loaded} = Fen.load("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1")
    assert_clocks(loaded, 0, 1, "start fen")
    assert loaded.active_color == Board.new().active_color
  end

  test "opening plies keep halfmove, fifty, and fullmove in step" do
    played =
      Enum.with_index(@opening, 1)
      |> Enum.reduce(Board.new(), fn {{mv, half, full}, ply}, board ->
        next = step(board, mv, half, full)
        expected = if rem(ply, 2) == 1, do: <<1::1>>, else: <<0::1>>
        assert next.active_color == expected, mv
        next
      end)

    fen = "r1bqkb1r/pppppppp/1nn5/4P3/2B5/5N2/PPPP1PPP/RNBQK2R w KQkq - 5 5"
    {_s, loaded} = Fen.load(fen)
    assert_clocks(loaded, 5, 5, fen)
    assert Utils.which_piece?(played, "e5") == :P
    assert Utils.which_piece?(played, "b6") == :n
    assert Utils.which_piece?(played, "c4") == :B
    assert Utils.which_piece?(loaded, "b6") == :n
    assert Utils.which_piece?(loaded, "f3") == :N
    assert played.active_color == loaded.active_color
  end

  test "a FEN with halfmove >= 2 loads the real clocks" do
    fens = [
      "4k3/8/8/8/8/8/8/4K3 w - - 2 2",
      "4k3/8/8/8/8/8/8/4K3 b - - 2 2",
      "4k3/8/8/8/8/8/8/4K3 w - - 17 40",
      "4k3/8/8/8/8/8/8/4K3 b - - 99 70",
      "rnbqkb1r/pppppppp/8/3nP3/8/5N2/PPPP1PPP/RNBQKB1R b KQkq - 2 3"
    ]

    Enum.each(fens, fn fen ->
      {state, board} = Fen.load(fen)
      {half, full} = fen_clocks(fen)
      assert_clocks(board, half, full, fen)
      assert state.halfmove_clock == half
      assert state.fullmove_number == full
      assert half >= 2
    end)
  end

  test "quiet, pawn, capture, en passant, castling, and promotion continue from halfmove >= 2" do
    Enum.each(@from_fen, fn {fen, mv, half, full} ->
      {_s, board} = Fen.load(fen)
      {loaded_half, loaded_full} = fen_clocks(fen)
      assert_clocks(board, loaded_half, loaded_full, "load #{fen}")
      assert loaded_half >= 2
      step(board, mv, half, full)
    end)
  end

  test "castling, en passant, and promotion are the moves that change the clock" do
    {_s, board} = Fen.load("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 6 8")
    castled = step(board, "e1g1", 7, 8)
    assert Utils.which_piece?(castled, "g1") == :K
    assert Utils.which_piece?(castled, "f1") == :R
    assert Utils.which_piece?(castled, "e1") == nil
    assert Utils.which_piece?(castled, "h1") == nil

    {_s, board} = Fen.load("r3k2r/8/8/8/8/8/8/R3K2R b KQkq - 6 8")
    castled = step(board, "e8c8", 7, 9)
    assert Utils.which_piece?(castled, "c8") == :k
    assert Utils.which_piece?(castled, "d8") == :r

    {_s, board} = Fen.load("4k3/8/8/3pP3/8/8/8/4K3 w - d6 4 9")
    ep = step(board, "e5d6", 0, 9)
    assert Utils.which_piece?(ep, "d6") == :P
    assert Utils.which_piece?(ep, "d5") == nil
    assert ep.en_passant == nil

    {_s, board} = Fen.load("4k3/8/8/8/3Pp3/8/8/4K3 b - d3 6 9")
    ep = step(board, "e4d3", 0, 10)
    assert Utils.which_piece?(ep, "d3") == :p
    assert Utils.which_piece?(ep, "d4") == nil

    {_s, board} = Fen.load("8/P7/8/8/8/8/8/4K2k w - - 14 22")
    promo = step(board, "a7a8q", 0, 22)
    assert Utils.which_piece?(promo, "a8") == :Q
    assert Utils.which_piece?(promo, "a7") == nil

    {_s, board} = Fen.load("1n6/P7/8/8/8/8/8/4K2k w - - 8 12")
    promo = step(board, "a7b8q", 0, 12)
    assert Utils.which_piece?(promo, "b8") == :Q
    assert Utils.which_piece?(promo, "b7") == nil

    {_s, board} = Fen.load("4K2k/8/8/8/8/8/p7/8 b - - 3 9")
    promo = step(board, "a2a1q", 0, 10)
    assert Utils.which_piece?(promo, "a1") == :q

    {_s, board} = Fen.load("4K2k/8/8/8/8/8/p7/1N6 b - - 4 6")
    promo = step(board, "a2b1q", 0, 7)
    assert Utils.which_piece?(promo, "b1") == :q
    assert Utils.which_piece?(promo, "a2") == nil
  end

  test "increment_count/1 and reset_halfmove_clock/1 accept any non-negative halfmove" do
    white = Board.new()
    black = Board.set_active_color(white, "b")

    for half <- [0, 1, 2, 17, 50, 99] do
      w = %{white | halfmove_clock: half, fifty: half, fullmove_number: 8}
      b = %{black | halfmove_clock: half, fifty: half, fullmove_number: 8}

      assert_clocks(Board.increment_count(w), half + 1, 8, "inc white #{half}")
      assert_clocks(Board.increment_count(b), half + 1, 9, "inc black #{half}")
      assert_clocks(Board.reset_halfmove_clock(w), 0, 8, "reset white #{half}")
      assert_clocks(Board.reset_halfmove_clock(b), 0, 9, "reset black #{half}")
    end
  end

  test "fifty-move draw still triggers at 100 plies and a pawn move clears it" do
    {_s, at_100} = Fen.load("4k3/8/8/8/8/8/8/4K3 w - - 100 80")
    assert_clocks(at_100, 100, 80, "fen 100")
    assert Board.draw?(at_100)

    {_s, white} = Fen.load("4k3/8/8/8/8/8/8/4K1N1 w - - 99 40")
    refute Board.draw?(white)
    quiet = step(white, "g1f3", 100, 40)
    assert Board.draw?(quiet)

    {_s, black} = Fen.load("4k3/8/8/8/8/8/8/4K3 b - - 99 40")
    quiet = step(black, "e8e7", 100, 41)
    assert Board.draw?(quiet)

    {_s, pawn} = Fen.load("4k3/8/8/8/8/8/4P3/4K3 w - - 99 40")
    pushed = step(pawn, "e2e3", 0, 40)
    refute Board.draw?(pushed)

    {_s, black_pawn} = Fen.load("4k3/4p3/8/8/8/8/8/4K3 b - - 99 40")
    pushed = step(black_pawn, "e7e6", 0, 41)
    refute Board.draw?(pushed)
  end

  test "uci position keeps the real clocks through startpos and fen moves" do
    state =
      UCI.dispatch(
        "position startpos moves e2e4 g8f6 e4e5 f6d5 g1f3 b8c6 f1c4 d5b6",
        %State{}
      )

    assert_clocks(state.board, 5, 5, "startpos moves")

    state =
      UCI.dispatch(
        "position fen 4k3/8/8/8/8/8/8/4K2R w K - 5 20 moves h1h2",
        %State{}
      )

    assert_clocks(state.board, 6, 20, "fen white quiet")

    state =
      UCI.dispatch(
        "position fen r3k2r/8/8/8/8/8/8/R3K2R b KQkq - 6 8 moves e8g8",
        %State{}
      )

    assert_clocks(state.board, 7, 9, "fen black castle")
    assert Utils.which_piece?(state.board, "g8") == :k
    assert Utils.which_piece?(state.board, "f8") == :r
  end

  test "printed PV is the searched line, not a slice of the clocks" do
    start = Board.new()
    start_pv = pv_of(start)
    assert length(start_pv) == 1
    assert hd(start_pv) in Utils.generate_moves(start)

    played =
      start
      |> Board.move("e2e4")
      |> Board.move("g8f6")

    assert_clocks(played, 1, 2, "after 1. e4 Nf6")
    assert played.moves == ["e2e4", "g8f6"]

    line = pv_of(played)
    assert length(line) == 1
    refute "e2e4" in line
    refute "g8f6" in line
    assert hd(line) in Utils.generate_moves(played)

    {_s, high} = Fen.load("4k3/8/8/8/8/8/8/4K2R w K - 5 20")
    high = Board.move(high, "h1h2")
    assert_clocks(high, 6, 20, "before pv search")

    line = pv_of(high)
    assert length(line) == 1
    refute hd(line) == "h1h2"
    assert hd(line) in Utils.generate_moves(high)
  end

  defp step(board, move, half, full) do
    via_move = Board.move(board, move)
    via_search = Board.apply_search(board, move)

    assert %Board{} = via_move, "Board.move rejected #{move}"
    assert %Board{} = via_search, "apply_search rejected #{move}"

    assert_clocks(via_move, half, full, "move #{move}")
    assert_clocks(via_search, half, full, "search #{move}")
    assert via_search.active_color == via_move.active_color, move

    via_move
  end

  defp assert_clocks(board, half, full, label) do
    got = {board.halfmove_clock, board.fifty, board.fullmove_number}
    assert got == {half, half, full}, "#{label}: #{inspect(got)}"
  end

  defp fen_clocks(fen) do
    [half, full] =
      fen
      |> String.split()
      |> Enum.take(-2)
      |> Enum.map(&String.to_integer/1)

    {half, full}
  end

  defp pv_of(board) do
    output =
      capture_io(fn ->
        MinimaxABPruning.find(board, 1, -100, 100)
      end)

    case Regex.run(~r/\bpv ([^\n]*)/, output) do
      [_, pv] ->
        moves = String.split(pv, " ", trim: true)
        assert output =~ "currmove #{hd(moves)}"
        moves

      _ ->
        flunk("no pv in:\n#{output}")
    end
  end
end
