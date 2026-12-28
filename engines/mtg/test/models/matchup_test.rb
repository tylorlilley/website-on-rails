require_relative '../test_helper'

module Mtg
  class MatchupTest < ActiveSupport::TestCase
    include TestHelper

    test "counts each match against another player, with the most played first" do
      draft("1.0.2", [[[["Pat Smith", 1, 2, 0, "Loss"], ["Sam Jones", 2, 1, 0, "Win"]]], [[["Pat Smith", 2, 0, 0, "Bye"]]]])
      draft("1.0.1", [[[["Ann Lee", 0, 2, 0, "Loss"], ["Pat Smith", 2, 0, 0, "Win"]]], [[["Sam Jones", 0, 2, 0, "Loss"], ["Pat Smith", 2, 0, 0, "Win"]]]])
      draft("1.0.3", [[[["Pat Smith", 1, 1, 1, "Draw"], ["Sam Jones", 1, 1, 1, "Draw"]]]])
      sam, ann = matchups("Pat Smith")
      assert_equal ["Sam Jones", "1-1-1", 44.4, 54.2], numbers_of(sam)
      assert_equal [["1.0.1", "2-0"], ["1.0.2", "1-2"], ["1.0.3", "1-1-1"]], sam.matches.map { |match| [match.event.number, match.score] }
      assert_equal ["Ann Lee", "1-0-0", 100.0, 100.0], numbers_of(ann)
      assert_equal ["1.0.3", "1.0.1"], [sam, ann].map { |matchup| matchup.last_match.event.number }
      assert_equal [["Ann Lee", "1-0-0"], ["Sam Jones", "1-0-0"]], records("Pat Smith", Event.where(game: 1))
      assert_equal ["Pat Smith", "1-1-1", 44.4, 41.7], numbers_of(matchups("Sam Jones").first)
    end

    test "leaves out multiplayer matches" do
      draft("1.0.1", [[["Pat Smith", "Sam Jones", "Ann Lee"].map { |name| [name, 0, 0, 1, "Draw"] }]], multiplayer: true)
      assert_empty matchups("Pat Smith")
      draft("1.0.0", [[[["Pat Smith", 2, 0, 0, "Win"], ["Sam Jones", 0, 2, 0, "Loss"]]]], date: "2019-12-31")
      assert_equal [["Sam Jones", "1-0-0"]], records("Pat Smith")
      assert_equal "1.0.0", matchups("Pat Smith").first.last_match.event.number
    end

    test "two players who shared a seat faced the same opponent, but not each other" do
      draft("1.0.1", [[[["Pat Smith", 2, 1, 0, "Win"], ["Sam Jones", 1, 2, 0, "Loss"], ["Ann Lee", 1, 2, 0, "Loss"]]]])
      assert_equal [[["Ann Lee", "1-0-0"], ["Sam Jones", "1-0-0"]], [["Pat Smith", "0-1-0"]], [["Pat Smith", "0-1-0"]]],
        ["Pat Smith", "Sam Jones", "Ann Lee"].map { |name| records(name) }
    end

    test "a match without any games has no game win rate" do
      draft("1.0.1", [[[["Pat Smith", 0, 0, 0, "Draw"], ["Sam Jones", 0, 0, 0, "Draw"]]]])
      assert_equal ["Sam Jones", "0-0-1", 33.3, nil], numbers_of(matchups("Pat Smith").first)
    end

    private

    def matchups(name, events = Event.all)
      Matchup.for(Player.find_by!(name: name).decks.joins(:event).merge(events.chronological))
    end

    def numbers_of(matchup)
      [matchup.opponent.name, matchup.record, matchup.match_win, matchup.game_win]
    end

    def records(name, events = Event.all)
      matchups(name, events).map { |matchup| [matchup.opponent.name, matchup.record] }
    end
  end
end
