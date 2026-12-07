# frozen_string_literal: true

require "test_helper"

class GameTest < ActiveSupport::TestCase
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

  test "guess! compara normalizado: mayúsculas, tildes, espacios y signos no importan" do
    @game.start!

    assert_equal :solved, @game.guess!(" Camísa! ")
    assert @game.reload.solved?
    assert_equal 1, @game.attempts_count
  end

  test "guess! distingue la Ñ de la N" do
    @game.start!
    @game.cryptic.update_columns(answer: "AÑO")

    assert_equal :wrong, @game.guess!("ano")
    assert_equal :solved, @game.guess!("año")
  end

  test "una respuesta incorrecta suma un intento y la partida sigue" do
    @game.start!

    assert_equal :wrong, @game.guess!("casa")
    assert_equal 1, @game.reload.attempts_count
    assert @game.playing?
  end

  test "una respuesta vacía no consume intento" do
    @game.start!

    assert_equal :empty, @game.guess!("")
    assert_equal :empty, @game.guess!("¿?")
    assert_equal 0, @game.reload.attempts_count
  end

  test "el quinto fallo termina la partida como rendida con 0 puntos" do
    @game.start!
    4.times { assert_equal :wrong, @game.guess!("casa") }

    assert_equal :out_of_attempts, @game.guess!("casa")
    @game.reload
    assert @game.surrendered?
    assert_equal 5, @game.attempts_count
    assert_equal 0, @game.points
    assert_not_nil @game.finished_at
  end

  test "acertar guarda el tiempo del servidor" do
    travel_to Time.zone.local(2026, 11, 30, 10, 0, 0) do
      @game.start!
      travel 90.seconds
      @game.guess!("camisa")

      @game.reload
      assert @game.solved?
      assert_equal Time.current, @game.finished_at
      assert_equal 90, @game.elapsed_seconds
    end
  end

  test "no se puede responder antes de tocar Jugar ni con la partida terminada" do
    assert_raises(Game::NotPlayable) { @game.guess!("camisa") }

    @game.start!
    @game.surrender!
    assert_raises(Game::NotPlayable) { @game.guess!("camisa") }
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
    assert_equal "Ya usaste todas las pistas.", error.message
    assert_equal 4, @game.reload.hints_used
    assert_nil @game.next_hint
  end

  # Doble definición con ayuda: no tiene indicador ni material.
  def double_definition
    cryptics(:gato_inactivo).tap { |cryptic| cryptic.update_columns(help: "Pensá en un animal.") }
  end

  test "una doble definición saltea la pista de indicador y material, que no tiene nada para mostrar" do
    game = Game.create!(player: Player.create!(name: "Marcelina"), cryptic: double_definition)
    game.start!
    2.times { game.hint! }

    assert_equal :help, game.next_hint
    game.hint!

    assert_equal %i[type definitions help], game.unlocked_hints
    assert_equal 3, game.hints_used
    assert_equal 0, game.hints_left
    assert_raises(Game::NotPlayable) { game.hint! }
  end

  test "una doble definición con todas las pistas resta tres, no cuatro" do
    game = Game.create!(player: Player.create!(name: "Marcelina"), cryptic: double_definition)
    game.start!
    3.times { game.hint! }

    game.guess!("gato")

    # fácil: 100 × 1 (a tiempo) × 0,4 (3 pistas) × 1,05 (primer día de racha)
    assert_equal 42, game.points
  end

  test "un críptico sin ayuda no ofrece la cuarta pista" do
    @game.cryptic.update_columns(help: nil)
    @game.start!
    3.times { @game.hint! }

    assert_nil @game.next_hint
    assert_equal 0, @game.hints_left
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

  def solve_control_example
    travel_to Time.zone.local(2026, 12, 3, 10, 0, 0) do
      @game.player.update_columns(current_streak: 3, best_streak: 3, last_solved_on: Date.new(2026, 12, 2))
      @game.start!
      @game.hint!
      travel 240.seconds
      @game.guess!("camisa")
    end
    @game.reload
  end

  test "resolver calcula los puntos: el ejemplo del enunciado da 144" do
    solve_control_example

    assert @game.solved?
    assert_equal 144, @game.points
  end

  test "resolver actualiza la racha del jugador" do
    solve_control_example
    player = @game.player.reload

    assert_equal 4, player.current_streak
    assert_equal Date.new(2026, 12, 3), player.last_solved_on
  end

  test "el Críptico del día vale el doble" do
    @game.update!(daily: true)

    solve_control_example

    assert_equal 288, @game.points
  end

  test "la racha usa el día de Argentina aunque en UTC ya sea el siguiente" do
    travel_to Time.zone.local(2026, 12, 3, 23, 30, 0) do
      assert_equal Date.new(2026, 12, 4), Time.current.utc.to_date
      @game.start!
      @game.guess!("camisa")
    end

    assert_equal Date.new(2026, 12, 3), @game.player.reload.last_solved_on
  end

  test "si falla el puntaje no se guarda nada: ni la partida ni la racha" do
    difficulty_settings(:medio).destroy!
    @game.start!

    assert_raises(ActiveRecord::RecordNotFound) { @game.guess!("camisa") }

    @game.reload
    assert @game.playing?
    assert_equal 0, @game.attempts_count
    assert_equal 0, @game.points
    assert_nil @game.player.reload.last_solved_on
  end

  test "rendirse no suma racha ni puntos" do
    @game.start!
    @game.surrender!

    assert_equal 0, @game.reload.points
    assert_equal 0, @game.player.reload.current_streak
    assert_nil @game.player.last_solved_on
  end

  test "un jugador no puede tener dos partidas abiertas, ni en el modelo ni en la base" do
    other = @game.player.games.build(cryptic: cryptics(:gato_inactivo))

    assert_not other.valid?
    assert_raises(ActiveRecord::RecordNotUnique) { other.save!(validate: false) }
  end

  test "una copia vieja de la partida no puede rendir una partida ya resuelta" do
    @game.start!
    stale = Game.find(@game.id)
    @game.guess!(@game.cryptic.answer)

    assert_raises(Game::NotPlayable) { stale.surrender! }
    assert @game.reload.solved?
  end

  test "dos copias de la partida no pierden intentos" do
    @game.start!
    stale = Game.find(@game.id)

    @game.guess!("mal")
    stale.guess!("peor")

    assert_equal 2, @game.reload.attempts_count
  end
end
