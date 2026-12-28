require_relative '../test_helper'

module Mtg
  # Saving events, and each one's page.
  class EventsControllerTest < PageTest
    def setup
      sign_in VIEWER
    end

    # ----- saving -----

    test "the admin's draft is saved and shown" do
      sign_in ADMIN
      send_draft
      assert_redirected_to "/mtg/standings/6.0.1"
      follow_redirect!
      assert_equal ["Created event 6.0.1 with 4 decks and 2 rounds. New set: Dominaria. New players: #{Player.order(:id).pluck(:name).to_sentence}."],
        list("#flash .alert-success[role=status]")
      get mtg_event_path("6.0.1") # it is only shown once
      assert_select "#flash p", 0
      send_draft(draft_csv(game: 2))
      follow_redirect!
      assert_select "#flash p", "Created event 6.0.2 with 4 decks and 2 rounds."
    end

    test "nobody else can save or import a draft" do
      { { csv: draft_csv } => "/mtg/event", { password: ADMIN } => "/mtg/import" }.each do |params, page|
        post mtg_standings_path, params: params
        assert_redirected_to page
        follow_redirect!
        assert_select "[role=alert]", /Sign in as the admin first/
      end
      assert_select "#import", 0
      assert_equal 0, Event.count
    end

    test "a number that is already saved is refused" do
      sign_in ADMIN
      import
      send_draft
      assert_redirected_to "/mtg/event"
      follow_redirect!
      assert_select "#flash .alert-danger[role=alert]", "Nothing was saved. 6.0.1 already exists."
      assert_equal 1, Event.count
    end

    test "imports a file with several drafts" do
      sign_in ADMIN
      get mtg_import_path
      assert_select "#import p label input[type=file]"
      assert_select "#import p label + button", "Import"
      send_file(draft_csv + "\r\n\r\n" + draft_csv(game: 2))
      assert_redirected_to "/mtg/standings"
      follow_redirect!
      assert_select "#flash p", /\ACreated 2 events with 8 decks and 4 rounds\. New set: Dominaria\. New players: /
      assert_equal %w[6.0.1 6.0.2], Event.numbers
      post mtg_standings_path
      assert_redirected_to "/mtg/import"
    end

    # ----- event pages -----

    test "a 1v1 event shows its standings, rounds and decks, and nothing can be changed" do
      import(names: [*NAMES, "Bo Cruz"])
      get mtg_event_path("6.0.1")
      assert_response :success
      assert_select "h1", "6.0.1 - Dominaria"
      assert_select "p", "December 31st, 2020"
      assert_equal [["Event Number:", "Format:", "Pack Type:"], ["Date:", "Location:", "Players:"], ["Rounds:", "Round Timer:", "Full Swiss:"],
        ["Match Type:", "First Round Pairings:", "Final Round Pairings:"], ["Estimated:"]], lines("#options")
      assert_equal ["Packs:", "First Pairings:", "Final Pairings:"], lines("#options", phone: true).flatten - lines("#options").flatten
      assert_equal ["6.0.1", "Dominaria", "Real Packs", "Dec 31, 2020", "12 Main St", "5", "2", "50 Minutes", "No", "1v1", "Seating", "Random", "No"], list("#options dd")
      assert_equal ["Place", "Player", "W-L-D", "MP", "OMW%", "GW%", "OGW%", "GP"], list("#standings th")
      assert_match(/\A(Winner|Tied for First): #{list("#standings td.name").first}/, list("h2").sole)
      assert_equal "Final Standings", list("h2 + #options + h3").sole # the options are between them
      assert_equal ["Round 1 of 2", "Round 2 of 2"], list("h3").grep(/Round/)
      assert_select ".round.one-on-one", 2
      assert_equal ["Result", "Result"], list(".one-on-one tr > :last-child").grep(/Result/) # what phones leave out
      assert_select ".round td .faded", "[BYE]", 2
      assert_select "#decks tr", 6
      assert_select "sup", 0
      assert_equal 0, css_select(".post input, .post button, .post form").count { |field| field.ancestors("#signOut").none? && field["id"] != "signOut" }
      standings = rows("#standings tr").drop(1)
      assert_equal 5, standings.size
      standings.flat_map { |cells| cells[4, 3] }.each { |percent| assert_match(/\A\d+\.\d%\z/, percent) }
    end

    test "an event shows who had a bye and who dropped, and when" do
      import(BYE_AND_DROPS)
      never, after, bye = NAMES
      get mtg_event_path("6.0.1")
      assert_equal ["#{never} - [DROPPED]", "#{after} - [DROPPED]"].sort, list("#standings td.name").grep(/DROPPED/).sort
      assert_equal ["#{after} - [DROPPED]"], list(".round td").grep(/DROPPED/)
      decks = rows("#decks tr")
      assert_equal ["Player", "Deck", "Bye", "Dropped"], decks.first
      assert_equal [["", "Before round 1"], ["", "After round 1"], ["Round 1", ""]], [never, after, bye].map { |name| decks.assoc(name).last(2) }
    end

    test "a multiplayer event shows each table's players" do
      import(names: [*NAMES, "Bo Cruz", "Di Voss", "Ed Wu"], multiplayer: true)
      get mtg_event_path("6.0.1")
      assert_equal ["6.0.1", "Dominaria", "Real Packs", "Dec 31, 2020", "12 Main St", "7", "2", "50 Minutes", "No", "Multiplayer", "Seating", "Random", "No"], list("#options dd")
      assert_select ".round td[rowspan='4']", 2
      assert_select ".round td[rowspan='3']", 2
      assert_equal ["Table", "Player", "Wins", "Ties", "Result"], list(".round th").first(5)
      assert_select ".one-on-one", 0
    end

    test "a multiplayer event shows a bye too" do
      import(multiplayer: true, noShows: { 1 => [0, 1, 2] })
      get mtg_event_path("6.0.1")
      assert_select ".round td .faded", "[BYE]", 1
    end

    test "an event shows its other options, and which ones weren't recorded" do
      import(packs: false, rounds: 3, fullSwiss: true)
      get mtg_event_path("6.0.1")
      assert_equal ["Set Cube", "4", "3", "Yes"], list("#options dd").values_at(2, 5, 6, 8)
      Event.update_all(actual_packs: nil, first_pairing: nil, final_pairing: nil, location: nil, round_minutes: nil)
      EventSet.delete_all
      get mtg_event_path("6.0.1")
      assert_equal ["6.0.1", "--", "--", "Dec 31, 2020", "--", "4", "3", "--", "Yes", "1v1", "--", "--", "No"], list("#options dd")
    end

    test "an event says its group and what was estimated" do
      import(group: 2)
      shown = lambda do
        get mtg_event_path("6.2.1")
        [list("#options dd").first, list("#options dt").last, list("#options dd").last]
      end
      assert_equal ["6.2.1", "Estimated:", "No"], shown.call
      Round.last.update!(estimated: "scores")
      assert_equal "Exact Rounds Only", shown.call.last
      estimate("6.2.1", ["OMW%", "OMW%", "Record, OMW%", "OMW%, GP"]) # every place is still certain
      assert_equal "Exact Rounds Only", shown.call.last
      estimate("6.2.1", ["OMW%", "OMW%", "OMW%", "Place, OMW%"])
      assert_equal "Bottom Four", shown.call.last
    end

    test "only the rounds that are estimates are marked" do
      import
      get mtg_event_path("6.0.1")
      assert_select "sup, #estimatedStandings", 0
      { "matches" => "*Estimated Match", "scores" => "*Estimated Scores" }.each do |estimated, note|
        Round.find_by!(number: 2).update!(estimated: estimated)
        get mtg_event_path("6.0.1")
        assert_equal ["Final Standings", "Round 1 of 2", "Round 2 of 2 #{note}"], list("h3").first(3)
        assert_select "sup", { count: 1, text: note }
        assert_empty list("#standings th, #standings td").grep(/\*/)
        assert_select "#estimatedStandings", 0
      end
    end

    test "only what is an estimate in an event's standings is marked" do
      import
      estimate("6.0.1", ["OMW%", "Place, OMW%, GP", "Place, Record, OMW%", "OMW%"])
      get mtg_event_path("6.0.1")
      headings, *standings = rows("#standings tr")
      assert_equal ["Place", "Player", "W-L-D", "MP", "OMW%*", "GW%", "OGW%", "GP"], headings
      # What everyone shares is only marked in the heading.
      assert_equal [[], [0, 7], [0, 2, 3], []], standings.map { |cells| cells.each_index.select { |i| cells[i].include?("*") } }
      assert_select "#estimatedStandings", "* Estimated. Everything else in these standings is certain."
    end

    test "an event links to the ones played before and after it" do
      { 1 => "2021-01-02", 2 => "2021-01-01", 3 => "2021-01-02" }.each { |game, date| import(game: game, date: date) }
      paths = ["/mtg/standings/6.0.2", "/mtg/standings/6.0.1", "/mtg/standings/6.0.3"]
      [nil, *paths, nil].each_cons(3) do |before, path, after|
        get path
        assert_equal [["Previous Event", before], ["All Standings", "/mtg/standings"], ["Next Event", after]], steps
      end
      assert_select ".steps .disabled", { count: 1, text: "Next Event" }
    end

    test "an event that doesn't exist is not found" do
      get mtg_event_path("9.9.9")
      assert_response :not_found
    end
  end
end
