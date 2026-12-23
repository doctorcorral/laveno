defmodule Laveno.Finders.MinimaxABPruning do
  alias Laveno.Board
  alias Laveno.Board.Utils
  alias Laveno.Evaluation.Evaluator

  @infinity_plus 100
  @infinity_minus -100

  def find(board, 0, _alpha, _beta) do
    {Evaluator.eval(board), board}
  end

  def find(board = %{checkmate: true}, _depth, _alpha, _beta), do: Evaluator.eval(board)

  def find(board = %{active_color: <<0::1>>}, depth, init_alpha, init_beta) do
    moves = Utils.generate_moves(board) |> Enum.shuffle()

    {total_eval, local_moves, _alpha, _bheta} =
      Enum.reduce_while(
        moves,
        {@infinity_minus, "", init_alpha, init_beta},
        fn move, {maxeval, _pmove, alpha, beta} ->
          with {eval, moves_path} <- board |> Board.move(move) |> find(depth - 1, alpha, beta),
               local_maxeval <- max(maxeval, eval),
               alpha <- max(alpha, eval) do
            case beta < alpha do
              true -> {:halt, {local_maxeval, moves_path, alpha, beta}}
              false -> {:cont, {local_maxeval, moves_path, alpha, beta}}
            end
          end
        end
      )

    [{"eval_w", evaluation, _moves}] = :ets.lookup(:laveno_search, "eval_w")

    if evaluation < total_eval do
      :ets.insert(:laveno_search, {"eval_w", total_eval, local_moves.moves})
    end

    :ets.insert(:laveno_search, {"eval", total_eval, local_moves.moves})
    :ets.update_counter(:laveno_search, :nodes, {2, 1})

    [nodes: nds] = :ets.lookup(:laveno_search, :nodes)

    report_pv(board, total_eval, local_moves, nds)

    {total_eval, local_moves}
  end

  def find(board = %{active_color: <<1::1>>}, depth, init_alpha, init_beta) do
    moves = Utils.generate_moves(board) |> Enum.shuffle()

    {total_eval, local_moves, _alpha, _bheta} =
      Enum.reduce_while(
        moves,
        {@infinity_plus, "", init_alpha, init_beta},
        fn move, {mineval, _pmove, alpha, beta} ->
          with {eval, moves_path} <- board |> Board.move(move) |> find(depth - 1, alpha, beta),
               local_mineval <- min(mineval, eval),
               beta <- min(beta, eval) do
            case beta < alpha do
              true -> {:halt, {local_mineval, moves_path, alpha, beta}}
              false -> {:cont, {local_mineval, moves_path, alpha, beta}}
            end
          end
        end
      )

    [{"eval_b", evaluation, _moves}] = :ets.lookup(:laveno_search, "eval_b")

    if evaluation > total_eval do
      :ets.insert(:laveno_search, {"eval_b", total_eval, local_moves.moves})
    end

    :ets.insert(:laveno_search, {"eval", total_eval, local_moves.moves})
    :ets.update_counter(:laveno_search, :nodes, {2, 1})

    [nodes: nds] = :ets.lookup(:laveno_search, :nodes)

    report_pv(board, total_eval, local_moves, nds)

    {total_eval, local_moves}
  end

  # The leaf move list is the position's history plus the line just searched.
  # Slice from that history so the printed PV does not depend on the clocks
  # (a FEN fullmove/halfmove is not a count of entries in `board.moves`).
  defp report_pv(board, total_eval, local_moves, nds) do
    pv = pv_tail(board, local_moves)

    IO.puts(
      "info multipv 1 depth 2 score cp " <>
        to_string(total_eval * 100) <>
        " time 1 nodes #{to_string(nds)}  hashfull 0 pv " <>
        Enum.join(pv, " ")
    )

    case pv do
      [currmove | _] ->
        IO.puts("info depth 24 currmove " <> currmove <> " currmovenumber 0")

      [] ->
        :ok
    end
  end

  defp pv_tail(%{moves: prior}, %{moves: moves}) when is_list(prior) and is_list(moves) do
    Enum.drop(moves, length(prior))
  end

  defp pv_tail(_, _), do: []
end
