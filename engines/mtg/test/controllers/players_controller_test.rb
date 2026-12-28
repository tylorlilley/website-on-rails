require_relative '../test_helper'

module Mtg
  class PlayersControllerTest < PageTest
    def setup
      sign_in VIEWER
    end

    test "a player's name in the standings opens their lifetime results" do
      import(season: 5, date: "2020-01-05", format: "Kaldheim", **BYE_AND_DROPS)
      Deck.update_all(colors: nil, name: nil)
      import(date: "2020-03-01")
      name = NAMES[2]
      get mtg_standings_path
      row = rows("#standings tbody tr").find { |cells| cells[1] == name }
      get css_select("#standings .name a").find { |link| link.text == name }["href"]
      assert_response :success
      assert_select "title", full_title("#{name} - MTG Drafts")
      assert_select "h1", name
      assert_equal [["Events Attended:", "First Played:", "Last Played:"], ["Total W-L-D:", "Rank:", "League Points:"], ["Events Won:", "Top Four Finishes:", "League Points per Event:"],
        ["Match Points:", "Match Win %:", "Total Opponent Match Win %:"], ["Game Points:", "Game Win %:", "Total Opponent Game Win %:"],
        ["Favorite Colors:", "Byes:", "Drops:"]], lines("#standings.facts")
      assert_equal ["Attended:", "LP per Event:", "Total OMW%:", "Total OGW%:"], lines("#standings.facts", phone: true).flatten - lines("#standings.facts").flatten
      assert_equal row.values_at(0, 2..8), totals.values_at(*TOTALS)
      assert_equal ["Mar 1, 2020", "Mar 1, 2020 6.0.1"], [totals["Last Played"], row.last]
      assert_select "#standings a", 0
      assert_equal "UR", totals["Favorite Colors"] # from the only deck that has any
      assert_equal ["Standings for All Events", "Attended 2 Events", "Matches Against Each Player"], list("hr + h3")
      assert_select "hr + .steps", 1
      assert_equal ["Event", "Date", "Set", "Deck", "Place", "W-L-D", "Bye/Drop"], list("#events th button")
      deck = Player.find_by!(name: name).decks.last
      first, last = rows("#events tbody tr")
      assert_equal [["5.0.1", "Jan 5, 2020", "Kaldheim", "--"], "[BYE]"], [first.first(4), first.last]
      assert_equal ["6.0.1", "Mar 1, 2020", "Dominaria", "UR", deck.place.ordinalize, deck.record, ""], last
      assert_select "#events a.btn[href='/mtg/standings/6.0.1']", "6.0.1"
      assert_select "#estimated, #estimatedDrafts, #matchNotes", 0
    end

    test "a player's page shows their decks and when they dropped" do
      import(drops: { 1 => [1] })
      player = Player.find_by!(name: NAMES[1])
      player.decks.update_all(colors: "UR", name: "Fliers")
      get mtg_player_path(player)
      assert_select "h3", "Attended 1 Event"
      assert_equal ["UR Fliers", "[DROPPED]"], list("#events td").values_at(3, 6)
    end

    test "phones leave out the byes and drops, and only the longest set names are smaller there" do
      import(season: 5, format: "Kaldheim")
      import(format: "Time Spiral + Planar Chaos + Future Sight")
      get mtg_player_path(Player.first)
      assert_select "#events .bye-drop", 3 # with the heading
      assert_equal ["Time Spiral + Planar Chaos + Future Sight"], list("#events .long")
    end

    test "a player's page lists the matches against each other player" do
      import
      player = Player.find_by!(name: NAMES[0])
      matchups = Matchup.for(player.decks)
      get mtg_player_path(player)
      assert_equal ["Player", "Matches", "W-L-D", "Match Win %", "Game Win %", "Last Played", "Match List"], list("#matchups th button")
      assert_equal matchups.map { |matchup| matchup.opponent.name }, list("#matchups .name a")
      assert_equal matchups.map { |matchup| matchup.matches.size.to_s }, list("#matchups td.played")
      assert_equal matchups.map(&:record), list("#matchups td.record")
      css_select("#matchups tr:first-child").drop(1).each { |row| row.css("td").to_a[3, 2].each { |cell| assert_equal "#{cell["data-value"]}%", cell.text } }
      assert_equal ["Dec 31, 2020 6.0.1"] * matchups.size, list("#matchups td.last-event")
      assert_equal ["View 1"], list("#matchups button[aria-controls]").uniq
      assert_select "#matchups tr[hidden]", matchups.size
      assert_equal matchups.map { |matchup| "6.0.1 #{matchup.matches.first.result} #{matchup.matches.first.score}" }, list("#matchups .match")
    end

    test "a player with only multiplayer matches has no opponents listed" do
      import(multiplayer: true)
      get mtg_player_path(Player.first)
      assert_select "#matchups", 0
      assert_select "#matchNotes", "Multiplayer matches are not included here."
    end

    test "a player's win percentages are for every match but their byes, and their colors are the most common ones" do
      import(names: NAMES.first(3)) # so everyone has a bye
      import(game: 2, date: "2021-01-01", multiplayer: true)
      Player.where(name: NAMES.first(3)).each do |player|
        player.decks.zip(["WU", "U"]) { |deck, colors| deck.update!(colors: colors, name: "Red Rush") }
        matches = player.match_decks.where.not(result: "Bye")
        points = matches.sum { |match| { "Win" => 3, "Draw" => 1 }.fetch(match.result, 0) }
        get mtg_player_path(player)
        assert_equal ["#{(100.0 * points / (3 * matches.size)).round(1)}%", "U"], totals.values_at("Match Win %", "Favorite Color")
      end
      draft("7.0.1", [[[["Bo Cruz", 2, 0, 0, "Bye"]]]])
      get mtg_player_path(Player.find_by!(name: "Bo Cruz"))
      assert_equal ["--"], totals.values_at("Match Win %", "Total Opponent Match Win %", "Game Win %", "Total Opponent Game Win %", "Favorite Color").uniq
    end

    test "a player's opponents' percentages are each opponent's for every included event, with 33% as the least" do
      draft("1.0.1", [[[["Pat Smith", 2, 0, 0, "Win"], ["Sam Jones", 0, 2, 0, "Loss"]], [["Ann Lee", 2, 0, 0, "Win"], ["Kim Park", 0, 2, 0, "Loss"]]],
        [[["Pat Smith", 2, 1, 0, "Win"], ["Kim Park", 1, 2, 0, "Loss"]], [["Sam Jones", 2, 0, 0, "Win"], ["Ann Lee", 0, 2, 0, "Loss"]]]])
      draft("1.0.2", [[[["Pat Smith", 1, 2, 0, "Loss"], ["Sam Jones", 2, 1, 0, "Win"]], [["Ann Lee", 2, 0, 0, "Bye"]]]])
      draft("1.0.3", [[[["Sam Jones", 0, 2, 0, "Loss"], ["Ann Lee", 2, 0, 0, "Win"]]]]) # without Pat Smith
      {
        {} => ["2-1-0", "41.5%", "38.7%"], # Sam Jones only counts once, with 50% and 44.4%. Kim Park has 33% for both.
        { to: "2020-01-01" } => ["2-0-0", "41.5%", "41.5%"],
        { from: "2020-01-02", to: "2020-01-02" } => ["0-1-0", "100.0%", "66.7%"],
        { from: "2020-01-02" } => ["0-1-0", "50.0%", "40.0%"]
      }.each do |filters, shown|
        get mtg_player_path(Player.find_by!(name: "Pat Smith")), params: filters
        assert_equal shown, totals.values_at("Total W-L-D", "Total Opponent Match Win %", "Total Opponent Game Win %"), filters.to_s
      end
    end

    test "for one event, a player's opponents' percentages are the ones in its standings" do
      import(names: [*NAMES, "Bo Cruz"], rounds: 3, date: "2020-01-05") # with byes
      import(game: 2, date: "2020-01-06", multiplayer: true)
      Event.all.flat_map(&:decks).each do |deck|
        get mtg_player_path(deck.player), params: { from: deck.event.date, to: deck.event.date }
        assert_equal [deck.opponents_match_win, deck.opponents_game_win].map { |number| "#{number}%" }, totals.values_at("Total Opponent Match Win %", "Total Opponent Game Win %")
      end
    end

    test "a player's page counts the events they won and their top four finishes" do
      { 1 => 1, 2 => 5, 3 => 4, 4 => 1 }.each { |game, place| add_deck(Event.create!(number: "6.0.#{game}", date: "2020-01-0#{game}"), "Pat Smith", place: place) }
      { {} => ["2", "3", "Jan 1, 2020", "Jan 4, 2020"], { from: "2020-01-02", to: "2020-01-03" } => ["0", "1", "Jan 2, 2020", "Jan 3, 2020"] }.each do |filters, shown|
        get mtg_player_path(Player.first), params: filters
        assert_equal shown, totals.values_at("Events Won", "Top Four Finishes", "First Played", "Last Played")
      end
    end

    test "a player's page only stars the totals that estimates in the included events were used for" do
      [1, 2].each { |game| import(names: NAMES.first(2), rounds: 1, game: game, date: "2020-01-0#{game}") }
      import(season: 7, names: NAMES.first(2), rounds: 1)
      winner, loser = Event.first.decks.map(&:player)
      own_record, opponents = ["Total W-L-D", "Match Points", "Match Win %"], ["Total Opponent Match Win %", "Total Opponent Game Win %"]
      { # what is starred for the winner and for the loser: with both drafts of the group, then with only the first one
        "Place, OGW%" => [[], [], [], []],
        "OMW%" => [opponents, [], opponents, []], # who the winner faced is an estimate
        "GW%" => [["Game Win %"], opponents.last(1), ["Game Win %"], opponents.last(1)],
        "Record" => [[], [], own_record, opponents.first(1)], # both drafts together are exact
        "GP" => [[], [], ["Game Points", "Game Win %"], opponents.last(1)]
      }.each do |part, stars|
        %w[6.0.1 6.0.2].each { |number| estimate(number, [part]) }
        assert_equal stars, [{}, { to: "2020-01-01" }].product([winner, loser]).map { |filters, player| starred(player, filters) }, part
        assert_empty starred(winner, season: 7)
      end
    end

    test "a player's rank is only starred when estimated points decided it" do
      points = { "Pat Smith" => [4, 9], "Sam Jones" => [0, 3], "Ann Lee" => [0, 3], "Kim Park" => [0, 1] }
      [1, 2].each do |game|
        event = Event.create!(number: "6.0.#{game}", date: "2020-01-0#{game}")
        points.each { |name, (league, match)| add_deck(event, name, league_points: league, match_points: match) }
      end
      { "Record" => ["Ann Lee", "Kim Park", "Sam Jones"], "GP" => ["Ann Lee", "Sam Jones"] }.each do |part, names|
        Player.find_by!(name: "Ann Lee").decks.update_all(estimated: part)
        assert_equal [[], names], [{}, { to: "2020-01-01" }].map { |filters| Player.order(:name).select { |player| starred(player, filters).include?("Rank") }.map(&:name) }
      end
    end

    test "a player's page marks only the places and records that are estimates" do
      import
      estimate("6.0.1", ["OMW%", "Place", "Record", nil])
      marks = Event.first.decks.map do |deck|
        get mtg_player_path(deck.player)
        rows("#events tbody tr").first[4, 2].map { |cell| cell.end_with?("*") }.tap do |marked|
          assert_select "#estimatedDrafts", marked.any? ? /lifetime points are exact/ : 0
        end
      end
      assert_equal [[false, false], [true, false], [false, true], [false, false]], marks
    end

    test "a player's page marks the matches in estimated rounds" do
      import
      { nil => [0, 0], "scores" => [0, 2], "matches" => [2, 2] }.each do |estimated, marked|
        Round.update_all(estimated: estimated)
        get mtg_player_path(Player.first)
        assert_equal marked, ["#matchups td.last-event", "#matchups .match"].map { |cells| list(cells).grep(/\*/).size }, estimated.inspect
        assert_select "#matchNotes", marked.sum.zero? ? 0 : 1
      end
    end

    test "notes about the same table are in one paragraph" do
      [{ format: "Kaldheim" }, { game: 2, format: "Kaldheim", multiplayer: true }, { game: 3 }, { game: 4 }].each { |options| import(options) }
      { "6.0.1" => "Record", "6.0.2" => "GP", "6.0.3" => "Record", "6.0.4" => "GP" }.each { |number, part| estimate(number, [part]) }
      get mtg_standings_path, params: { set: "Kaldheim" }
      assert_select "#estimated", "These standings include 1 draft where some points are estimates and 1 draft where some game points are estimates. The points of a whole season are exact."
      get mtg_player_path(Event.first.decks.first.player), params: { set: "Kaldheim" }
      assert_select "#matchNotes", "* The records of that draft are incomplete, so the opponent or the score is an estimate. Multiplayer matches are not included here."
    end

    test "a player links to the ones who started before and after them" do
      first = ["Cy Young", "Sam Jones", "Kim Park", "Ann Lee"]
      import(names: first, game: 2, date: "2021-01-02")
      import(names: ["Pat Early", *first.last(3)], game: 3, date: "2021-01-01")
      import(names: [*first, "Bo Late"], game: 1, date: "2021-01-03")
      order = ["Ann Lee", "Kim Park", "Sam Jones", "Pat Early", "Cy Young", "Bo Late"]
      assert_equal order, Player.in_order.map(&:name)
      paths = order.map { |name| "/mtg/standings/players/#{Player.find_by!(name: name).to_param}" }
      [nil, *paths, nil].each_cons(3) do |before, path, after|
        get path, params: { season: 6 }
        assert_equal [["Previous Player", before], ["Next Player", after]], steps
      end
    end

    test "a player who doesn't exist is not found" do
      get mtg_player_path("nobody")
      assert_response :not_found
    end

    test "a player's address is their name" do
      import(names: ["Pat O'Neil Jr.", "Zoë Li", "李 小龙"])
      { "Pat O'Neil Jr." => "pat-o-neil-jr", "Zoë Li" => "zoe-li", "李 小龙" => Player.find_by!(name: "李 小龙").id }.each do |name, address|
        assert_equal "/mtg/standings/players/#{address}", mtg_player_path(Player.find_by!(name: name))
        get "/mtg/standings/players/#{address}"
        assert_select "h1", name
      end
    end

    private

    # The names of the player's totals that have a star, which has a note.
    def starred(player, filters = {})
      get mtg_player_path(player), params: filters
      totals.select { |_, value| value.end_with?("*") }.keys.tap do |names|
        assert_select "#estimated", names.any? ? "* The records of some drafts are incomplete, so this includes estimates." : 0
      end
    end
  end
end
