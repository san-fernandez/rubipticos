# frozen_string_literal: true

require "test_helper"

class GamesHelperTest < ActionView::TestCase
  test "format_seconds usa el mismo formato que el cronómetro" do
    assert_equal "0:00", format_seconds(0)
    assert_equal "0:07", format_seconds(7)
    assert_equal "4:07", format_seconds(247)
    assert_equal "59:59", format_seconds(3599)
    assert_equal "1:04:07", format_seconds(3847)
  end
end
