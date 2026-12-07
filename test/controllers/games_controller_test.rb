# frozen_string_literal: true

require "test_helper"

class GamesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @player = players(:pedrito)
  end

  def start_game
    game = @player.games.create!(cryptic: cryptics(:camisa))
    game.start!
    sign_in_player(@player)
    game
  end

  test "sin jugador, elegir dificultad pide primero el nombre" do
    get new_game_path

    assert_redirected_to new_player_path
  end

  test "elegir dificultad muestra los tres botones" do
    sign_in_player(@player)

    get new_game_path

    assert_response :success
    Cryptic::DIFFICULTY_LABELS.each_value do |label|
      assert_select "button", text: label
    end
  end

  test "con una partida abierta, elegir dificultad la retoma" do
    game = @player.games.create!(cryptic: cryptics(:camisa))
    sign_in_player(@player)

    get new_game_path

    assert_redirected_to game_path(game)
  end

  test "elegir medio crea una partida pendiente con un críptico no jugado" do
    sign_in_player(@player)

    assert_difference -> { @player.games.count }, 1 do
      post games_path, params: { difficulty: "medio" }
    end

    game = @player.games.last
    assert game.pending?
    assert_equal cryptics(:camisa), game.cryptic
    assert_redirected_to game_path(game)
  end

  test "si no quedan crípticos de esa dificultad, avisa y no crea nada" do
    sign_in_player(@player)

    assert_no_difference -> { Game.count } do
      post games_path, params: { difficulty: "facil" }
    end

    assert_redirected_to new_game_path
    follow_redirect!
    assert_match "No quedan crípticos de esa dificultad", response.body
  end

  test "con una partida abierta, crear otra la retoma (dos pestañas)" do
    game = @player.games.create!(cryptic: cryptics(:camisa))
    sign_in_player(@player)

    assert_no_difference -> { Game.count } do
      post games_path, params: { difficulty: "medio" }
    end

    assert_redirected_to game_path(game)
  end

  test "la partida pendiente muestra Jugar y no revela el críptico" do
    camisa = cryptics(:camisa)
    game = @player.games.create!(cryptic: camisa)
    sign_in_player(@player)

    get game_path(game)

    assert_response :success
    assert_select "button", text: "Jugar"
    assert_no_match camisa.statement, response.body
    assert_no_match camisa.enumeration, response.body
    assert_no_match camisa.answer, response.body
  end

  test "tocar Jugar arranca la partida con la hora del servidor" do
    game = @player.games.create!(cryptic: cryptics(:camisa))
    sign_in_player(@player)

    travel_to Time.zone.local(2026, 11, 30, 10, 0, 0) do
      post start_game_path(game)

      assert game.reload.playing?
      assert_equal Time.current, game.started_at
    end
    assert_redirected_to game_path(game)
  end

  test "la partida en juego muestra el enunciado y no revela respuesta ni pistas" do
    camisa = cryptics(:camisa)
    game = @player.games.create!(cryptic: camisa)
    game.start!
    sign_in_player(@player)

    get game_path(game)

    assert_response :success
    assert_match camisa.statement, response.body
    assert_match camisa.enumeration, response.body
    assert_match "Te quedan 5 intentos", response.body
    assert_no_match camisa.answer, response.body
    assert_no_match camisa.explanation, response.body
    assert_no_match camisa.help, response.body
    assert_no_match camisa.type_label, response.body
  end

  test "la partida en juego tiene el cronómetro conectado a la hora de inicio" do
    game = @player.games.create!(cryptic: cryptics(:camisa))
    game.start!
    sign_in_player(@player)

    get game_path(game)

    assert_select "[data-controller='cronometro'][data-cronometro-inicio-value='#{game.started_at.to_i}']" do
      assert_select "[data-cronometro-target='reloj']"
    end
  end

  test "la partida pendiente no tiene cronómetro" do
    game = @player.games.create!(cryptic: cryptics(:camisa))
    sign_in_player(@player)

    get game_path(game)

    assert_select "[data-controller='cronometro']", count: 0
  end

  test "tocar Jugar dos veces no reinicia el reloj" do
    game = @player.games.create!(cryptic: cryptics(:camisa))
    game.start!
    first_start = game.started_at
    sign_in_player(@player)

    travel 5.minutes do
      post start_game_path(game)
    end

    assert_equal first_start, game.reload.started_at
  end

  test "tocar Jugar en una partida terminada avisa y no la cambia" do
    game = start_game
    game.surrender!

    post start_game_path(game)

    assert_redirected_to game_path(game)
    follow_redirect!
    assert_match "La partida ya terminó.", response.body
    assert game.reload.surrendered?
  end

  test "el formulario de respuesta aparece recién al tocar Jugar" do
    game = @player.games.create!(cryptic: cryptics(:camisa))
    sign_in_player(@player)

    get game_path(game)
    assert_select "input[name='answer']", count: 0

    game.start!
    get game_path(game)
    assert_select "form[action='#{guess_game_path(game)}'] input[name='answer'][autocomplete='off']"
  end

  test "con un solo intento por delante el aviso va en singular" do
    game = start_game
    game.update!(attempts_count: 3)

    post guess_game_path(game), params: { answer: "casa" }

    assert_equal "No es correcta. Te queda 1 intento.", flash[:alert]
    follow_redirect!
    assert_select "p", text: "Te queda 1 intento."
  end

  test "una respuesta incorrecta avisa cuántos intentos quedan sin revelar la respuesta" do
    game = start_game

    post guess_game_path(game), params: { answer: "casa" }

    assert_redirected_to game_path(game)
    assert_equal "No es correcta. Te quedan 4 intentos.", flash[:alert]
    assert_no_match "CAMISA", flash[:alert]
    assert_equal 1, game.reload.attempts_count
  end

  test "una respuesta vacía avisa y no suma" do
    game = start_game

    post guess_game_path(game), params: { answer: "" }

    assert_equal "Escribí una respuesta.", flash[:alert]
    assert_equal 0, game.reload.attempts_count
  end

  test "answer mandado como array o hash se trata como vacío, sin error" do
    game = start_game

    post guess_game_path(game), params: { answer: [ "camisa" ] }
    assert_redirected_to game_path(game)
    assert_equal "Escribí una respuesta.", flash[:alert]

    post guess_game_path(game), params: { answer: { trampa: "camisa" } }
    assert_redirected_to game_path(game)
    assert_equal "Escribí una respuesta.", flash[:alert]

    assert game.reload.playing?
    assert_equal 0, game.attempts_count
  end

  test "acertar muestra la partida resuelta con la respuesta y la explicación" do
    camisa = cryptics(:camisa)
    game = start_game

    post guess_game_path(game), params: { answer: "Camisa" }
    follow_redirect!

    assert game.reload.solved?
    assert_match "¡Correcto!", response.body
    assert_match camisa.answer, response.body
    assert_match camisa.explanation, response.body
  end

  test "cinco fallos muestran que se terminaron los intentos y la respuesta" do
    game = start_game

    5.times { post guess_game_path(game), params: { answer: "casa" } }
    follow_redirect!

    assert game.reload.surrendered?
    assert_match "Se terminaron los intentos", response.body
    assert_match "CAMISA", response.body
  end

  test "no se puede responder en la partida de otro jugador" do
    other_game = players(:bloqueado).games.create!(cryptic: cryptics(:camisa))
    other_game.start!
    sign_in_player(@player)

    post guess_game_path(other_game), params: { answer: "camisa" }

    assert_response :not_found
    assert other_game.reload.playing?
  end

  test "responder en una partida terminada avisa y no la cambia" do
    game = start_game
    game.surrender!

    post guess_game_path(game), params: { answer: "camisa" }

    assert_equal "La partida no está en juego.", flash[:alert]
    assert game.reload.surrendered?
  end

  test "pedir pista suma una y vuelve a la partida" do
    game = start_game

    post hint_game_path(game)

    assert_redirected_to game_path(game)
    assert_equal 1, game.reload.hints_used
  end

  test "sin pistas no se ve ninguna" do
    camisa = cryptics(:camisa)
    game = start_game

    get game_path(game)

    assert_select "mark", count: 0
    assert_no_match camisa.type_label, response.body
    assert_no_match camisa.help, response.body
    assert_select "button", text: "Pedir pista 1: tipo (resta puntos)"
  end

  test "con 2 pistas se ven el tipo y la definición, pero no la ayuda" do
    camisa = cryptics(:camisa)
    game = start_game
    2.times { game.hint! }

    get game_path(game)

    assert_match camisa.type_label, response.body
    assert_select "mark.text-bg-warning", text: "una prenda"
    assert_select "mark.text-bg-info", count: 0
    assert_no_match camisa.help, response.body
  end

  test "con 4 pistas se ve la ayuda y ya no está el botón" do
    camisa = cryptics(:camisa)
    game = start_game
    4.times { game.hint! }

    get game_path(game)

    assert_match camisa.help, response.body
    assert_select "form[action='#{hint_game_path(game)}']", count: 0
  end

  test "pedir una quinta pista avisa y no suma" do
    game = start_game
    4.times { game.hint! }

    post hint_game_path(game)

    assert_redirected_to game_path(game)
    assert_equal "Ya usaste todas las pistas.", flash[:alert]
    assert_equal 4, game.reload.hints_used
  end

  test "no se puede pedir pista en la partida de otro jugador" do
    other_game = players(:bloqueado).games.create!(cryptic: cryptics(:camisa))
    other_game.start!
    sign_in_player(@player)

    post hint_game_path(other_game)

    assert_response :not_found
    assert_equal 0, other_game.reload.hints_used
  end

  test "rendirse termina la partida" do
    game = start_game

    post surrender_game_path(game)

    assert_redirected_to game_path(game)
    assert game.reload.surrendered?
  end

  test "la partida rendida revela la respuesta y la explicación con 0 puntos" do
    camisa = cryptics(:camisa)
    game = start_game
    game.surrender!

    get game_path(game)

    assert_response :success
    assert_match "Te rendiste", response.body
    assert_match camisa.answer, response.body
    assert_match camisa.explanation, response.body
    assert_match "0 puntos", response.body
  end

  test "la partida en juego tiene el botón Rendirse con confirmación" do
    game = start_game

    get game_path(game)

    assert_select "form[action='#{surrender_game_path(game)}'][data-turbo-confirm]" do
      assert_select "button", text: "Rendirse"
    end
  end

  test "no se puede rendir en la partida de otro jugador" do
    other_game = players(:bloqueado).games.create!(cryptic: cryptics(:camisa))
    other_game.start!
    sign_in_player(@player)

    post surrender_game_path(other_game)

    assert_response :not_found
    assert other_game.reload.playing?
  end

  test "rendirse antes de tocar Jugar avisa y no la cambia" do
    game = @player.games.create!(cryptic: cryptics(:camisa))
    sign_in_player(@player)

    post surrender_game_path(game)

    assert_redirected_to game_path(game)
    assert_equal "La partida no está en juego.", flash[:alert]
    assert game.reload.pending?
  end

  test "no se puede arrancar la partida de otro jugador" do
    other_game = players(:bloqueado).games.create!(cryptic: cryptics(:camisa))
    sign_in_player(@player)

    post start_game_path(other_game)

    assert_response :not_found
    assert other_game.reload.pending?
  end

  test "con una partida en juego, volver a Jugar la retoma" do
    game = @player.games.create!(cryptic: cryptics(:camisa))
    game.start!
    sign_in_player(@player)

    get new_game_path

    assert_redirected_to game_path(game)
  end

  test "no se puede ver la partida de otro jugador" do
    other_game = players(:bloqueado).games.create!(cryptic: cryptics(:camisa))
    sign_in_player(@player)

    get game_path(other_game)

    assert_response :not_found
  end

  test "acertar muestra los puntos y el botón de compartir" do
    game = start_game

    post guess_game_path(game), params: { answer: "camisa" }
    follow_redirect!

    assert_equal 210, game.reload.points
    assert_match "210 puntos", response.body
    assert_select "a[href^='https://wa.me/']", text: "Compartir por WhatsApp"
  end

  test "el botón de compartir no aparece en juego ni en la partida rendida" do
    game = start_game

    get game_path(game)
    assert_select "a[href^='https://wa.me/']", count: 0

    game.surrender!
    get game_path(game)
    assert_select "a[href^='https://wa.me/']", count: 0
  end

  test "pedir el del día crea una partida ya en juego con el críptico que elige el servidor" do
    sign_in_player(@player)

    assert_difference -> { @player.games.count }, 1 do
      post games_path, params: { daily: 1 }
    end

    game = @player.games.last
    assert game.playing?, "el botón de la página del día ya es el Jugar"
    assert game.started_at.present?
    assert game.daily?
    assert_equal DailyCryptic.for(Date.current), game.cryptic
    assert_redirected_to game_path(game)
  end

  test "pedir el del día cuando ya lo jugó lleva a esa partida sin crear otra" do
    game = @player.games.create!(cryptic: cryptics(:mate), daily: true)
    game.start!
    game.surrender!
    sign_in_player(@player)

    assert_no_difference -> { Game.count } do
      post games_path, params: { daily: 1 }
    end

    assert_redirected_to game_path(game)
  end

  test "pedir el del día sin reservados vuelve a la página del día" do
    cryptics(:mate).update!(daily_candidate: false)
    sign_in_player(@player)

    assert_no_difference -> { Game.count } do
      post games_path, params: { daily: 1 }
    end

    assert_redirected_to daily_path
  end

  test "pedir el del día con otra partida abierta la retoma" do
    game = @player.games.create!(cryptic: cryptics(:camisa))
    sign_in_player(@player)

    assert_no_difference -> { Game.count } do
      post games_path, params: { daily: 1 }
    end

    assert_redirected_to game_path(game)
  end

  test "el del día empezado a las 23:59 y resuelto pasada la medianoche vale el doble" do
    sign_in_player(@player)

    travel_to Time.zone.local(2026, 12, 3, 23, 59, 30) do
      post games_path, params: { daily: 1 }
      game = @player.games.last
      travel 40.seconds
      post guess_game_path(game), params: { answer: "mate" }

      game.reload
      assert_equal Date.new(2026, 12, 4), game.finished_at.to_date
      assert game.daily?
      assert_equal 210, game.points
    end
  end

  test "la partida del día muestra que vale el doble" do
    game = @player.games.create!(cryptic: cryptics(:mate), daily: true)
    sign_in_player(@player)

    get game_path(game)
    assert_match "Críptico del día · vale el doble", response.body

    game.start!
    get game_path(game)
    assert_match "Críptico del día · vale el doble", response.body
  end

  test "elegir dificultad tiene el link al Críptico del día" do
    sign_in_player(@player)

    get new_game_path

    assert_select "a[href='#{daily_path}']"
  end

  test "el aviso de un intento fallido aparece una sola vez, dentro del frame de la partida" do
    game = start_game

    post guess_game_path(game), params: { answer: "casa" }
    follow_redirect!

    assert_select "turbo-frame##{dom_id(game)} .alert", text: /Te quedan 4 intentos/
    assert_select ".alert", count: 1
  end

  test "Jugar otro sale del frame de la partida" do
    game = start_game
    game.surrender!

    get game_path(game)

    assert_select "turbo-frame##{dom_id(game)} a[href='#{new_game_path}'][data-turbo-frame='_top']", text: "Jugar otro"
  end
end
