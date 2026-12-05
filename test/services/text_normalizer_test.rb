# frozen_string_literal: true

require "test_helper"

class TextNormalizerTest < ActiveSupport::TestCase
  test "saca tildes, mayúsculas y espacios" do
    [ "jamon", "Jamón", " JAMÓN " ].each do |text|
      assert_equal "JAMON", TextNormalizer.call(text)
    end
  end

  test "saca signos de puntuación y espacios intermedios" do
    assert_equal "GIRASOL", TextNormalizer.call("¡Gira sol!")
  end

  test "la diéresis cuenta como u" do
    assert_equal "PINGUINO", TextNormalizer.call("pingüino")
  end

  test "la Ñ se conserva y es distinta de la N" do
    assert_equal "AÑO", TextNormalizer.call("año")
    assert_not_equal TextNormalizer.call("año"), TextNormalizer.call("ano")
  end

  test "nil da un texto vacío" do
    assert_equal "", TextNormalizer.call(nil)
  end

  test "una ñ escrita como n más tilde combinable sigue siendo Ñ" do
    assert_equal "AÑO", TextNormalizer.call("an\u0303o")
  end

  test "otras vocales acentuadas también pierden el acento" do
    assert_equal "ALAFRANCAISE", TextNormalizer.call("à la française")
  end
end
