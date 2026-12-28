require_relative '../test_helper'

module Mtg
  class DeckTest < ActiveSupport::TestCase
    test "the most played colors are the ones in the most decks" do
      assert_equal "U", most_played("WU", "UR", "UG")
      assert_equal "WU", most_played("UW", "WUR", nil) # tied, and in the usual order
      assert_equal "WUBRG", most_played("WUBRG")
      assert_equal "R", most_played("R", "BR", "G Big Red Rush") # only what's before the first space
    end

    test "there are none without any colors" do
      assert_nil most_played
      assert_nil most_played(nil, "")
    end

    private

    def most_played(*colors)
      Deck.most_played_colors(colors.map { |deck| Deck.new(colors: deck) })
    end
  end
end
