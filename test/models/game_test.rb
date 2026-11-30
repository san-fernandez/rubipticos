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

    @game.update!(status: "solved", started_at: Time.current, finished_at: Time.current, elapsed_seconds: 0)

    assert_includes Game.finished, @game
    assert_not_includes Game.open, @game
  end

  test "start! pasa la partida a playing y guarda la hora del servidor" do
    travel_to Time.zone.local(2026, 11, 26, 10, 0, 0) do
      @game.start!

      assert @game.reload.playing?
      assert_equal Time.current, @game.started_at
    end
  end

  test "start! dos veces no reinicia el reloj" do
    @game.start!
    first_start = @game.started_at

    travel 5.minutes do
      @game.start!
    end

    assert_equal first_start, @game.reload.started_at
  end

  test "start! en una partida terminada lanza NotPlayable" do
    @game.start!
    @game.surrender!

    assert_raises(Game::NotPlayable) { @game.start! }
  end

  test "una partida que ya arrancó necesita hora de inicio (modelo y base)" do
    @game.status = "playing"

    assert_not @game.valid?
    assert @game.errors.of_kind?(:started_at, :blank)
    assert_raises(ActiveRecord::StatementInvalid) { @game.save(validate: false) }
  end

  test "hint! suma de a una pista y las desbloquea en orden" do
    @game.start!
    @game.hint!
    @game.hint!

    assert_equal 2, @game.reload.hints_used
    assert_equal %i[type definitions], @game.unlocked_hints
    assert_equal :indicators_and_material, @game.next_hint
  end

  test "no se puede pedir una quinta pista" do
    @game.start!
    Game::MAX_HINTS.times { @game.hint! }

    error = assert_raises(Game::NotPlayable) { @game.hint! }
    assert_equal "Ya usaste las 4 pistas.", error.message
    assert_equal 4, @game.reload.hints_used
    assert_nil @game.next_hint
  end

  test "no se puede pedir pista antes de tocar Jugar" do
    assert_raises(Game::NotPlayable) { @game.hint! }
    assert_equal 0, @game.reload.hints_used
  end

  test "surrender! cierra la partida con el tiempo del servidor y 0 puntos" do
    travel_to Time.zone.local(2026, 11, 30, 10, 0, 0) do
      @game.start!
      travel 4.minutes + 7.seconds
      @game.surrender!

      @game.reload
      assert @game.surrendered?
      assert_equal Time.current, @game.finished_at
      assert_equal 247, @game.elapsed_seconds
      assert_equal 0, @game.points
    end
  end

  test "no se puede rendir antes de tocar Jugar" do
    assert_raises(Game::NotPlayable) { @game.surrender! }
    assert @game.reload.pending?
  end

  test "no se puede rendir dos veces" do
    @game.start!
    @game.surrender!

    assert_raises(Game::NotPlayable) { @game.surrender! }
  end

  test "una partida terminada necesita hora de fin y tiempo (modelo y base)" do
    @game.status = "surrendered"
    @game.started_at = Time.current

    assert_not @game.valid?
    assert @game.errors.of_kind?(:finished_at, :blank)
    assert @game.errors.of_kind?(:elapsed_seconds, :blank)
    assert_raises(ActiveRecord::StatementInvalid) { @game.save(validate: false) }
  end
end
