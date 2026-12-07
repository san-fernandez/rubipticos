# frozen_string_literal: true

require "test_helper"

class PlayerTest < ActiveSupport::TestCase
  test "genera un token al crearse" do
    player = Player.create!(name: "Nueva")

    assert player.token.present?
  end

  test "saca los espacios del principio y del final del nombre" do
    assert_equal "Ana Laura", Player.new(name: "  Ana Laura ").name
  end

  test "el nombre tiene entre 3 y 20 caracteres" do
    assert_not Player.new(name: "Al").valid?
    assert Player.new(name: "Ale").valid?
    assert Player.new(name: "a" * 20).valid?
    assert_not Player.new(name: "a" * 21).valid?
  end

  test "el nombre es único sin distinguir mayúsculas" do
    player = Player.new(name: "PEDRITO")

    assert_not player.valid?
    assert player.name_taken?
  end

  test "la base también rechaza un nombre repetido con otras mayúsculas" do
    assert_raises(ActiveRecord::RecordNotUnique) do
      Player.new(name: "pedrito").save!(validate: false)
    end
  end

  test "no puede contener un término bloqueado" do
    player = Player.new(name: "ElTonto")

    assert_not player.valid?
    assert_not player.name_taken?
    assert_includes player.errors[:name], "no está permitido"
  end

  test "sugiere la primera variante libre del nombre" do
    assert_equal "pedrito_2", Player.suggest_name("pedrito")

    Player.create!(name: "Pedrito_2")
    assert_equal "Pedrito_3", Player.suggest_name("Pedrito")
  end

  test "la sugerencia no supera los 20 caracteres" do
    Player.create!(name: "a" * 20)

    assert_operator Player.suggest_name("a" * 20).length, :<=, Player::NAME_LENGTH.max
  end

  test "cambiar el nombre lo desbloquea, pero no si el nombre nuevo es inválido" do
    player = players(:bloqueado)

    assert_not player.rename("ElTonto")
    assert player.reload.blocked?

    assert player.rename("Bueno")
    assert_not player.reload.blocked?
  end

  test "un bloqueado que manda el mismo nombre sigue bloqueado" do
    player = players(:bloqueado)

    [ "Bloqueadito", " BLOQUEADITO " ].each do |same_name|
      assert_not player.rename(same_name)
      assert_includes player.errors[:name], "está bloqueado: elegí uno distinto"
      assert player.reload.blocked?
    end
  end

  test "un jugador no bloqueado puede mandar el mismo nombre" do
    player = players(:pedrito)

    assert player.rename("Pedrito")
    assert_not player.reload.blocked?
  end

  test "visible excluye a los jugadores bloqueados" do
    assert_includes Player.visible, players(:pedrito)
    assert_not_includes Player.visible, players(:bloqueado)
  end

  test "name_like encuentra nombres con guion bajo" do
    player = Player.create!(name: "Pedrito_2")

    assert_equal [ player ], Player.name_like("o_2").to_a
  end

  test "name_like toma el guion bajo literal, no como comodín" do
    Player.create!(name: "Pedritox2")

    assert_empty Player.name_like("o_2")
  end

  test "la unicidad sin mayúsculas también vale con tildes y Ñ" do
    Player.create!(name: "Ñandú")

    player = Player.new(name: "ñANDÚ")
    assert_not player.valid?
    assert player.name_taken?
    assert Player.name_taken?("ñandú")
    assert_raises(ActiveRecord::RecordNotUnique) { player.save!(validate: false) }
  end

  test "saca espacios Unicode de los bordes y caracteres invisibles" do
    assert_equal "Pedro", Player.new(name: "\u00A0Pedro\u3000").name
    assert_equal "Pedro", Player.new(name: "Pe\u200Bdro").name
    assert Player.new(name: "Pedr\u200Bito").tap(&:valid?).name_taken?
  end

  test "un término bloqueado no se esquiva con caracteres invisibles" do
    assert_not Player.new(name: "To\u200Bnto").valid?
  end

  test "la sugerencia saltea los nombres bloqueados" do
    BlockedName.create!(term: "pedrito_2")

    assert_equal "Pedrito_3", Player.suggest_name("Pedrito")
  end

  test "no sugiere variantes de un nombre bloqueado" do
    assert_nil Player.suggest_name("Tonto")
  end

  test "un nombre vacío muestra un solo error" do
    player = Player.new(name: "   ")

    assert_not player.valid?
    assert_equal 1, player.errors[:name].size
  end

  test "name_like encuentra nombres con tildes sin distinguir mayúsculas" do
    player = Player.create!(name: "Ébano")

    assert_equal [ player ], Player.name_like("éba").to_a
  end

  test "name_like ignora los espacios en los bordes" do
    player = Player.create!(name: "Marcelina")

    assert_equal [ player ], Player.name_like("  celin ").to_a
  end
end
