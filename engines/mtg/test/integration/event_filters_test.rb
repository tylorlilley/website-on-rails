require_relative '../test_helper'

module Mtg
  # Choosing which events the standings and the players' pages include.
  class EventFiltersTest < PageTest
    def setup
      sign_in VIEWER
    end

    test "filters change both the standings and the events" do
      import(season: 1, date: "2020-01-05", format: "Kaldheim", names: ["Pat Smith", "Sam Jones", "Ann Lee"])
      import(season: 1, game: 2, date: "2020-03-01", format: "Time Spiral + Kaldheim", names: ["Kim Park", "Sam Jones", "Ann Lee"])
      import(season: 10, date: "2021-02-06", names: ["Bo Cruz", "Sam Jones", "Ann Lee"])
      {
        { season: 1 } => %w[1.0.1 1.0.2],
        { season: 10 } => %w[10.0.1],
        { season: { a: 1 } } => [],
        { set: "Kaldheim" } => %w[1.0.1],
        { set: "Time Spiral" } => [],
        { set: "Time Spiral + Kaldheim" } => %w[1.0.2],
        { set: "Kaldheim", season: 10 } => [],
        { from: "2020-03-01" } => %w[1.0.2 10.0.1],
        { to: "2020-01-05" } => %w[1.0.1],
        { from: "2020-01-06", to: "2020-12-31" } => %w[1.0.2],
        { from: "nonsense", season: "", set: "" } => %w[1.0.1 1.0.2 10.0.1]
      }.each { |filters, numbers| assert_included numbers, mtg_standings_path, filters }

      get mtg_standings_path, params: { set: "Time Spiral" }
      assert_select "p", "No drafts match these filters."
      get mtg_standings_path, params: { set: "Time Spiral + Kaldheim" }
      assert_equal ["Dominaria", "Kaldheim", "Time Spiral + Kaldheim"], list("#set label")
      assert_equal ["Time Spiral + Kaldheim"], ticked("set")
      assert_select "h3", "Standings for 1 Included Event"
    end

    test "several seasons and several sets can be chosen" do
      import(season: 1, date: "2020-01-05", format: "Kaldheim")
      import(season: 1, game: 2, date: "2020-03-01", format: "Time Spiral + Kaldheim")
      import(season: 2, date: "2021-02-06", format: "Kaldheim")
      import(season: 10, date: "2022-02-06")
      {
        { season: %w[1 10] } => %w[1.0.1 1.0.2 10.0.1],
        { season: %w[2 2] } => %w[2.0.1],
        { season: ["99"] } => [],
        { season: ["", "2"], set: [""] } => %w[2.0.1],
        { season: [""], set: [""] } => %w[1.0.1 1.0.2 2.0.1 10.0.1],
        { season: %w[1 2], set: ["Kaldheim"] } => %w[1.0.1 2.0.1],
        { season: %w[1 2], set: ["Kaldheim", "Time Spiral + Kaldheim"], from: "2020-02-01" } => %w[1.0.2 2.0.1],
        { season: %w[2 99], set: ["Kaldheim", "nonsense"] } => %w[2.0.1],
        { set: ["Kaldheim", "Dominaria"] } => %w[1.0.1 2.0.1 10.0.1],
        { set: ["nonsense"] } => [],
        { set: [{ a: 1 }] } => []
      }.each { |filters, numbers| pages.each { |page| assert_included numbers, page, filters } }
    end

    test "each event option is a filter, and several values can be chosen" do
      import(season: 1, date: "2020-01-05", packs: false, rounds: 1, firstMode: "random")
      import(season: 2, date: "2021-02-06", multiplayer: true)
      import(season: 3, date: "2022-02-06", location: "9 Oak Ave", minutes: 0, pairing: "Standings", fullSwiss: true)
      import(season: 4, date: "2023-02-06")
      Event.find_by_number!("4.0.1").update!(actual_packs: nil, first_pairing: nil, final_pairing: nil, location: nil, round_minutes: nil) # not recorded
      all = %w[1.0.1 2.0.1 3.0.1 4.0.1]
      cases = {
        { type: "1v1" } => %w[1.0.1 3.0.1 4.0.1],
        { type: ["Multiplayer"] } => %w[2.0.1],
        { rounds: ["1"] } => %w[1.0.1],
        { rounds: %w[1 2] } => all,
        { swiss: ["Yes"] } => %w[3.0.1],
        { swiss: ["No"] } => %w[1.0.1 2.0.1 4.0.1],
        { timer: ["50 Minutes"] } => %w[1.0.1 2.0.1],
        { timer: ["None"] } => %w[3.0.1],
        { first: ["Random"] } => %w[1.0.1],
        { first: ["Seating"] } => %w[2.0.1 3.0.1],
        { pairing: ["Random"] } => %w[1.0.1 2.0.1],
        { pairing: ["Standings"] } => %w[3.0.1],
        { packs: ["Real Packs"] } => %w[2.0.1 3.0.1],
        { packs: ["Set Cube"] } => %w[1.0.1],
        { packs: ["nonsense"] } => [],
        { packs: [""] } => all,
        { packs: ["Real Packs"], type: ["1v1"] } => %w[3.0.1],
        { packs: ["Set Cube"], season: ["2"] } => [],
        { location: ["12 Main St"] } => %w[1.0.1 2.0.1],
        { location: ["9 Oak Ave"] } => %w[3.0.1]
      }
      choices = { type: ["1v1", "Multiplayer"], rounds: %w[1 2], swiss: %w[No Yes], timer: ["50 Minutes", "None"], first: %w[Random Seating], pairing: %w[Random Standings],
        packs: ["Real Packs", "Set Cube"], location: ["12 Main St", "9 Oak Ave"] }
      pages.each do |page|
        cases.each do |filters, numbers|
          assert_included numbers, page, filters
          filters.each { |filter, values| assert_equal Array(values) - ["", "nonsense"], ticked(filter) }
        end
        assert_equal choices, choices.to_h { |filter, _| [filter, list("##{filter} label")] }
      end
    end

    test "what is chosen in the filters stays ticked" do
      import(season: 1, date: "2020-01-05", format: "Kaldheim")
      import(season: 2, date: "2021-02-06", format: "Time Spiral")
      import(season: 3, date: "2022-02-06")
      shown = -> { [list("#season summary, #set summary"), ticked("season"), ticked("set")] }
      pages.each do |page|
        get page
        assert_equal [["All", "All"], [], []], shown.call
        assert_equal ["1 (Jan 2020 - Jan 2020)", "2 (Feb 2021 - Feb 2021)", "3 (Feb 2022 - Feb 2022)"], list("#season label")
        get page, params: { season: %w[1 3], set: ["Kaldheim"] }
        assert_equal [["2 selected", "Kaldheim"], %w[1 3], ["Kaldheim"]], shown.call
        get page, params: { season: "2", set: ["Kaldheim", "nonsense"] }
        assert_equal [["2 (Feb 2021 - Feb 2021)", "Kaldheim"], ["2"], ["Kaldheim"]], shown.call
      end
    end

    test "the date filters start as the first draft's date and today's date" do
      dates = lambda do |filters = {}|
        get mtg_standings_path, params: filters
        css_select("#filters input[type=date]").map { |field| field["value"] }
      end
      travel_to Time.utc(2022, 1, 2, 3) do # still the evening of January 1 in Eastern time
        assert_equal [nil, "2022-01-01"], dates.call
        assert_response :success
      end
      import(date: "2020-03-01")
      import(game: 2, date: "2020-01-05")
      travel_to Time.utc(2022, 1, 2, 3) do
        assert_equal ["2020-01-05", "2022-01-01"], dates.call
        assert_equal ["2020-02-01", "2022-01-01"], dates.call(from: "2020-02-01", to: "")
        assert_equal ["6.0.1"], list("#events a")
      end
    end

    test "a player's page has the same filters as the standings" do
      import(season: 1, date: "2020-01-05", format: "Kaldheim", names: ["Pat Smith", "Sam Jones"])
      import(season: 1, game: 2, date: "2020-03-01", names: ["Pat Smith", "Ann Lee"])
      import(season: 2, date: "2021-02-06", names: ["Ann Lee", "Kim Park"])
      page = mtg_player_path(Player.find_by!(name: "Pat Smith"))
      filters = [mtg_standings_path, page].map do |path|
        get path
        assert_select "#filters[action='#{path}'] a.btn[href='#{path}']", "Clear Filters"
        assert_equal [path == page ? "Show Results" : "Show Standings", "Clear Filters"], list("#filters .btn")
        assert_equal ["All"] * 10, list(".filters summary.form-control")
        assert_equal %w[season[] set[] from to type[] rounds[] swiss[] timer[] first[] pairing[] packs[] location[]], css_select(".filters input").map { |field| field["name"] }.uniq
        css_select("#filters .filters").map(&:to_s)
      end
      assert_equal filters.first, filters.last
      assert_select "h3", "Standings for All Events"
      {
        {} => [%w[1.0.1 1.0.2], ["Ann Lee", "Sam Jones"]],
        { season: 1 } => [%w[1.0.1 1.0.2], ["Ann Lee", "Sam Jones"]],
        { season: 1, to: "2020-02-01" } => [%w[1.0.1], ["Sam Jones"]],
        { from: "2020-02-01" } => [%w[1.0.2], ["Ann Lee"]],
        { set: "Kaldheim" } => [%w[1.0.1], ["Sam Jones"]]
      }.each do |params, (numbers, opponents)|
        assert_included numbers, page, params
        assert_equal opponents, list("#matchups td.name").sort, params.inspect
        assert_equal numbers, list("#matchups .match a").uniq.sort, params.inspect
        assert_select "h3", "Attended #{numbers.size} #{"Event".pluralize(numbers.size)}"
      end
      assert_select "h3", "Standings for 1 Included Event"
      get page, params: { season: 2 }
      assert_response :success
      assert_select "p", "No drafts with Pat Smith match these filters."
      assert_select "#standings, #events, #matchups", 0
      assert_equal ["2"], ticked("season")
    end

    test "a filtered player's page has the same numbers as their row in the filtered standings" do
      import
      import(game: 2, date: "2020-12-30", format: "Kaldheim")
      get mtg_standings_path, params: { set: "Kaldheim" }
      standings = rows("#standings tbody tr")
      assert_equal 4, standings.size
      standings.each do |rank, name, *cells, last_played|
        get mtg_player_path(Player.find_by!(name: name)), params: { set: "Kaldheim" }
        assert_equal [rank, *cells, last_played], [*totals.values_at(*TOTALS), "#{totals["Last Played"]} 6.0.2"]
      end
    end

    test "the standings say when they include only part of a group with estimated points" do
      import
      import(game: 2, date: "2020-12-30", format: "Kaldheim")
      import(season: 5, date: "2019-12-30", format: "Kaldheim")
      import(season: 5, group: 2, date: "2019-12-31", format: "Kaldheim")
      %w[6.0.1 6.0.2 5.0.1 5.2.1].each { |number| estimate(number, [nil, "Place, Record, GP", "Place, GP"]) }
      # What a whole group's drafts add up to is exact, and so is a season's.
      [{}, { season: "6" }, { season: %w[5 6] }, { season: "5", to: "2019-12-30" }, { season: "5", from: "2019-12-31" }].each do |filters|
        get mtg_standings_path, params: filters
        assert_select "#estimated", 0, filters.to_s
      end
      get mtg_standings_path, params: { set: "Kaldheim" }
      assert_select "#estimated", "These standings include 1 draft where some points are estimates. The points of a whole season are exact."
      estimate("6.0.1", ["Record"])
      estimate("6.0.2", ["GP"])
      get mtg_standings_path, params: { set: "Kaldheim" }
      assert_select "#estimated", 0 # everything else in the group is certain
    end

    test "a known place and record aren't marked when only the game points are estimates" do
      import
      import(game: 2, date: "2020-12-30", format: "Kaldheim")
      %w[6.0.1 6.0.2].each { |number| estimate(number, ["GP", "GP", "GP", "GP"]) }
      get mtg_standings_path
      assert_select "#estimated", 0
      get mtg_standings_path, params: { set: "Kaldheim" }
      assert_select "#estimated", "These standings include 1 draft where some game points are estimates. The points of a whole season are exact."
    end

    private

    def pages
      [mtg_standings_path, mtg_player_path(Player.first)]
    end

    # The page lists these events, and its standings are for that many.
    def assert_included(numbers, page, filters)
      get page, params: filters
      assert_response :success
      assert_equal numbers, list("#events a.btn"), "#{page} #{filters}"
      drafts = page == mtg_standings_path ? list("#standings td.drafts").map(&:to_i).max : totals["Events Attended"]
      assert_equal numbers.size, drafts.to_i, "#{page} #{filters}"
    end

    # What is ticked in one of the filters.
    def ticked(filter)
      css_select("##{filter} input[checked]").map { |box| box["value"] }
    end
  end
end
