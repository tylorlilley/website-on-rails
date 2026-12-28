require_relative '../test_helper'

module Mtg
  class StandingsControllerTest < PageTest
    def setup
      sign_in VIEWER
    end

    test "standings list everyone, then the events in order" do
      import(game: 2, date: "2020-03-01", format: "Kaldheim")
      import(game: 1, date: "2020-01-05", names: NAMES.first(3))
      get mtg_standings_path
      assert_response :success
      assert_select "h3", "Standings for 2 Included Events"
      assert_select "h3", "Past Events Included"
      assert_equal ["Rank", "Name", "Drafts Attended", "League Points Per Draft", "League Points", "Match Points", "Game Points", "Byes", "Drops", "Last Played"], list("#standings th button")
      assert_select "#standings th[aria-sort]", { count: 1, text: "Rank" }
      assert_equal NAMES.sort, list("#standings td.name").sort
      assert_equal ["1", "2"], list("#standings td.drafts").uniq.sort
      assert_equal ["Mar 1, 2020 6.0.2"], list("#standings td.last-event").uniq
      assert_select "#standings td.last-event a.btn[href='/mtg/standings/6.0.2']", 4
      assert_equal ["Season 6 - 10th Year Anniversary"], list("#events .season h4")
      assert_equal ["6.0.1", "6.0.2"], list("#events table.lined .season + tr a")
      assert_select "#events a.btn[href='/mtg/standings/6.0.1']", "6.0.1"
      assert_select "#events th", 0
    end

    test "standings count each player's byes and drops" do
      import(BYE_AND_DROPS)
      import(game: 2, noShows: { 1 => [0] })
      get mtg_standings_path
      assert_equal [%w[0 2], %w[0 1], %w[2 0]], [column("byes"), column("drops")].map { |shown| shown.values_at(*NAMES.first(3)) }.transpose
    end

    test "standings show the average league points at each draft attended" do
      import
      import(game: 2)
      import(game: 3, names: NAMES.last(3))
      get mtg_standings_path
      points = Player.all.to_h { |player| [player.name, player.decks.map(&:league_points)] }
      assert_equal [2, 3], points.values.map(&:size).uniq.sort
      assert_equal points.transform_values { |drafts| format("%.2f", drafts.sum / drafts.size.to_f) }, column("league-points-per-draft")
    end

    test "events are listed under their seasons, and matches in one list" do
      [{ season: 4, date: "2019-01-05", location: "" }, { season: 5, date: "2020-01-05" }, { location: "9 Oak Ave" }, { game: 2, date: "2020-12-30", format: "Kaldheim" },
        { game: 3, location: "3 Elm Ct" }, { game: 4, location: "9 Oak Ave" }].each { |options| import(names: NAMES.first(2), **options) }
      season_6 = "Season 6 - 10th Year Anniversary Dec 30, 2020 - Dec 31, 2020; at 12 Main St, 9 Oak Ave, and 3 Elm Ct"
      get mtg_standings_path
      assert_equal ["#{Event.season_title(4)} Jan 5, 2019", "4.0.1", "Season 5 - The In Between Jan 5, 2020; at 12 Main St", "5.0.1",
        season_6, "6.0.2 6.0.1 6.0.3 6.0.4"], list("#events tr")
      get mtg_standings_path, params: { set: "Kaldheim" } # the dates and locations are still the whole season's
      assert_equal [season_6, "6.0.2"], list("#events tr")
      get mtg_player_path(Player.first)
      assert_select ".season", 0
      assert_equal ["4.0.1", "5.0.1", "6.0.2", "6.0.1", "6.0.3", "6.0.4"], list("#matchups .match a").uniq
    end

    test "there is no comma between a location's period and the last one" do
      ["12 Main St.", "9 Oak Ave.", "3 Elm Ct."].each.with_index(1) { |location, game| import(names: NAMES.first(2), game: game, date: "2020-01-0#{game}", location: location) }
      get mtg_standings_path
      assert_select "#events .dates", /; at 12 Main St\., 9 Oak Ave\. and 3 Elm Ct\.\z/
    end

    private

    # What is in one of the standings' columns, by player.
    def column(name)
      list("#standings td.name").zip(list("#standings td.#{name}")).to_h
    end
  end
end
