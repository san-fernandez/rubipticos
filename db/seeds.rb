# frozen_string_literal: true

# Carga inicial: bin/rails db:setup (o db:seed) deja el sistema listo.
# Es idempotente: se puede correr varias veces sin duplicar nada.
# Orden: usuarios y configuración → puntajes → sincronización del catálogo.

# --- Usuarios del backend y configuración general ---
# Credenciales de prueba (documentadas en el README). No hay registro público.
admin = User.find_or_create_by!(email_address: "admin@rubipticos.test") do |user|
  user.password = "rubipticos2026"
  user.role = "admin"
end

User.find_or_create_by!(email_address: "editor@rubipticos.test") do |user|
  user.password = "editor2026"
  user.role = "score_editor"
end

Setting.current

puts "Admin de prueba: #{admin.email_address} / rubipticos2026"

# --- Puntajes ---
# Valores iniciales del enunciado: 100 puntos para cada tipo y multiplicadores 1, 2 y 3.
# find_or_create_by! solo crea la fila si no existe: no pisa lo que haya cambiado el admin.
Cryptic::TYPES.each do |cryptic_type|
  TypeScore.find_or_create_by!(cryptic_type: cryptic_type) do |type_score|
    type_score.points = TypeScore::DEFAULT_POINTS
  end
end

DifficultySetting::DEFAULTS.each do |difficulty, values|
  DifficultySetting.find_or_create_by!(difficulty: difficulty) do |setting|
    setting.multiplier = values[:multiplier]
    setting.reference_seconds = values[:reference_seconds]
  end
end

# --- Catálogo de crípticos ---
# Se carga con el mismo sincronizador que usa el admin, por HTTP (necesita internet,
# o que la URL de la configuración apunte a un servidor local).
log = CrypticSynchronizer.call(user: admin, url: Setting.current.source_url)
puts "Catálogo: #{log.summary}"
abort("No se pudo cargar el catálogo de crípticos.") if log.failed?

unless Cryptic.active.daily_candidates.exists?
  { "facil" => 2, "medio" => 3, "avanzado" => 2 }.each do |difficulty, count|
    Cryptic.active.where(difficulty:).order(:source_id).limit(count).update_all(daily_candidate: true)
  end
end
puts "Reservados para el Críptico del día: #{Cryptic.active.daily_candidates.count}"
