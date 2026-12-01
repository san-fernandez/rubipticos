# frozen_string_literal: true

module ShareHelper
  # Link de WhatsApp con el texto de la partida. wa.me abre WhatsApp con el
  # mensaje ya escrito; url_encode convierte espacios, tildes y saltos de
  # línea al formato que acepta una URL.
  def whatsapp_share_url(game)
    text = ShareText.call(game: game, url: root_url)
    "https://wa.me/?text=#{ERB::Util.url_encode(text)}"
  end
end
