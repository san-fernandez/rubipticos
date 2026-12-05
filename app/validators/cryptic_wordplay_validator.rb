# frozen_string_literal: true

# Valida que el juego de palabras de un críptico sea correcto, según su tipo.
# Solo algunos tipos se pueden verificar automáticamente; los demás pasan.
class CrypticWordplayValidator < ActiveModel::Validator
  RULES = {
    "doble_definicion" => :check_double_definition,
    "oculta" => :check_hidden,
    "anagrama" => :check_anagram,
    "iniciales" => :check_initials,
    "finales" => :check_finals
  }.freeze

  # Palabras de unión que pueden no aportar letras en iniciales y finales.
  # Ejemplo: en «álbum, casa y amor» las finales son M-A-R, sin la «y».
  # Se acepta la respuesta con o sin ellas, porque a veces sí aportan
  # (iniciales de «y otros» = YO).
  CONNECTORS = %w[Y E O U NI].freeze

  def validate(record)
    rule = RULES[record.cryptic_type]
    send(rule, record) if rule
  end

  private

  # Dos definiciones y nada más: no hay indicador.
  def check_double_definition(record)
    unless Array(record.definitions).size == 2
      record.errors.add(:definitions, "tienen que ser exactamente 2 en una doble definición")
    end
    return if Array(record.indicators).empty?

    record.errors.add(:indicators, "tienen que estar vacíos en una doble definición")
  end

  # La respuesta está escrita de corrido dentro del material.
  def check_hidden(record)
    return if material_text(record).include?(answer(record))

    record.errors.add(:material, "no esconde la respuesta")
  end

  # El material tiene exactamente las mismas letras que la respuesta.
  def check_anagram(record)
    return if material_text(record).chars.sort == answer(record).chars.sort

    record.errors.add(:material, "no tiene las mismas letras que la respuesta")
  end

  def check_initials(record)
    return if letters_match?(record) { |word| word[0] }

    record.errors.add(:material, "no forma la respuesta con sus primeras letras")
  end

  def check_finals(record)
    return if letters_match?(record) { |word| word[-1] }

    record.errors.add(:material, "no forma la respuesta con sus últimas letras")
  end

  # Prueba con todas las palabras y sin los conectores.
  def letters_match?(record, &letter)
    words = material_words(record)
    [ words, words.reject { |word| CONNECTORS.include?(word) } ].any? do |candidate|
      candidate.map(&letter).join == answer(record)
    end
  end

  def answer(record) = TextNormalizer.call(record.answer)

  def material_text(record) = TextNormalizer.call(Array(record.material).join)

  def material_words(record)
    Array(record.material).join(" ").split
                          .map { |word| TextNormalizer.call(word) }
                          .reject(&:empty?)
  end
end
