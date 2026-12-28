require_relative '../test_helper'

module Mtg
  class ImportTest < ActiveSupport::TestCase
    include TestHelper

    # An old draft, with the columns that only old drafts have. The two people in the shared
    # seat each get the draft.
    OLD = <<~CSV
      Event,Date,Format,Match type,Rounds,Final round pairing
      3.0.1,2017-03-19,Ravnica: City of Guilds + Guildpact,1v1,1,

      Place,Player,Colors,Deck,Wins,Losses,Draws,MP,OMW%,GW%,OGW%,GP,League points,Estimated
      1,Pat Smith,BR,Worldfire,1,0,0,3,33.0,66.7,33.0,6,4,
      2,Sam Jones,,,0,0,1,1,33.0,33.0,33.0,3,3,"Place, GP"
      3,Ann Lee,,,0,0,1,1,33.0,33.0,33.0,3,0,Place

      Round,Table,Player,Games won,Games lost,Games tied,Result,Estimated
      1,1,Sam Jones,1,1,0,Draw,matches
      1,1,Ann Lee,1,1,0,Draw,matches
      1,,Pat Smith,2,0,0,Bye,matches
    CSV

    test "saves everything in a 1v1 draft from the draft tool" do
      names = [*NAMES, "Bo Cruz"]
      event = saved(names: names, format: "Time Spiral + Planar Chaos")

      assert_equal ["6.0.1", Date.new(2020, 12, 31), false, "Seating", "Random (Order by Match Points Only)", true, "12 Main St", 50],
        [event.number, event.date, event.multiplayer, event.first_pairing, event.final_pairing, event.actual_packs, event.location, event.round_minutes]
      assert_equal ["Time Spiral", "Planar Chaos"], event.sets.map(&:name)
      assert_equal names.sort, event.decks.map { |deck| deck.player.name }.sort
      # The rounds are random, so players can tie and share a place.
      assert_equal event.decks.map { |deck| { 1 => 4, 2 => 3, 3 => 2, 4 => 1 }.fetch(deck.place, 0) }, event.decks.map(&:league_points)
      assert_equal ["UR"], event.decks.map(&:colors).uniq
      assert_equal [1, 2], event.rounds.map(&:number)
      assert_equal [[2, 2, 1], [2, 2, 1]], event.rounds.map { |round| round.matches.map { |match| match.match_decks.size } }
      assert_equal [false, false, true], event.rounds.first.matches.map(&:bye?)
      first = event.decks.first
      assert_equal [1, 2, 0, 0, 6, 100], [first.place, first.wins, first.losses, first.draws, first.match_points, first.game_win]
      assert_equal [nil], (event.decks + event.rounds).map(&:estimated).uniq
    end

    test "saves a multiplayer draft from the draft tool" do
      event = saved(names: [*NAMES, "Bo Cruz", "Di Voss", "Ed Wu"], multiplayer: true)
      assert event.multiplayer
      assert_equal [[4, 3], [4, 3]], event.rounds.map { |round| round.matches.map { |match| match.match_decks.size }.sort.reverse }
      assert_equal({ "Win" => 4, "Loss" => 10 }, MatchDeck.group(:result).count)
    end

    test "saves whether a draft used actual packs, or that it wasn't recorded" do
      assert_equal [true, false], [true, false].map.with_index(1) { |packs, game| saved(packs: packs, game: game).actual_packs }
      old = saved(OLD)
      assert_equal [nil, nil], [old.actual_packs, old.first_pairing]
    end

    test "saves whether everyone played everyone else" do
      assert_equal [true, false], [true, nil].map.with_index(1) { |full, game| saved(fullSwiss: full, game: game).full_swiss }
      assert_equal false, saved(OLD).full_swiss
    end

    test "saves how long rounds were, where 0 is no limit" do
      assert_equal [0, 90], [0, 90].map.with_index(1) { |minutes, game| saved(minutes: minutes, game: game).round_minutes }
      assert_nil saved(OLD).round_minutes
      assert_refused(/whole number of round minutes/, minutes: "long", game: 3)
    end

    test "saves a draft without a location" do
      assert_nil saved(location: "").location
      assert_nil saved(OLD).location
    end

    test "saves an old draft's own columns" do
      event = saved(OLD)
      assert_equal ["3.0.1", "Ravnica + Guildpact"], [event.number, event.set_names]
      assert_equal ["matches"], event.rounds.map(&:estimated)
      assert_equal [[], %w[Place GP], %w[Place]], event.decks.map { |deck| %w[Place Record OMW% GW% OGW% GP].select { |part| deck.estimated?(part) } }
      assert_equal [4, 3, 0], event.decks.map(&:league_points)
      assert_equal [[true, false], [false, false], [false, false]], event.decks.map { |deck| [deck.bye, deck.dropped] }
      assert_equal ["BR Worldfire", "", ""], event.decks.map(&:description)
      bye = event.rounds.first.matches.last.match_decks.first
      assert_equal ["Bye", event.decks.first, "Pat Smith"], [bye.result, bye.deck, bye.player.name]
      assert_equal [2, 1], event.rounds.first.matches.map { |match| match.match_decks.size }
    end

    test "saves drafts in which players dropped" do
      event = saved(rounds: 3, noShows: { 1 => [0] }, drops: { 2 => [1] })
      assert_equal [1, 2, 3], event.rounds.map(&:number)
      assert_equal ["Ann Lee"], event.rounds.first.matches.select(&:bye?).map { |match| match.match_decks.first.player.name }
      assert_equal [3, 3, 2], event.rounds.map { |round| round.matches.sum { |match| match.match_decks.size } }
      assert_equal ["Pat Smith", "Sam Jones"], event.decks.select(&:dropped?).map { |deck| deck.player.name }.sort
      assert_equal event.bye_rounds.keys.sort, event.decks.select(&:bye?).map(&:id).sort

      never, after, bye, stayed = event.decks.index_by { |deck| deck.player.name }.values_at(*NAMES)
      assert_equal [0, 0, 0, 0, 0], [never.wins, never.losses, never.draws, never.match_points, never.league_points]
      assert_equal [nil, 2, 3], [never, after, stayed].map { |deck| event.last_rounds[deck.id] }
      assert_equal [true, 1], [bye.bye?, event.bye_rounds[bye.id]]

      assert_equal 1, saved(game: 2, rounds: 3, drops: { 1 => [0, 1, 2] }).rounds.size # it ended early
      assert_refused(/not finished/, game: 3, noShows: { 1 => [0, 1, 2, 3] })
    end

    test "a set's short name is saved as the full one" do
      event = saved(names: NAMES.first(2), format: "ravnica + Guildpact")
      assert_equal ["Ravnica: City of Guilds", "Guildpact"], event.sets.map(&:name)
      assert_equal "Ravnica + Guildpact", event.set_names
    end

    test "saves several drafts from one file, and reuses players and sets" do
      result = import(OLD + "\r\n" + draft_csv(names: ["pat smith", "Sam  Jones", "Kim Park"], format: "guildpact"))
      assert_equal ["3.0.1", "6.0.1"], result.events.map(&:number)
      assert_equal NAMES, result.new_players
      assert_equal 4, Player.count
      assert_equal ["Guildpact", "Ravnica: City of Guilds"], CardSet.order(:name).pluck(:name)
    end

    test "refuses a number that is already saved" do
      import
      assert_refused(/6\.0\.1 already exists/, names: ["New Person", "Sam Jones", "Ann Lee"])
      import(game: 2)
      assert_equal ["6.0.1", "6.0.2"], Event.numbers
    end

    test "refuses players without a first and last name" do
      assert_refused(/6\.0\.1 needs a first and last name for Pat\./, names: ["Pat", "Sam Jones", "Ann Lee"])
      assert_refused(/a player with no name/, OLD.gsub("Ann Lee", ""))
      assert_not Player.new(name: "Pat").valid?
      assert Player.new(name: "Pat van Smith").valid?
    end

    test "refuses a file it cannot use and saves nothing" do
      assert_refused(/No drafts/, "")
      assert_refused(/could not be read/, "\"Event")
      assert_refused(/could not be read/, "Event,Player\n1.0.1,\xFF")
      assert_refused(/not a file from the draft tool/, "Event,Player\n1.0.1,Pat Smith")
      assert_refused(/not finished/, unfinished: true)
      assert_refused(/not finished/, OLD.sub("1v1,1,", "1v1,2,"))
      assert_refused(/should look like/, OLD.sub("3.0.1", "3.1"))
      assert_refused(/needs a date/, OLD.sub("2017-03-19", "March"))
      assert_refused(/same player twice/, OLD.gsub("Ann Lee", "Sam Jones"))
      assert_refused(/no standing for Bo Cruz/, OLD.sub("1,,Pat Smith", "1,,Bo Cruz"))
      assert_refused(/whole number in the MP column for Pat Smith/, OLD.sub("1,0,0,3,", "1,0,0,x,"))
      assert_refused(/not a file|not finished|no standings/, OLD.split("\n\n").first)
      assert_refused(/already exists/, OLD + "\n" + OLD)
    end

    test "deleting an event deletes everything recorded for it" do
      import
      import(OLD)
      Event.where(season: 6).delete_all
      assert_equal ["3.0.1"], Event.numbers
      assert_equal [1, 1, 2, 3, 3], [Round, Event, Match, MatchDeck, Deck].map(&:count)
    end

    private

    def saved(draft = {})
      import(draft).events.first
    end

    def assert_refused(message, draft = {})
      counts = -> { [Event, Player, CardSet, Deck, MatchDeck].map(&:count) }
      before = counts.call
      error = assert_raises(Import::Error) { import(draft) }
      assert_match message, error.message
      assert_equal before, counts.call
    end
  end
end
