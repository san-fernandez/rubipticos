# frozen_string_literal: true

module PlayersHelper
  # Aviso antes de "Empezar como otro jugador" (en el menú y en la edición del nombre).
  FORGET_PLAYER_CONFIRM = "Vas a perder el acceso a tu jugador actual y no se puede recuperar. ¿Seguro?"

  def forget_player_confirm = FORGET_PLAYER_CONFIRM
end
