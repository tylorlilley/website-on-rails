require_relative '../test_helper'

module Mtg
  class EventTest < ActiveSupport::TestCase
    include TestHelper

    test "numbers, order and seasons" do
      event("2.1.1", "2016-08-09")
      event("1.0.10", "2016-06-12")
      event("1.0.9", "2016-06-12")
      assert_equal ["1.0.9", "1.0.10", "2.1.1"], Event.chronological.map(&:number)
      assert_equal [[1, Date.new(2016, 6, 12), Date.new(2016, 6, 12)], [2, Date.new(2016, 8, 9), Date.new(2016, 8, 9)]], Event.seasons
      assert_equal Date.new(2016, 8, 9), Event.find_by_number!("2.1.1").date
      assert_raises(ActiveRecord::RecordNotFound) { Event.find_by_number!("2.1.2") }
    end

    test "new drafts are in season 6 until there is a later one" do
      assert_equal 6, Event.current_season
      event("5.0.6", "2023-08-19")
      assert_equal 6, Event.current_season
      event("7.0.1", "2027-01-01")
      assert_equal 7, Event.current_season
    end

    test "each season's latest group is the one of its latest draft" do
      { "2.1.1" => "2016-08-09", "2.10.1" => "2017-01-05", "2.9.1" => "2017-02-02", "5.0.1" => "2019-10-25" }.each { |number, date| event(number, date) }
      assert_equal({ 2 => 9, 5 => 0 }, Event.last_groups)
    end

    test "the same number can't be saved twice" do
      event("6.0.1", "2027-01-01")
      assert_raises(ActiveRecord::RecordNotUnique) { event("6.0.1", "2027-01-02") }
    end

    test "a player has one deck in an event" do
      saved = event("6.0.1", "2027-01-01", { "Pat Smith" => [4, 9, 18] })
      assert_raises(ActiveRecord::RecordNotUnique) { add_deck(saved, "Pat Smith") }
    end

    test "groups events by the exact mix of sets they used" do
      event("1.0.1", "2016-01-01", sets: ["Ravnica: City of Guilds"])
      event("1.0.2", "2016-01-02", sets: ["Ravnica: City of Guilds", "Guildpact"])
      mixes = Event.ids_by_sets.transform_values { |ids| Event.where(id: ids).map(&:number) }
      assert_equal({ "Ravnica: City of Guilds" => ["1.0.1"], "Ravnica + Guildpact" => ["1.0.2"] }, mixes)
    end

    test "totals rank by league, match, then game points, and ties share a rank" do
      event("1.0.1", "2020-01-05", { "Pat Smith" => [4, 9, 18], "Sam Jones" => [3, 6, 12] })
      event("1.0.2", "2020-03-01", { "Sam Jones" => [4, 7, 16], "Kim Park" => [3, 7, 15] })
      event("1.0.3", "2020-04-01", { "Pat Smith" => [3, 4, 10], "Bo Cruz" => [3, 7, 15], "Al Yu" => [3, 7, 14] })
      assert_equal [[1, "Pat Smith", 7, 13, 28, 2], [1, "Sam Jones", 7, 13, 28, 2], [3, "Bo Cruz", 3, 7, 15, 1], [3, "Kim Park", 3, 7, 15, 1], [5, "Al Yu", 3, 7, 14, 1]],
        Deck.totals(Event.all).map { |total| [total.rank, total.player.name, *total.score, total.drafts] }
      assert_equal ["Sam Jones", "Kim Park"], ranked(Event.where(game: 2)).map(&:last)
    end

    test "tied players are listed by their latest event, then by name" do
      event("1.0.1", "2020-01-05", { "Al Yu" => [1, 3, 6], "Bo Cruz" => [1, 3, 6] })
      event("1.0.10", "2020-03-01", { "Kim Park" => [1, 3, 6] })
      event("1.0.9", "2020-03-01", { "Dee Fox" => [1, 3, 6] })
      event("1.0.2", "2020-02-01", { "Zoe Hart" => [1, 3, 6] })
      assert_equal [[1, "Kim Park"], [1, "Dee Fox"], [1, "Zoe Hart"], [1, "Al Yu"], [1, "Bo Cruz"]], ranked(Event.all)

      event("1.0.11", "2020-04-01", { "Al Yu" => [0, 0, 0] })
      assert_equal "Al Yu", ranked(Event.all).first.last
      assert_equal({ "Al Yu" => "1.0.11", "Kim Park" => "1.0.10", "Dee Fox" => "1.0.9", "Zoe Hart" => "1.0.2", "Bo Cruz" => "1.0.1" },
        Deck.totals(Event.all).to_h { |total| [total.player.name, total.last_event.number] })
      assert_equal ["Zoe Hart", "Al Yu", "Bo Cruz"], ranked(Event.where(date: ..Date.new(2020, 2, 1))).map(&:last)
    end

    test "a season without a name is only numbered" do
      assert_equal ["Season 1 - Early Beginnings", "Season 7"], [1, 7].map { |season| Event.season_title(season) }
    end

    private

    # Saves an event. `points` has each player's league, match and game points, in the order of their places.
    def event(number, date, points = {}, sets: [])
      Event.create!(number: number, date: date).tap do |event|
        sets.each_with_index { |name, i| event.event_sets.create!(set: CardSet.find_or_create_by!(name: name), position: i) }
        points.each.with_index(1) do |(name, (league, match, game)), place|
          add_deck(event, name, place: place, league_points: league, match_points: match, game_points: game)
        end
      end
    end

    def ranked(events)
      Deck.totals(events).map { |total| [total.rank, total.player.name] }
    end
  end
end
