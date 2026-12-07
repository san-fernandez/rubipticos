# frozen_string_literal: true

# Normaliza un texto para comparar respuestas: sin tildes, sin mayúsculas,
# sin espacios ni signos. La Ñ se conserva y se distingue de la N.
#
#   TextNormalizer.call("  Jamón ") # => "JAMON"
#   TextNormalizer.call("año")      # => "AÑO"
#
# Primero se pasa a NFC: así una ñ escrita como «n + tilde combinable» (algunos
# teclados y el copiar y pegar la generan) queda como una sola letra Ñ.
# No se usa unicode_normalize(:nfd) para sacar las tildes porque también le
# sacaría la tilde a la ñ (la convertiría en N).
class TextNormalizer
  ACCENTS = {
    "Á" => "A", "À" => "A", "Â" => "A", "Ä" => "A",
    "É" => "E", "È" => "E", "Ê" => "E", "Ë" => "E",
    "Í" => "I", "Ì" => "I", "Î" => "I", "Ï" => "I",
    "Ó" => "O", "Ò" => "O", "Ô" => "O", "Ö" => "O",
    "Ú" => "U", "Ù" => "U", "Û" => "U", "Ü" => "U",
    "Ç" => "C"
  }.freeze
  ACCENTED = Regexp.union(ACCENTS.keys).freeze

  def self.call(text)
    text.to_s.unicode_normalize(:nfc).upcase.gsub(ACCENTED, ACCENTS).gsub(/[^A-ZÑ]/, "")
  end
end
