# frozen_string_literal: true

require "test_helper"

class CrypticSynchronizerTest < ActiveSupport::TestCase
  URL = "https://catalogo.test/v1/cryptics.json"

  setup do
    @admin = users(:admin)
    Cryptic.delete_all
  end

  def catalog_file(name) = file_fixture("#{name}.json").read

  def stub_catalog(body, status: 200)
    stub_request(:get, URL).to_return(status:, body:, headers: { "Content-Type" => "application/json" })
  end

  def item(id, **overrides)
    { "id" => id, "enunciado" => "Amor loco da una fruta del bosque", "enumeracion" => "(4)",
      "respuesta" => "MORA", "definiciones" => [ "una fruta del bosque" ], "indicadores" => [ "loco" ],
      "material" => [ "Amor" ], "tipo" => "anagrama", "dificultad" => "facil", "ayuda" => "Revolvé AMOR.",
      "explicacion" => "Anagrama de AMOR.", "autor" => "Cátedra" }.merge(overrides)
  end

  def sync = CrypticSynchronizer.call(user: @admin, url: URL)

  test "carga los 34 crípticos del catálogo real de la cátedra" do
    stub_catalog(catalog_file("cryptics"))

    log = sync

    assert log.ok?, log.summary
    assert_equal 34, log.created_count
    assert_equal 0, log.rejected_count
    assert_equal 34, Cryptic.active.count
    assert_equal @admin, log.user
    assert_equal "2026-10-26.1", Setting.current.last_synced_version
    assert_equal URL, Setting.current.last_synced_url
    assert_equal [ "catalogo.test" ], Cryptic.origins
  end

  test "con la misma versión informa sin cambios" do
    stub_catalog(catalog_file("cryptics"))
    sync

    log = sync

    assert log.unchanged?
    assert_equal 34, Cryptic.count
    assert_match "Sin cambios", log.summary
  end

  test "con la misma versión pero otra URL vuelve a sincronizar y cambia el origen" do
    stub_catalog({ version: "v1", cripticos: [ item("cr-1") ] }.to_json)
    sync
    fork_url = "http://localhost:8000/cryptics.json"
    stub_request(:get, fork_url).to_return(body: { version: "v1", cripticos: [ item("cr-1"), item("cr-2") ] }.to_json)

    log = CrypticSynchronizer.call(user: @admin, url: fork_url)

    assert log.ok?, log.summary
    assert_equal [ 1, 0 ], [ log.created_count, log.updated_count ], "cambiar solo el origen no cuenta como actualizado"
    assert_equal 2, Cryptic.count
    assert_equal [ "localhost:8000" ], Cryptic.origins
    assert_equal fork_url, Setting.current.last_synced_url
  end

  test "con una versión nueva actualiza solo los que cambiaron, sin duplicar" do
    stub_catalog({ version: "v1", cripticos: [ item("cr-1"), item("cr-2") ] }.to_json)
    sync
    stub_catalog({ version: "v2", cripticos: [ item("cr-1"), item("cr-2", "ayuda" => "Otra ayuda") ] }.to_json)

    log = sync

    assert_equal [ 0, 1 ], [ log.created_count, log.updated_count ]
    assert_equal 2, Cryptic.count
    assert_equal "Otra ayuda", Cryptic.find_by(source_id: "cr-2").help
  end

  test "desactiva los que ya no vienen en la fuente, sin borrarlos" do
    stub_catalog({ version: "v1", cripticos: [ item("cr-1"), item("cr-2") ] }.to_json)
    sync
    stub_catalog({ version: "v2", cripticos: [ item("cr-1") ] }.to_json)

    log = sync

    assert_equal 1, log.deactivated_count
    assert_not Cryptic.find_by(source_id: "cr-2").active?
  end

  test "reactiva un críptico que vuelve a aparecer en la fuente" do
    stub_catalog({ version: "v1", cripticos: [ item("cr-1"), item("cr-2") ] }.to_json)
    sync
    stub_catalog({ version: "v2", cripticos: [ item("cr-1") ] }.to_json)
    sync
    stub_catalog({ version: "v3", cripticos: [ item("cr-1"), item("cr-2") ] }.to_json)

    log = sync

    cryptic = Cryptic.find_by(source_id: "cr-2")
    assert cryptic.active?
    assert_not cryptic.missing_from_source?
    assert_equal 0, log.updated_count
  end

  test "un críptico que el admin desactivó a mano sigue inactivo aunque venga en la fuente" do
    stub_catalog({ version: "v1", cripticos: [ item("cr-1") ] }.to_json)
    sync
    Cryptic.find_by(source_id: "cr-1").update!(active: false)
    stub_catalog({ version: "v2", cripticos: [ item("cr-1", "ayuda" => "Otra ayuda") ] }.to_json)

    log = sync

    cryptic = Cryptic.find_by(source_id: "cr-1")
    assert_not cryptic.active?
    assert_equal "Otra ayuda", cryptic.help
    assert_equal [ 1, 0 ], [ log.updated_count, log.deactivated_count ]
  end

  test "un críptico que el admin desactivó a mano sigue inactivo si falta en la fuente y después vuelve" do
    stub_catalog({ version: "v1", cripticos: [ item("cr-1"), item("cr-2") ] }.to_json)
    sync
    Cryptic.find_by(source_id: "cr-2").update!(active: false)
    stub_catalog({ version: "v2", cripticos: [ item("cr-1") ] }.to_json)
    missing_log = sync
    stub_catalog({ version: "v3", cripticos: [ item("cr-1"), item("cr-2") ] }.to_json)

    sync

    assert_equal 0, missing_log.deactivated_count
    assert_not Cryptic.find_by(source_id: "cr-2").active?
  end

  test "un críptico con una lista en null o con un texto suelto se rechaza y los demás se procesan" do
    stub_catalog({ version: "v1", cripticos: [ item("cr-1", "definiciones" => nil),
                                               item("cr-2", "material" => "Amor"),
                                               item("cr-3") ] }.to_json)

    log = sync

    assert log.ok?, log.summary
    assert_equal 1, log.created_count
    assert_equal %w[cr-1 cr-2], log.rejections.map { |rejection| rejection["id"] }
  end

  test "ids numéricos y de texto iguales cuentan como repetidos" do
    stub_catalog({ version: "v1", cripticos: [ item(5), item("5") ] }.to_json)

    log = sync

    assert_equal 1, log.created_count
    assert_equal "el id está repetido en la fuente", log.rejections.sole["motivo"]
  end

  test "una versión numérica también da sin cambios la segunda vez" do
    stub_catalog({ version: 7, cripticos: [ item("cr-1") ] }.to_json)
    sync

    assert sync.unchanged?
  end

  test "un catálogo sin crípticos se rechaza y no desactiva nada" do
    stub_catalog({ version: "v1", cripticos: [ item("cr-1") ] }.to_json)
    sync
    stub_catalog({ version: "v2", cripticos: [] }.to_json)

    log = sync

    assert log.failed?
    assert Cryptic.find_by(source_id: "cr-1").active?
  end

  test "sigue una redirección de http a https" do
    http_url = URL.sub("https", "http")
    stub_request(:get, http_url).to_return(status: 301, headers: { "Location" => URL })
    stub_catalog({ version: "v1", cripticos: [ item("cr-1") ] }.to_json)

    log = CrypticSynchronizer.call(user: @admin, url: http_url)

    assert log.ok?, log.summary
    assert_equal 1, log.created_count
  end

  test "no sigue redirecciones para siempre" do
    stub_request(:get, URL).to_return(status: 302, headers: { "Location" => URL })

    assert_match "redirige demasiadas veces", sync.error_message
  end

  test "no pisa la reserva para el Críptico del día, que no viene en la API" do
    stub_catalog({ version: "v1", cripticos: [ item("cr-1") ] }.to_json)
    sync
    Cryptic.find_by(source_id: "cr-1").update!(daily_candidate: true)
    stub_catalog({ version: "v2", cripticos: [ item("cr-1", "ayuda" => "Otra ayuda") ] }.to_json)

    log = sync

    assert_equal 1, log.updated_count
    cryptic = Cryptic.find_by(source_id: "cr-1")
    assert_equal "Otra ayuda", cryptic.help
    assert cryptic.daily_candidate?
  end

  test "un críptico nuevo de la fuente no queda reservado para el día" do
    stub_catalog({ version: "v1", cripticos: [ item("cr-1") ] }.to_json)

    sync

    assert_not Cryptic.find_by(source_id: "cr-1").daily_candidate?
  end

  test "el catálogo con errores informa cada rechazado con id y motivo, y procesa los demás" do
    stub_catalog(catalog_file("cryptics_with_errors"))

    log = sync

    assert log.ok?
    assert_equal 1, log.created_count
    assert_equal 6, log.rejected_count
    assert_equal %w[cr-102 cr-103 cr-104 cr-105 cr-101 cr-107], log.rejections.map { |rejection| rejection["id"] }
    assert_equal "el id está repetido en la fuente", log.rejections.find { |rejection| rejection["id"] == "cr-101" }["motivo"]
    assert_match "Enunciado no contiene «una planta»", log.rejections.last["motivo"]
  end

  test "un críptico existente que viene inválido conserva su versión anterior y sigue activo" do
    stub_catalog({ version: "v1", cripticos: [ item("cr-1") ] }.to_json)
    sync
    stub_catalog({ version: "v2", cripticos: [ item("cr-1", "respuesta" => "") ] }.to_json)

    log = sync

    assert_equal 1, log.rejected_count
    assert_equal 0, log.deactivated_count
    cryptic = Cryptic.find_by(source_id: "cr-1")
    assert_equal "MORA", cryptic.answer
    assert cryptic.active?
  end

  test "si se cae la red no toca la base e informa el error" do
    stub_request(:get, URL).to_timeout

    assert_no_difference -> { Cryptic.count } do
      log = sync
      assert log.failed?
      assert_match "no respondió en 10 segundos", log.error_message
    end
    assert_nil Setting.current.last_synced_version
  end

  # Setting#update! falla si la fila quedó inválida (acá, un texto de bienvenida
  # demasiado largo guardado sin validar). Es un error que no es de la fuente.
  test "si falla al guardar deshace todo, registra la falla y no informa conteos" do
    stub_catalog({ version: "v1", cripticos: [ item("cr-1") ] }.to_json)
    sync
    Setting.current.update_column(:welcome_text, "x" * (Setting::WELCOME_TEXT_MAX_LENGTH + 1))
    stub_catalog({ version: "v2", cripticos: [ item("cr-1", "ayuda" => "Otra ayuda"), item("cr-2"), item("cr-3", "respuesta" => "") ] }.to_json)

    log = assert_difference -> { SyncLog.count }, 1 do
      sync
    end

    assert log.failed?
    assert_equal CrypticSynchronizer::UNEXPECTED_ERROR_MESSAGE, log.error_message
    assert_equal [ 0, 0, 0, 0 ], [ log.created_count, log.updated_count, log.deactivated_count, log.rejected_count ]
    assert_empty log.rejections
    assert_equal [ "cr-1" ], Cryptic.pluck(:source_id), "el rollback no deja el críptico nuevo"
    assert_equal "Revolvé AMOR.", Cryptic.find_by(source_id: "cr-1").help, "el rollback deshace la actualización"
    assert_equal "v1", Setting.current.last_synced_version
  end

  test "si la respuesta no es un JSON válido no toca la base" do
    stub_catalog("<html>no es json</html>")

    log = sync

    assert log.failed?
    assert_match "no es un JSON válido", log.error_message
    assert_equal 0, Cryptic.count
  end

  test "si la fuente responde con error HTTP lo informa" do
    stub_catalog("", status: 404)

    assert_match "404", sync.error_message
  end

  test "si al JSON le falta la versión o la lista lo informa" do
    stub_catalog({ cripticos: [] }.to_json)
    assert_match "versión", sync.error_message

    stub_catalog({ version: "v1" }.to_json)
    assert_match "lista de crípticos", sync.error_message
  end

  test "una URL inválida se informa sin hacer el pedido" do
    log = CrypticSynchronizer.call(user: @admin, url: "cryptics.json")

    assert log.failed?
    assert_match "URL de la fuente no es válida", log.error_message
  end

  test "usa un timeout de 10 segundos" do
    assert_equal 10, CrypticSynchronizer::TIMEOUT
  end

  test "si el servidor no existe lo informa en castellano" do
    stub_request(:get, URL).to_raise(SocketError.new("getaddrinfo: Name or service not known"))

    assert_equal "No se encontró el servidor de la fuente.", sync.error_message
  end
end
