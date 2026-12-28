require_relative '../test_helper'

module Mtg
  # The form for a new event. LiveEventsControllerTest has the event being played.
  class ToolControllerTest < PageTest
    def setup
      sign_in ADMIN
    end

    test "the draft tool offers the season, game and match type, and known players and sets" do
      import(season: 5, game: 6)
      get mtg_tool_path
      assert_response :success
      assert_select "title", full_title("Create a New Event")
      assert_equal [["Season:", "Group:", "Game:"], ["Players:", "Full Swiss:", "Rounds:", "Round Timer:"], ["Match Type:", "Format:", "Pack Type:"],
        ["First Round Pairings:", "Final Round Pairings:"], ["Date:", "Location:"]], lines("#setup .facts")
      assert_empty Event::OPTIONS.values.map { |name| "#{name}:" } - lines("#setup .facts").flatten # the filters and events call them the same
      assert_equal %w[1 2 3 4 5 6 7], list("#season option")
      assert_equal ["6"], list("#season option[selected]")
      assert_equal ["8"], list("#playerCount option[selected]")
      assert_equal ["Set Cube", "Real Packs"], list("#packs option")
      assert_equal ["Seating", "Random"], list("#firstMode option") # the first one is the default
      assert_equal %w[1v1 multiplayer], css_select("#matchType option").map { |option| option["value"] }
      ["#game[required]", "#group[required]", "#fullSwiss[type='checkbox']:not([checked])", "#minutes[value='50'][min='0']",
        "#location[value='12 Main St']"].each { |input| assert_select "#setup input#{input}" }
      assert_equal NAMES.sort, list("#knownPlayers option")
      assert_equal ["Dominaria"], list("#knownSets option")
      assert_equal ["12 Main St"], list("#knownLocations option")
      assert_includes response.body, 'const TAKEN = ["5.0.6"];'
      assert_includes response.body, 'const LAST_GROUPS = {"5":0};'
      assert_select "#saveForm"
    end

    test "the draft tool suggests sets the way they were drafted together" do
      import(format: "Amonkhet + Hour of Devastation")
      import(game: 2, format: "Amonkhet")
      get mtg_tool_path
      assert_equal ["Amonkhet", "Amonkhet + Hour of Devastation"], list("#knownSets option")
    end

    test "the draft tool starts with the location of the latest event that has one" do
      get mtg_tool_path
      assert_select "#setup input#location[value='']"
      import(game: 3, date: "2022-01-01", location: "")
      import(game: 1, date: "2021-01-01", location: "9 Oak Ave")
      import(game: 2, date: "2020-01-01", location: "12 Main St")
      get mtg_tool_path
      assert_select "#setup input#location[value='9 Oak Ave']"
      assert_equal ["12 Main St", "9 Oak Ave"], list("#knownLocations option")
    end

    test "names can't break out of the draft tool's page" do
      import(names: ["</script><b>Pat Smith", "Sam Jones", "Ann Lee"])
      get mtg_tool_path
      assert_not_includes response.body, "</script><b>"
    end
  end
end
