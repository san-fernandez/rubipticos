# frozen_string_literal: true

# Jugador del sitio público. No tiene cuenta: se identifica con un token
# aleatorio que se guarda en una cookie firmada (ver concern CurrentPlayer).
# El nombre se puede cambiar; partidas, racha y puntos pertenecen al jugador.
class Player < ApplicationRecord
  NAME_LENGTH = (3..20)
  SUGGESTION_ATTEMPTS = 1000

  has_secure_token :token

  # Racha efectiva e insignia (Persona 3): app/models/concerns/player_scoring.rb
  include PlayerScoring
  # Partidas del jugador (P2). Los jugadores nunca se borran, así que no hace
  # falta dependent:.
  has_many :games

  # Saca los caracteres invisibles (espacio de ancho cero y otros de formato),
  # pasa cualquier espacio Unicode (el duro, el ideográfico) a un espacio común
  # y recorta los bordes. Sin esto se podían clonar nombres o esquivar los
  # términos bloqueados con caracteres que no se ven.
  normalizes :name, with: lambda { |name|
    name.unicode_normalize(:nfc).gsub(/\p{Cf}/, "").gsub(/[[:space:]]+/, " ").strip
  }

  # Clave para comparar nombres sin distinguir mayúsculas. Se calcula en Ruby
  # porque el lower() de SQLite no entiende tildes ni Ñ. Tiene índice único.
  def self.name_key_for(name) = name.to_s.unicode_normalize(:nfkc).downcase

  # name_key se actualiza junto con el nombre (también si se guarda sin validar).
  def name=(value)
    super
    self.name_key = Player.name_key_for(name)
  end

  validates :name, presence: true, length: { in: NAME_LENGTH, allow_blank: true }
  validate :name_unique
  validate :name_not_blocked

  # Los bloqueados no aparecen en la tabla de posiciones (lo usa P3).
  scope :visible, -> { where(blocked: false) }

  # Búsqueda del admin por parte del nombre, sin distinguir mayúsculas.
  # SQLite no toma la barra como escape salvo que se lo indique con ESCAPE:
  # sin eso, el "\_" que genera sanitize_sql_like no encuentra "Pedrito_2".
  scope :name_like, lambda { |text|
    next all if text.blank?

    where("name_key LIKE ? ESCAPE '\\'", "%#{sanitize_sql_like(name_key_for(text))}%")
  }

  # Primera variante libre y permitida del nombre: "Pedrito" → "Pedrito_2", "Pedrito_3"...
  # Recorre los números con un enumerador lazy: genera candidatos de a uno y
  # se detiene en el primero que no está tomado ni bloqueado.
  def self.suggest_name(base)
    base = base.to_s.strip
    return if BlockedName.matches?(base)

    (2..SUGGESTION_ATTEMPTS).lazy
                            .map { |n| "#{base.first(NAME_LENGTH.max - n.to_s.size - 1)}_#{n}" }
                            .find { |candidate| !name_taken?(candidate) && !BlockedName.matches?(candidate) }
  end

  def self.name_taken?(name)
    exists?(name_key: name_key_for(name))
  end

  # Cambio de nombre hecho por el propio jugador. El bloqueo es por el nombre:
  # solo se desbloquea si elige uno DISTINTO (que además pasa las validaciones,
  # incluidos los términos bloqueados). Mandar el mismo nombre, aunque sea con
  # otras mayúsculas, no lo libera.
  def rename(new_name)
    if blocked? && same_name?(new_name)
      errors.add(:name, :still_blocked)
      return false
    end

    update(name: new_name, blocked: false)
  end

  # Bloqueo o desbloqueo hecho por el admin. Con add_term, además agrega el
  # nombre como término bloqueado, así nadie más puede usarlo: las dos cosas
  # en una transacción (o se hacen ambas o ninguna).
  # update_attribute saltea las validaciones a propósito: se bloquea justamente
  # porque el nombre no es aceptable, y eso no debe impedir guardar el bloqueo.
  def update_block!(blocked:, add_term: false)
    transaction do
      update_attribute(:blocked, blocked)
      BlockedName.find_or_create_by!(term: name) if blocked? && add_term
    end
  end

  # true si el único problema del nombre es que otro jugador ya lo usa:
  # en ese caso tiene sentido sugerir una variante.
  def name_taken?
    errors.of_kind?(:name, :taken)
  end

  private

  # Compara con el nombre guardado, como lo hace la unicidad:
  # sin espacios en los bordes y sin distinguir mayúsculas.
  def same_name?(other)
    Player.name_key_for(Player.normalize_value_for(:name, other.to_s)) == Player.name_key_for(name_in_database)
  end

  # La unicidad también está en la base: índice único sobre name_key.
  def name_unique
    return if name.blank?
    return unless Player.where(name_key:).where.not(id:).exists?

    errors.add(:name, :taken)
  end

  def name_not_blocked
    errors.add(:name, :blocked) if BlockedName.matches?(name)
  end
end
