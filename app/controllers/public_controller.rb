# frozen_string_literal: true

class PublicController < ApplicationController
  allow_unauthenticated_access
  include CurrentPlayer
end
