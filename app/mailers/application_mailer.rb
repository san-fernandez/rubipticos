# frozen_string_literal: true

class ApplicationMailer < ActionMailer::Base
  default from: ENV.fetch("MAILER_FROM", "Rubípticos <no-responder@rubipticos.test>")
  layout "mailer"
end
