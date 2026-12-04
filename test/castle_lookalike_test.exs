defmodule Laveno.CastleLookalikeTest do
  use ExUnit.Case, async: true

  alias Laveno.Board
  alias Laveno.Board.Utils
  alias Laveno.Evaluation.Check
  alias Laveno.Fen

  @mate "rnb1Q1nr/pp1p4/k1pBp1B1/2N3pp/NP1RP1p1/2N2P2/PPP1K1PP/5BNR b - - 0 1"

  test "a queen on e8 does not invent castles that save a mated king" do
    board = load!(@mate)

    assert Utils.in_check?(board)
    assert Utils.generate_moves(board) == []
    assert Check.eval(board) == 10_000
  end

  test "white queen and rook slides use the castle strings" do
    queen = load!("4k3/8/8/8/8/8/1K6/4Q3 w kq - 0 1")
    assert_slide(queen, "e1g1", :Q, "b2")
    assert_slide(queen, "e1c1", :Q, "b2")

    rook = load!("4k3/8/8/8/8/8/1K6/4R3 w kq - 0 1")
    assert_slide(rook, "e1g1", :R, "b2")
    assert_slide(rook, "e1c1", :R, "b2")
  end

  test "black queen and rook slides use the castle strings" do
    queen = load!("4q3/8/k7/8/8/8/8/4K3 b KQ - 0 1")
    assert_slide(queen, "e8g8", :q, "a6")
    assert_slide(queen, "e8c8", :q, "a6")

    rook = load!("4r3/8/k7/8/8/8/8/4K3 b KQ - 0 1")
    assert_slide(rook, "e8g8", :r, "a6")
    assert_slide(rook, "e8c8", :r, "a6")
  end

  test "a slide onto an attacked square is still legal for a queen or rook" do
    assert_slide(load!("k5r1/8/8/8/8/8/8/1K2Q3 w - - 0 1"), "e1g1", :Q, "b1")
    assert_slide(load!("7k/8/8/8/8/b7/8/1K2Q3 w - - 0 1"), "e1c1", :Q, "b1")
    assert_slide(load!("k5r1/8/8/8/8/8/8/1K2R3 w - - 0 1"), "e1g1", :R, "b1")
    assert_slide(load!("1k2q3/8/8/8/8/8/6R1/7K b - - 0 1"), "e8g8", :q, "b8")
    assert_slide(load!("1k2r3/8/b7/8/8/8/8/7K b - - 0 1"), "e8c8", :r, "b8")
  end

  test "a lookalike that only saves a phantom king is not legal" do
    white = load!("r6k/8/8/8/8/8/8/K3Q3 w - - 0 1")
    assert Utils.in_check?(white)
    refute "e1g1" in Utils.generate_moves(white)
    refute "e1c1" in Utils.generate_moves(white)

    black = load!("4q3/8/k7/2N5/8/8/8/4K3 b - - 0 1")
    assert Utils.in_check?(black)
    refute "e8g8" in Utils.generate_moves(black)
    refute "e8c8" in Utils.generate_moves(black)

    rook = load!("r6k/8/8/8/8/8/8/K3R3 w - - 0 1")
    assert Utils.in_check?(rook)
    refute "e1g1" in Utils.generate_moves(rook)
    refute "e1c1" in Utils.generate_moves(rook)
  end

  test "a stale castling bit does not reject a queen or rook slide" do
    queen = load!("7k/8/8/8/8/8/6K1/4Q3 w K - 0 1")
    assert_slide(queen, "e1g1", :Q, "g2")
    assert_slide(queen, "e1c1", :Q, "g2")

    rook = load!("7k/8/8/8/8/8/6K1/4R3 w Q - 0 1")
    assert_slide(rook, "e1g1", :R, "g2")
    assert_slide(rook, "e1c1", :R, "g2")

    black = load!("4q3/6k1/8/8/8/8/8/7K b k - 0 1")
    assert_slide(black, "e8g8", :q, "g7")

    black_queen = load!("4q3/6k1/8/8/8/8/8/7K b q - 0 1")
    assert_slide(black_queen, "e8c8", :q, "g7")
  end

  test "a lookalike capture does not clear a rook that stays in the corner" do
    board = load!("r3k3/8/8/8/8/8/1K6/4Q1r1 w q - 0 1")
    assert_slide(board, "e1g1", :Q, "b2")
    assert Utils.which_piece?(Board.move(board, "e1g1"), "a8") == :r
  end

  test "all four castles are generated and applied as king and rook moves" do
    white = load!("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1")
    assert "e1g1" in Utils.generate_moves(white)
    assert "e1c1" in Utils.generate_moves(white)

    kingside = Board.move(white, "e1g1")
    assert Utils.which_piece?(kingside, "g1") == :K
    assert Utils.which_piece?(kingside, "f1") == :R
    assert Utils.which_piece?(kingside, "e1") == nil
    assert Utils.which_piece?(kingside, "h1") == nil
    assert kingside.castles == <<0::2, 1::1, 1::1>>

    queenside = Board.move(white, "e1c1")
    assert Utils.which_piece?(queenside, "c1") == :K
    assert Utils.which_piece?(queenside, "d1") == :R
    assert Utils.which_piece?(queenside, "a1") == nil
    assert Utils.which_piece?(queenside, "e1") == nil
    assert queenside.castles == <<0::2, 1::1, 1::1>>

    black = load!("r3k2r/8/8/8/8/8/8/R3K2R b KQkq - 0 1")
    assert "e8g8" in Utils.generate_moves(black)
    assert "e8c8" in Utils.generate_moves(black)

    black_kingside = Board.move(black, "e8g8")
    assert Utils.which_piece?(black_kingside, "g8") == :k
    assert Utils.which_piece?(black_kingside, "f8") == :r
    assert Utils.which_piece?(black_kingside, "e8") == nil
    assert Utils.which_piece?(black_kingside, "h8") == nil
    assert black_kingside.castles == <<1::1, 1::1, 0::2>>

    black_queenside = Board.move(black, "e8c8")
    assert Utils.which_piece?(black_queenside, "c8") == :k
    assert Utils.which_piece?(black_queenside, "d8") == :r
    assert Utils.which_piece?(black_queenside, "a8") == nil
    assert Utils.which_piece?(black_queenside, "e8") == nil
    assert black_queenside.castles == <<1::1, 1::1, 0::2>>
  end

  test "castling is refused in check and through an attacked square" do
    checked = load!("r3k2r/8/8/8/8/8/4r3/R3K2R w KQkq - 0 1")
    assert Utils.in_check?(checked)
    refute "e1g1" in Utils.generate_moves(checked)
    refute "e1c1" in Utils.generate_moves(checked)
    refute Utils.valid_move?(checked, "e1g1")
    refute Utils.valid_move?(checked, "e1c1")

    black_checked = load!("r3k2r/4Q3/8/8/8/8/8/4K3 b kq - 0 1")
    assert Utils.in_check?(black_checked)
    refute "e8g8" in Utils.generate_moves(black_checked)
    refute "e8c8" in Utils.generate_moves(black_checked)
    refute Utils.valid_move?(black_checked, "e8g8")
    refute Utils.valid_move?(black_checked, "e8c8")

    kingside_transit = load!("r3k2r/8/8/8/8/8/5r2/R3K2R w KQkq - 0 1")
    refute Utils.in_check?(kingside_transit)
    refute "e1g1" in Utils.generate_moves(kingside_transit)
    assert "e1c1" in Utils.generate_moves(kingside_transit)
    refute Utils.valid_move?(kingside_transit, "e1g1")

    queenside_transit = load!("r3k2r/8/8/8/8/b7/8/R3K2R w KQkq - 0 1")
    refute "e1c1" in Utils.generate_moves(queenside_transit)
    assert "e1g1" in Utils.generate_moves(queenside_transit)
    refute Utils.valid_move?(queenside_transit, "e1c1")

    black_kingside = load!("r3k2r/5R2/8/8/8/8/8/4K3 b kq - 0 1")
    refute "e8g8" in Utils.generate_moves(black_kingside)
    assert "e8c8" in Utils.generate_moves(black_kingside)
    refute Utils.valid_move?(black_kingside, "e8g8")

    black_queenside = load!("r3k2r/8/1N6/8/8/8/8/4K3 b kq - 0 1")
    refute "e8c8" in Utils.generate_moves(black_queenside)
    assert "e8g8" in Utils.generate_moves(black_queenside)
    refute Utils.valid_move?(black_queenside, "e8c8")
  end

  test "a king cannot walk e1g1 when its rook is not on h1" do
    for fen <- [
          "4k3/8/8/8/8/8/8/3RK3 w - - 0 1",
          "4k3/8/8/8/8/8/8/3RK3 w K - 0 1"
        ] do
      board = load!(fen)
      refute "e1g1" in Utils.generate_moves(board)
      assert Board.move(board, "e1g1") == {:error, "invalid move"}
      assert Utils.which_piece?(board, "e1") == :K
      assert Utils.which_piece?(board, "d1") == :R
    end
  end

  test "Board.move castles from home squares even when the rights bit is off" do
    board = load!("4k3/8/8/8/8/8/8/R3K2R w - - 0 1")

    refute "e1g1" in Utils.generate_moves(board)
    refute "e1c1" in Utils.generate_moves(board)
    refute Utils.valid_move?(board, "e1g1")
    refute Utils.valid_move?(board, "e1c1")

    moved = Board.move(board, "e1g1")
    assert %Board{} = moved
    assert Utils.which_piece?(moved, "g1") == :K
    assert Utils.which_piece?(moved, "f1") == :R
    assert Utils.which_piece?(moved, "e1") == nil
    assert Utils.which_piece?(moved, "h1") == nil
  end

  defp assert_slide(board, move, piece, king_sq) do
    moves = Utils.generate_moves(board)
    assert move in moves
    assert Enum.count(moves, &(&1 == move)) == 1
    assert Utils.valid_move?(board, move)

    <<from::binary-size(2), to::binary-size(2)>> = move
    king = Utils.which_piece?(board, king_sq)
    hop = rook_hop(move)

    moved = Board.move(board, move)
    assert %Board{} = moved
    assert Utils.which_piece?(moved, to) == piece
    assert Utils.which_piece?(moved, from) == nil
    assert Utils.which_piece?(moved, king_sq) == king
    assert Utils.which_piece?(moved, hop) == Utils.which_piece?(board, hop)
    assert moved.castles == board.castles

    searched = Board.apply_search(board, move)
    assert %Board{} = searched
    assert Utils.which_piece?(searched, to) == piece
    assert Utils.which_piece?(searched, from) == nil
    assert Utils.which_piece?(searched, king_sq) == king
    assert Utils.which_piece?(searched, hop) == Utils.which_piece?(board, hop)
  end

  defp rook_hop("e1g1"), do: "f1"
  defp rook_hop("e1c1"), do: "d1"
  defp rook_hop("e8g8"), do: "f8"
  defp rook_hop("e8c8"), do: "d8"

  defp load!(fen) do
    {_state, board} = Fen.load(fen)
    board
  end
end
