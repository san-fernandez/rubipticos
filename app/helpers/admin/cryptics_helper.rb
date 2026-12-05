# frozen_string_literal: true

# Presentación de las estadísticas de un críptico en el admin.
# Sin datos (nadie lo jugó o nadie lo resolvió) se muestra una raya.
module Admin::CrypticsHelper
  NO_DATA = "—"

  def stat_percent(value) = value.nil? ? NO_DATA : "#{value} %"

  def stat_duration(seconds) = seconds.nil? ? NO_DATA : DisplayFormat.duration(seconds)
end
