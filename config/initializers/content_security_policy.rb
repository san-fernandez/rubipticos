# frozen_string_literal: true

# Política de seguridad de contenido (CSP): una segunda barrera contra XSS
# además del escape de las vistas. Solo se ejecutan los scripts propios y
# los inline que llevan el nonce de cada pedido (el importmap y el script
# del tema en el layout).
#
# Los estilos permiten 'unsafe-inline' porque Bootstrap (offcanvas, collapse)
# y Turbo (barra de progreso) ponen estilos en línea desde JavaScript.
Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src :self
    policy.font_src    :self, :data
    policy.img_src     :self, :data
    policy.object_src  :none
    policy.script_src  :self
    policy.style_src   :self, :unsafe_inline
    policy.connect_src :self
    policy.base_uri    :self
    policy.form_action :self
    policy.frame_ancestors :none
  end

  config.content_security_policy_nonce_generator = ->(_request) { SecureRandom.base64(16) }
  config.content_security_policy_nonce_directives = %w[script-src]
end
