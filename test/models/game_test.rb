# frozen_string_literal: true

require "test_helper"

class GameTest < ActiveSupport::TestCase
  # Pedrito eligió "medio" y le tocó CAMISA, pero todavía no tocó Jugar.
  setup do
    @game = Game.create!(player: players(:pedrito), cryptic: cryptics(:camisa))
  end

  test "una partida nueva arranca en pending con los contadores en cero" do
    assert @game.pending?
    assert_equal 0, @game.points
    assert_not @game.daily?
    assert_equal Game::MAX_ATTEMPTS, @game.attempts_left
    assert_equal Game::MAX_HINTS, @game.hints_left
    assert_not @game.finished?
  end

  test "un jugador no puede tener dos partidas del mismo críptico (modelo)" do
    duplicate = Game.new(player: players(:pedrito), cryptic: cryptics(:camisa))

    assert_not duplicate.valid?
    assert duplicate.errors.of_kind?(:cryptic_id, :taken)
  end

  test "un jugador no puede tener dos partidas del mismo críptico (base)" do
    duplicate = Game.new(player: players(:pedrito), cryptic: cryptics(:camisa))

    assert_raises(ActiveRecord::RecordNotUnique) { duplicate.save(validate: false) }
  end

  test "otro jugador sí puede jugar el mismo críptico" do
    other = Game.new(player: players(:bloqueado), cryptic: cryptics(:camisa))

    assert other.valid?
  end

  test "no se pueden usar más de 4 pistas (modelo y base)" do
    @game.hints_used = Game::MAX_HINTS + 1

    assert_not @game.valid?
    assert_raises(ActiveRecord::StatementInvalid) { @game.save(validate: false) }
  end

  test "no se pueden tener más de 5 intentos" do
    @game.attempts_count = Game::MAX_ATTEMPTS + 1

    assert_not @game.valid?
  end

  test "un estado desconocido es inválido" do
    @game.status = "ganada"

    assert_not @game.valid?
    assert @game.errors.of_kind?(:status, :inclusion)
  end

  test "open y finished separan las partidas por estado" do
    assert_includes Game.open, @game

    @game.update!(status: "solved")

    assert_includes Game.finished, @game
    assert_not_includes Game.open, @game
  end
end
